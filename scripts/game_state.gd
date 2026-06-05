class_name GameState
extends RefCounted

const CardRules = preload("res://scripts/card_rules.gd")
const PLAYER_NAMES := ["你", "右家", "对家", "左家"]
const LEVELS := ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]
const DEFAULT_SAVE_PATH := "user://match_save.json"

var level_rank := "2"
var team_levels := ["2", "2"]
var hands: Array[Array] = [[], [], [], []]
var current_player := 0
var last_play: Dictionary = {}
var last_player := -1
var pass_count := 0
var finished_trick_player := -1
var placements: Array[int] = []
var last_placements: Array[int] = []
var round_over := false
var match_winner := -1
var tribute_summary := ""
var round_history: Array[String] = []
var save_path := DEFAULT_SAVE_PATH
var has_saved_active_deal := false


func _init() -> void:
	load_match()


func deal() -> void:
	var deck := CardRules.create_deck()
	deck.shuffle()
	hands = [[], [], [], []]
	for index in deck.size():
		hands[index % 4].append(deck[index])
	current_player = 0
	tribute_summary = ""
	if not last_placements.is_empty():
		_apply_tribute()
	for hand in hands:
		hand.sort_custom(_card_less)
	last_play = {}
	last_player = -1
	pass_count = 0
	finished_trick_player = -1
	placements = []
	round_over = false
	save_match()


func can_play(cards: Array) -> bool:
	return CardRules.beats(cards, last_play, level_rank)


func play_cards(player: int, card_indices: Array[int]) -> bool:
	if player != current_player or card_indices.is_empty():
		return false
	var cards: Array = []
	for card_index in card_indices:
		if card_index < 0 or card_index >= hands[player].size():
			return false
		cards.append(hands[player][card_index])
	if not can_play(cards):
		return false
	var play := CardRules.analyze(cards, level_rank)
	play.cards = cards
	last_play = play
	last_player = player
	pass_count = 0
	finished_trick_player = -1
	card_indices.sort()
	card_indices.reverse()
	for card_index in card_indices:
		hands[player].remove_at(card_index)
	if hands[player].is_empty():
		placements.append(player)
		finished_trick_player = player
	if active_player_count() <= 1:
		_finish_round()
	elif finished_trick_player >= 0:
		_advance_after_finished_play(finished_trick_player)
	else:
		_advance_from(player)
	save_match()
	return true


func play(player: int, card_index: int) -> bool:
	return play_cards(player, [card_index])


func pass_turn(player: int) -> bool:
	if player != current_player or last_play.is_empty():
		return false
	pass_count += 1
	if finished_trick_player >= 0:
		var opponents := _active_opponents(finished_trick_player)
		if pass_count >= opponents.size():
			var partner := posmod(finished_trick_player + 2, 4)
			last_play = {}
			last_player = -1
			pass_count = 0
			finished_trick_player = -1
			if partner not in placements:
				current_player = partner
			else:
				_advance_from(partner)
		else:
			_advance_to_next_opponent(finished_trick_player, player)
		save_match()
		return true
	if pass_count >= active_player_count() - 1:
		var previous_winner := last_player
		last_play = {}
		last_player = -1
		pass_count = 0
		_advance_from(previous_winner - 1)
	else:
		_advance_from(player)
	save_match()
	return true


func first_playable_index(player: int) -> int:
	for index in hands[player].size():
		if can_play([hands[player][index]]):
			return index
	return -1


func first_ai_play(player: int) -> Array[int]:
	if last_play.is_empty():
		return _best_ai_lead(player)
	if last_player % 2 == player % 2:
		return []

	var candidates := _legal_ai_responses(player)
	if candidates.is_empty():
		return []
	var opponent_danger := hands[last_player].size() <= 4
	var best: Array[int] = []
	var best_score := -1000000
	for candidate in candidates:
		var play := CardRules.analyze(_cards_at(player, candidate), level_rank)
		if play.power > 0 and not opponent_danger:
			continue
		var score := _response_score(player, candidate, play, opponent_danger)
		if score > best_score:
			best_score = score
			best = _typed_indices(candidate)
	return best


func active_player_count() -> int:
	return 4 - placements.size()


func is_over() -> bool:
	return round_over


func result_text() -> String:
	var names: Array[String] = []
	for player in placements:
		names.append(PLAYER_NAMES[player])
	var winner := "我方" if placements[0] % 2 == 0 else "对方"
	var result := "本副牌结束：%s\n%s升级，下一副打 %s" % [" > ".join(names), winner, level_rank]
	if match_winner >= 0:
		result += "\n%s已打过 A，赢得本局" % winner
	return result


func score_text() -> String:
	return "比分进度　我方 %s　｜　对方 %s　｜　已打 %d 副" % [
		team_levels[0],
		team_levels[1],
		round_history.size(),
	]


func history_text() -> String:
	if round_history.is_empty():
		return "尚未完成任何一副牌。"
	return "\n".join(round_history)


func save_match() -> void:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if not file:
		return
	file.store_string(JSON.stringify({
		"team_levels": team_levels,
		"level_rank": level_rank,
		"last_placements": last_placements,
		"match_winner": match_winner,
		"round_history": round_history,
		"active_deal": _active_deal_data(),
	}))


func load_match() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var file := FileAccess.open(save_path, FileAccess.READ)
	var data = JSON.parse_string(file.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return
	if data.has("team_levels") and data.team_levels.size() == 2:
		team_levels.assign(data.team_levels)
	if data.has("level_rank") and data.level_rank in LEVELS:
		level_rank = data.level_rank
	if data.has("last_placements"):
		last_placements.assign(data.last_placements)
	if data.has("match_winner"):
		match_winner = data.match_winner
	if data.has("round_history"):
		round_history.assign(data.round_history)
	if data.has("active_deal") and typeof(data.active_deal) == TYPE_DICTIONARY and not data.active_deal.is_empty():
		_restore_active_deal(data.active_deal)


func discard_active_deal() -> void:
	hands = [[], [], [], []]
	current_player = 0
	last_play = {}
	last_player = -1
	pass_count = 0
	finished_trick_player = -1
	placements = []
	round_over = false
	tribute_summary = ""
	has_saved_active_deal = false


func _active_deal_data() -> Dictionary:
	if hands[0].is_empty() and hands[1].is_empty() and hands[2].is_empty() and hands[3].is_empty():
		return {}
	return {
		"hands": hands,
		"current_player": current_player,
		"last_play": last_play,
		"last_player": last_player,
		"pass_count": pass_count,
		"finished_trick_player": finished_trick_player,
		"placements": placements,
		"round_over": round_over,
		"tribute_summary": tribute_summary,
	}


func _restore_active_deal(data: Dictionary) -> void:
	if not data.has("hands") or data.hands.size() != 4:
		return
	hands = [[], [], [], []]
	for player in 4:
		hands[player].assign(data.hands[player])
	current_player = data.get("current_player", 0)
	last_play = data.get("last_play", {})
	last_player = data.get("last_player", -1)
	pass_count = data.get("pass_count", 0)
	finished_trick_player = data.get("finished_trick_player", -1)
	placements.assign(data.get("placements", []))
	round_over = data.get("round_over", false)
	tribute_summary = data.get("tribute_summary", "")
	has_saved_active_deal = not round_over


func human_play_suggestions() -> Array[Array]:
	var candidates := _all_ai_candidates(0)
	var result: Array[Array] = []
	for candidate in candidates:
		if can_play(_cards_at(0, candidate)):
			result.append(candidate)
	result.sort_custom(func(left: Array, right: Array) -> bool:
		return _suggestion_score(left) > _suggestion_score(right)
	)
	return result


func _advance_from(player: int) -> void:
	if is_over():
		return
	for offset in range(1, 5):
		var candidate := posmod(player + offset, 4)
		if candidate not in placements:
			current_player = candidate
			return


func _advance_after_finished_play(player: int) -> void:
	var opponents := _active_opponents(player)
	if opponents.is_empty():
		var partner := posmod(player + 2, 4)
		current_player = partner if partner not in placements else player
		return
	_advance_to_next_opponent(player, player)


func _advance_to_next_opponent(finished_player: int, after_player: int) -> void:
	for offset in range(1, 5):
		var candidate := posmod(after_player + offset, 4)
		if candidate in _active_opponents(finished_player):
			current_player = candidate
			return


func _active_opponents(player: int) -> Array[int]:
	var opponents: Array[int] = []
	for candidate in 4:
		if candidate not in placements and candidate % 2 != player % 2:
			opponents.append(candidate)
	return opponents


func _finish_round() -> void:
	for player in 4:
		if player not in placements:
			placements.append(player)
	var winning_team := placements[0] % 2
	var teammate_place := placements.find(posmod(placements[0] + 2, 4))
	var levels_gained := 3 if teammate_place == 1 else 2 if teammate_place == 2 else 1
	var previous_level: String = team_levels[winning_team]
	if previous_level == "A":
		if teammate_place == 1:
			match_winner = winning_team
	else:
		var next_level_index: int = mini(LEVELS.find(previous_level) + levels_gained, LEVELS.size() - 1)
		team_levels[winning_team] = LEVELS[next_level_index]
	level_rank = team_levels[winning_team]
	last_placements.assign(placements)
	round_history.append("第 %d 副：%s　%s升 %d 级，下一副打 %s" % [
		round_history.size() + 1,
		" > ".join(placements.map(func(player: int) -> String: return PLAYER_NAMES[player])),
		"我方" if winning_team == 0 else "对方",
		levels_gained,
		level_rank,
	])
	round_over = true
	save_match()


func _card_less(left: Dictionary, right: Dictionary) -> bool:
	var left_strength := CardRules.strength(left, level_rank)
	var right_strength := CardRules.strength(right, level_rank)
	if left_strength == right_strength:
		return CardRules.label(left, level_rank) < CardRules.label(right, level_rank)
	return left_strength < right_strength


func _best_ai_lead(player: int) -> Array[int]:
	var partner := posmod(player + 2, 4)
	if partner not in placements and hands[partner].size() in [1, 2]:
		return [_lowest_single_index(player)]
	var candidates := _all_ai_candidates(player)
	var best: Array[int] = [0]
	var best_score := -1000000
	for candidate in candidates:
		var play := CardRules.analyze(_cards_at(player, candidate), level_rank)
		if play.is_empty() or play.power > 0:
			continue
		var score := _lead_score(player, candidate, play)
		if score > best_score:
			best_score = score
			best = _typed_indices(candidate)
	return best


func _legal_ai_responses(player: int) -> Array[Array]:
	var result: Array[Array] = []
	for candidate in _all_ai_candidates(player):
		var cards := _cards_at(player, candidate)
		if can_play(cards):
			result.append(candidate)
	return result


func _all_ai_candidates(player: int) -> Array[Array]:
	var result := _natural_ai_candidates(player)
	for index in hands[player].size():
		result.append([index])
	var by_rank := _indices_by_rank(player)
	for rank in by_rank:
		var indices: Array = by_rank[rank]
		for size in range(4, indices.size() + 1):
			result.append(indices.slice(0, size))
	var jokers: Array[int] = []
	for index in hands[player].size():
		if hands[player][index].rank in ["小王", "大王"]:
			jokers.append(index)
	if jokers.size() == 4:
		result.append(jokers)
	return _deduplicate_candidates(result)


func _natural_ai_candidates(player: int) -> Array[Array]:
	var candidates: Array[Array] = []
	var by_rank := _indices_by_rank(player)
	for start in range(CardRules.RANKS.size() - 4):
		var straight: Array[int] = []
		for offset in 5:
			var rank: String = CardRules.RANKS[start + offset]
			var rank_indices := _sequence_rank_indices(player, by_rank, rank, 1)
			if rank_indices.is_empty():
				straight = []
				break
			straight.append_array(rank_indices)
		if not straight.is_empty():
			candidates.append(straight)
	for start in range(CardRules.RANKS.size() - 2):
		var pairs: Array[int] = []
		for offset in 3:
			var rank: String = CardRules.RANKS[start + offset]
			var rank_indices := _sequence_rank_indices(player, by_rank, rank, 2)
			if rank_indices.is_empty():
				pairs = []
				break
			pairs.append_array(rank_indices)
		if not pairs.is_empty():
			candidates.append(pairs)
	for start in range(CardRules.RANKS.size() - 1):
		var triples: Array[int] = []
		for offset in 2:
			var rank: String = CardRules.RANKS[start + offset]
			var rank_indices := _sequence_rank_indices(player, by_rank, rank, 3)
			if rank_indices.is_empty():
				triples = []
				break
			triples.append_array(rank_indices)
		if not triples.is_empty():
			candidates.append(triples)
	for triple_rank in CardRules.RANKS:
		if not by_rank.has(triple_rank) or by_rank[triple_rank].size() < 3:
			continue
		for pair_rank in CardRules.RANKS:
			if pair_rank != triple_rank and by_rank.has(pair_rank) and by_rank[pair_rank].size() >= 2:
				var triple_pair: Array[int] = []
				triple_pair.append_array(by_rank[triple_rank].slice(0, 3))
				triple_pair.append_array(by_rank[pair_rank].slice(0, 2))
				candidates.append(triple_pair)
	for rank in by_rank:
		var indices: Array = by_rank[rank]
		if indices.size() >= 3:
			candidates.append(indices.slice(0, 3))
		if indices.size() >= 2:
			candidates.append(indices.slice(0, 2))
	return candidates


func _lead_score(player: int, indices: Array, play: Dictionary) -> int:
	var score := indices.size() * 35
	score -= play.rank
	score += _remaining_hand_score(player, indices)
	if play.kind in ["straight", "straight_flush", "three_pairs", "two_triples"]:
		score += 25
	if play.kind == "triple_pair":
		score += 18
	return score


func _response_score(player: int, indices: Array, play: Dictionary, opponent_danger: bool) -> int:
	var score := _remaining_hand_score(player, indices)
	score -= play.rank
	if play.power > 0:
		score -= 180
		if opponent_danger:
			score += 240
	if indices.size() == hands[player].size():
		score += 500
	return score


func _remaining_hand_score(player: int, removed_indices: Array) -> int:
	var counts := {}
	for index in hands[player].size():
		if index in removed_indices:
			continue
		var rank: String = hands[player][index].rank
		counts[rank] = counts.get(rank, 0) + 1
	var score := 0
	for rank in counts:
		var count: int = counts[rank]
		if count == 1:
			score -= 10
		elif count == 2:
			score += 5
		elif count == 3:
			score += 10
		elif count >= 4:
			score += 24
	return score


func _lowest_single_index(player: int) -> int:
	var best_index := 0
	for index in range(1, hands[player].size()):
		if CardRules.strength(hands[player][index], level_rank) < CardRules.strength(hands[player][best_index], level_rank):
			best_index = index
	return best_index


func _deduplicate_candidates(candidates: Array[Array]) -> Array[Array]:
	var result: Array[Array] = []
	var seen := {}
	for candidate in candidates:
		var sorted_candidate := candidate.duplicate()
		sorted_candidate.sort()
		var key := str(sorted_candidate)
		if not seen.has(key):
			seen[key] = true
			result.append(sorted_candidate)
	return result


func _suggestion_score(indices: Array) -> int:
	var play := CardRules.analyze(_cards_at(0, indices), level_rank)
	var score: int = indices.size() * 30 - int(play.rank)
	if play.power > 0:
		score -= 150
	return score


func _indices_by_rank(player: int) -> Dictionary:
	var result := {}
	for index in hands[player].size():
		var rank: String = hands[player][index].rank
		if not result.has(rank):
			result[rank] = []
		result[rank].append(index)
	return result


func _sequence_rank_indices(player: int, by_rank: Dictionary, rank: String, copies: int) -> Array[int]:
	var result: Array[int] = []
	if not by_rank.has(rank):
		return result
	var indices: Array = by_rank[rank]
	if rank != level_rank:
		if indices.size() < copies:
			return result
		for offset in copies:
			result.append(indices[offset])
		return result
	var wild_indices: Array[int] = []
	for index in indices:
		if CardRules.is_wild(hands[player][index], level_rank):
			wild_indices.append(index)
	if wild_indices.size() < copies:
		return result
	for offset in copies:
		result.append(wild_indices[offset])
	return result


func _cards_at(player: int, indices: Array) -> Array:
	var cards: Array = []
	for index in indices:
		cards.append(hands[player][index])
	return cards


func _typed_indices(indices: Array) -> Array[int]:
	var result: Array[int] = []
	result.assign(indices)
	return result


func _apply_tribute() -> void:
	var upper := last_placements[0]
	var givers: Array[int] = [last_placements[3]]
	var receivers: Array[int] = [upper]
	if last_placements[1] % 2 == upper % 2:
		givers.append(last_placements[2])
		receivers.append(last_placements[1])
	if _big_joker_count(givers) == 2:
		current_player = upper
		tribute_summary = "抗贡：上游先出"
		return

	var tribute_cards: Array = []
	for giver in givers:
		tribute_cards.append(_take_tribute_card(giver))
	tribute_cards.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		return CardRules.strength(left, level_rank) > CardRules.strength(right, level_rank)
	)
	for index in receivers.size():
		hands[receivers[index]].append(tribute_cards[index])
	for index in receivers.size():
		var return_card := _take_return_card(receivers[index])
		hands[givers[index]].append(return_card)
	current_player = givers[0]
	tribute_summary = "已自动进贡并还牌：%s先出" % PLAYER_NAMES[current_player]


func _take_tribute_card(player: int) -> Dictionary:
	var best_index := -1
	for index in hands[player].size():
		var card: Dictionary = hands[player][index]
		if CardRules.is_wild(card, level_rank):
			continue
		if best_index < 0 or CardRules.strength(card, level_rank) > CardRules.strength(hands[player][best_index], level_rank):
			best_index = index
	var card: Dictionary = hands[player][best_index]
	hands[player].remove_at(best_index)
	return card


func _take_return_card(player: int) -> Dictionary:
	var best_index := -1
	for index in hands[player].size():
		var card: Dictionary = hands[player][index]
		var rank_index := CardRules.RANKS.find(card.rank)
		if rank_index >= 0 and rank_index <= 8 and not CardRules.is_wild(card, level_rank):
			if best_index < 0 or CardRules.strength(card, level_rank) < CardRules.strength(hands[player][best_index], level_rank):
				best_index = index
	if best_index >= 0:
		var card: Dictionary = hands[player][best_index]
		hands[player].remove_at(best_index)
		return card
	assert(false, "A return card from 2 to 10 should always be available")
	return {}


func _big_joker_count(players: Array[int]) -> int:
	var count := 0
	for player in players:
		for card in hands[player]:
			if card.rank == "大王":
				count += 1
	return count
