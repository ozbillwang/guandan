class_name CardRules
extends RefCounted

const SUITS := ["♠", "♥", "♣", "♦"]
const RANKS := ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]


static func create_deck() -> Array[Dictionary]:
	var cards: Array[Dictionary] = []
	for deck_id in 2:
		for suit in SUITS:
			for rank in RANKS:
				cards.append({"rank": rank, "suit": suit, "deck": deck_id})
		cards.append({"rank": "小王", "suit": "", "deck": deck_id})
		cards.append({"rank": "大王", "suit": "", "deck": deck_id})
	return cards


static func strength(card: Dictionary, level_rank: String) -> int:
	if card.rank == "大王":
		return 17
	if card.rank == "小王":
		return 16
	if card.rank == level_rank:
		return 15
	return RANKS.find(card.rank) + 2


static func is_wild(card: Dictionary, level_rank: String) -> bool:
	return card.rank == level_rank and card.suit == "♥"


static func beats_single(card: Dictionary, previous: Dictionary, level_rank: String) -> bool:
	return previous.is_empty() or strength(card, level_rank) > strength(previous, level_rank)


static func analyze(cards: Array, level_rank: String) -> Dictionary:
	var best := _analyze_natural(cards, level_rank)
	var wild_indices: Array[int] = []
	for index in cards.size():
		if is_wild(cards[index], level_rank):
			wild_indices.append(index)
	if wild_indices.is_empty():
		return best
	return _try_wild_substitutions(cards.duplicate(true), wild_indices, 0, level_rank, best)


static func _analyze_natural(cards: Array, level_rank: String) -> Dictionary:
	if cards.is_empty():
		return {}

	var counts := _rank_counts(cards)
	var size := cards.size()
	if size == 1:
		return _play("single", "单张", strength(cards[0], level_rank))
	if size == 4 and counts.get("小王", 0) == 2 and counts.get("大王", 0) == 2:
		return _play("joker_bomb", "天王炸", 100)
	if counts.size() == 1 and size >= 4:
		return _play("bomb", "%d 张炸弹" % size, strength(cards[0], level_rank), size)
	if size == 5:
		var straight_high := _sequence_high(cards, counts, 5, 1, level_rank)
		if straight_high > 0:
			if _same_suit(cards):
				return _play("straight_flush", "同花顺", straight_high, 5)
			return _play("straight", "顺子", straight_high)
	if size == 2 and counts.size() == 1:
		return _play("pair", "对子", strength(cards[0], level_rank))
	if size == 3 and counts.size() == 1:
		return _play("triple", "三同张", strength(cards[0], level_rank))
	if size == 5 and counts.size() == 2:
		for rank in counts:
			if counts[rank] == 3:
				return _play("triple_pair", "三带二", _rank_strength(rank, level_rank))
	if size == 6 and _sequence_high(cards, counts, 3, 2, level_rank) > 0:
		return _play("three_pairs", "三连对", _sequence_high(cards, counts, 3, 2, level_rank))
	if size == 6 and _sequence_high(cards, counts, 2, 3, level_rank) > 0:
		return _play("two_triples", "二连三", _sequence_high(cards, counts, 2, 3, level_rank))
	return {}


static func beats(cards: Array, previous: Dictionary, level_rank: String) -> bool:
	var play := analyze(cards, level_rank)
	if play.is_empty():
		return false
	if previous.is_empty():
		return true
	if play.power != previous.power:
		return play.power > previous.power
	if play.kind != previous.kind:
		return false
	if play.kind == "bomb" and play.size != previous.size:
		return play.size > previous.size
	return play.rank > previous.rank


static func label(card: Dictionary, level_rank: String) -> String:
	var text := "%s%s" % [card.suit, card.rank]
	if is_wild(card, level_rank):
		return "%s*" % text
	return text


static func play_label(play: Dictionary, level_rank: String) -> String:
	var labels: Array[String] = []
	for card in play.cards:
		labels.append(label(card, level_rank))
	return "%s\n%s" % [play.name, " ".join(labels)]


static func hint_explanation(cards: Array, level_rank: String) -> String:
	var ranks: Array[String] = []
	var uses_wild := false
	var sorted_cards := cards.duplicate()
	sorted_cards.sort_custom(func(left: Dictionary, right: Dictionary) -> bool:
		return strength(left, level_rank) < strength(right, level_rank)
	)
	for card in sorted_cards:
		ranks.append(card.rank)
		uses_wild = uses_wild or is_wild(card, level_rank)
	var explanation := "点数：" + "-".join(ranks)
	if uses_wild:
		explanation += "　♥%s* 为逢人配" % level_rank
	else:
		explanation += "　自然组成"
	return explanation


static func _play(kind: String, display_name: String, rank: int, size := 0) -> Dictionary:
	var power := 0
	if kind == "bomb":
		power = 10 + size * 10
	elif kind == "straight_flush":
		power = 65
	elif kind == "joker_bomb":
		power = 100
	return {"kind": kind, "name": display_name, "rank": rank, "size": size, "power": power}


static func _rank_counts(cards: Array) -> Dictionary:
	var counts := {}
	for card in cards:
		counts[card.rank] = counts.get(card.rank, 0) + 1
	return counts


static func _same_suit(cards: Array) -> bool:
	var suit: String = cards[0].suit
	if suit.is_empty():
		return false
	for card in cards:
		if card.suit != suit:
			return false
	return true


static func _sequence_high(cards: Array, counts: Dictionary, expected_ranks: int, copies: int, level_rank: String) -> int:
	if counts.size() != expected_ranks:
		return -1
	var values: Array[int] = []
	for rank in counts:
		if counts[rank] != copies or rank not in RANKS:
			return -1
		if rank == level_rank:
			for card in cards:
				if card.rank == rank and not card.get("wild_substitution", false):
					return -1
		values.append(RANKS.find(rank) + 2)
	values.sort()
	if values.size() == 5 and values[0] == 2 and values[1] == 3 and values[2] == 4 and values[3] == 5 and values[4] == 14:
		return 5
	for index in range(1, values.size()):
		if values[index] != values[index - 1] + 1:
			return -1
	return values[-1]


static func _rank_strength(rank: String, level_rank: String) -> int:
	return strength({"rank": rank, "suit": ""}, level_rank)


static func _try_wild_substitutions(cards: Array, wild_indices: Array[int], wild_offset: int, level_rank: String, best: Dictionary) -> Dictionary:
	if wild_offset >= wild_indices.size():
		var candidate := _analyze_natural(cards, level_rank)
		return candidate if _analysis_is_stronger(candidate, best) else best
	var card_index := wild_indices[wild_offset]
	for rank in RANKS:
		for suit in SUITS:
			cards[card_index] = {"rank": rank, "suit": suit, "wild_substitution": true}
			best = _try_wild_substitutions(cards, wild_indices, wild_offset + 1, level_rank, best)
	return best


static func _analysis_is_stronger(candidate: Dictionary, current: Dictionary) -> bool:
	if candidate.is_empty():
		return false
	if current.is_empty():
		return true
	if candidate.power != current.power:
		return candidate.power > current.power
	if candidate.kind != current.kind:
		return false
	if candidate.kind == "bomb" and candidate.size != current.size:
		return candidate.size > current.size
	return candidate.rank > current.rank
