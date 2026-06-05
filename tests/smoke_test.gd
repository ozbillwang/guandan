extends SceneTree

const CardRules = preload("res://scripts/card_rules.gd")
const GameState = preload("res://scripts/game_state.gd")


func _init() -> void:
	var deck := CardRules.create_deck()
	assert(deck.size() == 108)

	var game := _new_game()
	game.deal()
	for hand in game.hands:
		assert(hand.size() == 27)

	assert(CardRules.strength({"rank": "2", "suit": "♠"}, "5") == 2)
	assert(CardRules.strength({"rank": "5", "suit": "♠"}, "5") == 15)
	assert(CardRules.strength({"rank": "小王", "suit": ""}, "5") == 16)
	assert(CardRules.strength({"rank": "大王", "suit": ""}, "5") == 17)
	assert(CardRules.is_wild({"rank": "5", "suit": "♥"}, "5"))
	assert(not CardRules.is_wild({"rank": "5", "suit": "♠"}, "5"))
	assert(CardRules.analyze([
		{"rank": "4", "suit": "♠"},
		{"rank": "5", "suit": "♠"},
		{"rank": "6", "suit": "♠"},
		{"rank": "7", "suit": "♠"},
		{"rank": "8", "suit": "♠"},
	], "5").is_empty())
	assert(CardRules.analyze([
		{"rank": "4", "suit": "♠"},
		{"rank": "5", "suit": "♠"},
		{"rank": "7", "suit": "♠"},
		{"rank": "8", "suit": "♠"},
		{"rank": "9", "suit": "♠"},
	], "5").is_empty())
	assert(CardRules.analyze([
		{"rank": "4", "suit": "♠"},
		{"rank": "5", "suit": "♥"},
		{"rank": "7", "suit": "♠"},
		{"rank": "8", "suit": "♠"},
		{"rank": "9", "suit": "♠"},
	], "5").is_empty())
	assert(CardRules.analyze([
		{"rank": "4", "suit": "♠"},
		{"rank": "5", "suit": "♦"},
		{"rank": "6", "suit": "♠"},
		{"rank": "7", "suit": "♠"},
		{"rank": "8", "suit": "♣"},
	], "5").is_empty())
	assert(CardRules.analyze([
		{"rank": "4", "suit": "♠"},
		{"rank": "5", "suit": "♥"},
		{"rank": "6", "suit": "♠"},
		{"rank": "7", "suit": "♠"},
		{"rank": "8", "suit": "♣"},
	], "5").kind == "straight")
	assert(CardRules.analyze([
		{"rank": "5", "suit": "♠"},
		{"rank": "6", "suit": "♣"},
		{"rank": "7", "suit": "♦"},
		{"rank": "8", "suit": "♠"},
		{"rank": "9", "suit": "♥"},
	], "7").is_empty())
	assert(CardRules.analyze([
		{"rank": "5", "suit": "♠"},
		{"rank": "6", "suit": "♣"},
		{"rank": "7", "suit": "♥"},
		{"rank": "8", "suit": "♠"},
		{"rank": "9", "suit": "♥"},
	], "7").kind == "straight")
	assert(CardRules.analyze([
		{"rank": "4", "suit": "♠"},
		{"rank": "5", "suit": "♦"},
		{"rank": "7", "suit": "♠"},
		{"rank": "8", "suit": "♣"},
		{"rank": "9", "suit": "♠"},
	], "5").is_empty())
	assert(CardRules.hint_explanation([
		{"rank": "6", "suit": "♠"},
		{"rank": "7", "suit": "♠"},
		{"rank": "8", "suit": "♣"},
		{"rank": "9", "suit": "♠"},
		{"rank": "10", "suit": "♠"},
	], "5").ends_with("自然组成"))
	assert(CardRules.hint_explanation([
		{"rank": "4", "suit": "♠"},
		{"rank": "5", "suit": "♥"},
		{"rank": "6", "suit": "♠"},
		{"rank": "7", "suit": "♠"},
		{"rank": "8", "suit": "♣"},
	], "5").contains("♥5* 为逢人配"))

	assert(CardRules.analyze(_cards(["3", "3"]), "2").kind == "pair")
	assert(CardRules.beats([
		{"rank": "大王", "suit": ""},
		{"rank": "大王", "suit": ""},
	], CardRules.analyze(_cards(["A", "A"]), "2"), "2"))
	assert(CardRules.analyze(_cards(["3", "3", "4", "4", "5", "5"]), "2").kind == "three_pairs")
	assert(CardRules.analyze(_cards(["A", "2", "3", "4", "5"]), "2").is_empty())
	assert(CardRules.analyze([
		{"rank": "A", "suit": "♠"},
		{"rank": "2", "suit": "♥"},
		{"rank": "3", "suit": "♠"},
		{"rank": "4", "suit": "♠"},
		{"rank": "5", "suit": "♠"},
	], "6").kind == "straight")
	assert(CardRules.analyze(_cards(["7", "7", "7", "7"]), "2").kind == "bomb")
	assert(CardRules.beats(_cards(["7", "7", "7", "7"]), CardRules.analyze(_cards(["A"]), "2"), "2"))
	assert(CardRules.analyze([
		{"rank": "9", "suit": "♠"},
		{"rank": "5", "suit": "♥"},
	], "5").kind == "pair")
	assert(CardRules.analyze([
		{"rank": "9", "suit": "♠"},
		{"rank": "9", "suit": "♥"},
		{"rank": "9", "suit": "♣"},
		{"rank": "5", "suit": "♥"},
	], "5").kind == "bomb")
	assert(CardRules.analyze([
		{"rank": "4", "suit": "♠"},
		{"rank": "4", "suit": "♣"},
		{"rank": "5", "suit": "♥"},
		{"rank": "5", "suit": "♠"},
		{"rank": "6", "suit": "♣"},
		{"rank": "6", "suit": "♦"},
	], "5").is_empty())
	assert(CardRules.analyze(_cards(["6", "6", "6", "7", "7", "7"]), "7").is_empty())

	var opening_index := game.first_playable_index(0)
	assert(opening_index == 0)
	assert(game.play(0, opening_index))
	assert(game.current_player == 1)

	var scoring_game := _new_game()
	scoring_game.placements = [0, 2, 1]
	scoring_game._finish_round()
	assert(scoring_game.round_over)
	assert(scoring_game.placements == [0, 2, 1, 3])
	assert(scoring_game.team_levels[0] == "5")
	assert(scoring_game.level_rank == "5")

	var ai_game := _new_game()
	var previous_pair := _cards(["7", "7"])
	ai_game.last_play = CardRules.analyze(previous_pair, "2")
	ai_game.last_play.cards = previous_pair
	ai_game.last_player = 0
	ai_game.hands[1] = _cards(["3", "8", "8", "J"])
	assert(ai_game.first_ai_play(1) == [1, 2])

	var ai_lead_game := _new_game()
	ai_lead_game.hands[1] = [
		{"rank": "3", "suit": "♠"},
		{"rank": "4", "suit": "♥"},
		{"rank": "5", "suit": "♣"},
		{"rank": "6", "suit": "♦"},
		{"rank": "7", "suit": "♠"},
		{"rank": "9", "suit": "♠"},
		{"rank": "9", "suit": "♥"},
	]
	assert(ai_lead_game.first_ai_play(1) == [0, 1, 2, 3, 4])

	var teammate_play_game := _new_game()
	teammate_play_game.last_play = CardRules.analyze(previous_pair, "2")
	teammate_play_game.last_play.cards = previous_pair
	teammate_play_game.last_player = 3
	teammate_play_game.hands[1] = _cards(["8", "8", "J"])
	assert(teammate_play_game.first_ai_play(1).is_empty())

	var blocking_game := _new_game()
	var previous_ace := _cards(["A"])
	blocking_game.last_play = CardRules.analyze(previous_ace, "2")
	blocking_game.last_play.cards = previous_ace
	blocking_game.last_player = 0
	blocking_game.hands[0] = _cards(["4", "5"])
	blocking_game.hands[1] = _cards(["3", "7", "7", "7", "7"])
	assert(blocking_game.first_ai_play(1) == [1, 2, 3, 4])

	var feed_partner_game := _new_game()
	feed_partner_game.hands[1] = _cards(["3", "4", "5", "6", "7", "9", "9"])
	feed_partner_game.hands[3] = _cards(["J"])
	assert(feed_partner_game.first_ai_play(1) == [0])

	var suggestion_game := _new_game()
	suggestion_game.last_play = CardRules.analyze(previous_pair, "2")
	suggestion_game.last_play.cards = previous_pair
	suggestion_game.hands[0] = _cards(["8", "8", "9", "9", "J"])
	var suggestions := suggestion_game.human_play_suggestions()
	assert(suggestions.size() == 2)
	assert(suggestions.has([0, 1]))
	assert(suggestions.has([2, 3]))

	var joker_pair_suggestion_game := _new_game()
	joker_pair_suggestion_game.last_play = CardRules.analyze(_cards(["A", "A"]), "2")
	joker_pair_suggestion_game.last_play.cards = _cards(["A", "A"])
	joker_pair_suggestion_game.hands[0] = [
		{"rank": "3", "suit": "♠"},
		{"rank": "大王", "suit": ""},
		{"rank": "大王", "suit": ""},
	]
	assert(joker_pair_suggestion_game.human_play_suggestions().has([1, 2]))

	var level_rank_suggestion_game := _new_game()
	level_rank_suggestion_game.level_rank = "5"
	level_rank_suggestion_game.hands[0] = [
		{"rank": "4", "suit": "♠"},
		{"rank": "5", "suit": "♠"},
		{"rank": "5", "suit": "♥"},
		{"rank": "6", "suit": "♣"},
		{"rank": "7", "suit": "♦"},
		{"rank": "8", "suit": "♠"},
	]
	var level_rank_suggestions := level_rank_suggestion_game.human_play_suggestions()
	assert(level_rank_suggestions.has([0, 2, 3, 4, 5]))
	assert(not level_rank_suggestions.has([0, 1, 3, 4, 5]))
	assert(CardRules.analyze(level_rank_suggestion_game._cards_at(0, [0, 1, 3, 4, 5]), "5").is_empty())

	var tribute_game := _new_game()
	tribute_game.level_rank = "5"
	tribute_game.last_placements = [0, 1, 2, 3]
	tribute_game.hands = [
		_cards(["2", "4"]),
		_cards(["3"]),
		_cards(["6"]),
		[{"rank": "大王", "suit": ""}, {"rank": "9", "suit": "♠"}],
	]
	tribute_game._apply_tribute()
	assert(tribute_game.current_player == 3)
	assert(tribute_game.hands[0].any(func(card: Dictionary) -> bool: return card.rank == "大王"))
	assert(tribute_game.hands[3].any(func(card: Dictionary) -> bool: return card.rank == "2"))

	var anti_tribute_game := _new_game()
	anti_tribute_game.last_placements = [0, 1, 2, 3]
	anti_tribute_game.hands[3] = [
		{"rank": "大王", "suit": ""},
		{"rank": "大王", "suit": ""},
	]
	anti_tribute_game._apply_tribute()
	assert(anti_tribute_game.current_player == 0)
	assert(anti_tribute_game.tribute_summary.begins_with("抗贡"))

	var finished_play_game := _new_game()
	finished_play_game.hands = [
		_cards(["9"]),
		_cards(["3"]),
		_cards(["4"]),
		_cards(["5"]),
	]
	assert(finished_play_game.play(0, 0))
	assert(finished_play_game.current_player == 1)
	assert(finished_play_game.pass_turn(1))
	assert(finished_play_game.current_player == 3)
	assert(finished_play_game.pass_turn(3))
	assert(finished_play_game.current_player == 2)
	assert(finished_play_game.last_play.is_empty())

	var save_game := _new_game()
	save_game.save_path = "user://match_save_test.json"
	save_game.team_levels = ["7", "5"]
	save_game.level_rank = "7"
	save_game.last_placements = [0, 2, 1, 3]
	save_game.round_history = ["测试记录"]
	save_game.save_match()
	var loaded_game := _new_game()
	loaded_game.save_path = "user://match_save_test.json"
	loaded_game.load_match()
	assert(loaded_game.team_levels == ["7", "5"])
	assert(loaded_game.level_rank == "7")
	assert(loaded_game.round_history == ["测试记录"])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_game.save_path))

	var recovery_path := "user://active_deal_save_test.json"
	var recovery_game := _new_game()
	recovery_game.save_path = recovery_path
	recovery_game.hands = [
		_cards(["3", "4"]),
		_cards(["5"]),
		_cards(["6"]),
		_cards(["7"]),
	]
	recovery_game.current_player = 1
	recovery_game.last_play = CardRules.analyze(_cards(["3"]), "2")
	recovery_game.last_play.cards = _cards(["3"])
	recovery_game.last_player = 0
	recovery_game.save_match()
	var restored_game := _new_game()
	restored_game.save_path = recovery_path
	restored_game.load_match()
	assert(restored_game.has_saved_active_deal)
	assert(restored_game.current_player == 1)
	assert(restored_game.hands[0].size() == 2)
	assert(restored_game.last_play.kind == "single")
	restored_game.discard_active_deal()
	assert(not restored_game.has_saved_active_deal)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(recovery_path))

	print("Smoke tests passed")
	quit()


func _cards(ranks: Array[String]) -> Array:
	var cards := []
	for rank in ranks:
		cards.append({"rank": rank, "suit": "♠"})
	return cards


func _new_game() -> GameState:
	var game := GameState.new()
	game.save_path = "user://smoke_test_isolated.json"
	game.team_levels = ["2", "2"]
	game.level_rank = "2"
	game.last_placements = []
	game.match_winner = -1
	game.round_history = []
	game.discard_active_deal()
	return game
