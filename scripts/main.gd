extends Control

const CardRules = preload("res://scripts/card_rules.gd")
const GameState = preload("res://scripts/game_state.gd")
const ROBOT_TEXTURES := [
	preload("res://assets/robot_orange_small.png"),
	preload("res://assets/robot_blue_small.png"),
	preload("res://assets/robot_purple_small.png"),
]
const CLICK_SOUND = preload("res://assets/sounds/click.wav")
const PLAY_CARD_SOUND = preload("res://assets/sounds/play_card.wav")
const ROUND_END_SOUND = preload("res://assets/sounds/round_end.wav")
const HUMAN := 0
const TABLE_THEMES := [
	{"name": "经典绿", "color": Color("#246b55")},
	{"name": "湖水蓝", "color": Color("#286b82")},
	{"name": "暖酒红", "color": Color("#7a3f4a")},
	{"name": "深海蓝", "color": Color("#27446f")},
	{"name": "木桌棕", "color": Color("#77553d")},
	{"name": "暮光紫", "color": Color("#624b78")},
]

var game := GameState.new()
var selected_indices: Array[int] = []
var table_theme_index := 0

var background: ColorRect
var status_label: Label
var score_label: Label
var table_label: Label
var player_labels: Array[Label] = []
var avatar_nodes: Array[TextureRect] = []
var revealed_hand_boxes: Dictionary = {}
var hand_box: GridContainer
var play_button: Button
var pass_button: Button
var hint_button: Button
var hint_label: Label
var theme_button: Button
var ai_timer: Timer
var click_audio: AudioStreamPlayer
var play_audio: AudioStreamPlayer
var round_end_audio: AudioStreamPlayer
var previous_round_over := false
var round_dialog_shown := false
var hint_index := 0


func _ready() -> void:
	_build_ui()
	if game.has_saved_active_deal:
		_refresh()
		call_deferred("_show_resume_dialog")
	else:
		_start_game()


func _build_ui() -> void:
	background = ColorRect.new()
	background.color = TABLE_THEMES[table_theme_index].color
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var title := Label.new()
	title.text = "掼蛋"
	title.position = Vector2(26, 18)
	title.add_theme_font_size_override("font_size", 38)
	add_child(title)

	status_label = Label.new()
	status_label.position = Vector2(26, 70)
	status_label.add_theme_font_size_override("font_size", 22)
	add_child(status_label)

	score_label = Label.new()
	score_label.position = Vector2(26, 154)
	score_label.add_theme_font_size_override("font_size", 24)
	score_label.add_theme_color_override("font_color", Color("#f9d77e"))
	add_child(score_label)

	_add_robot_seat(2, Vector2(500, 190), 1)
	_add_robot_seat(3, Vector2(55, 280), 0)
	_add_robot_seat(1, Vector2(985, 280), 2)

	var human_label := Label.new()
	human_label.position = Vector2(26, 628)
	human_label.add_theme_font_size_override("font_size", 24)
	add_child(human_label)
	player_labels.append(human_label)

	table_label = Label.new()
	table_label.position = Vector2(410, 350)
	table_label.size = Vector2(360, 135)
	table_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	table_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	table_label.add_theme_font_size_override("font_size", 28)
	table_label.add_theme_stylebox_override("normal", _panel_style(Color("#ffffff22"), 18, Color("#ffffff55")))
	table_label.pivot_offset = table_label.size / 2.0
	add_child(table_label)

	var hand_scroll := ScrollContainer.new()
	hand_scroll.position = Vector2(26, 670)
	hand_scroll.size = Vector2(1128, 200)
	add_child(hand_scroll)

	hand_box = GridContainer.new()
	hand_box.columns = 14
	hand_box.add_theme_constant_override("h_separation", 7)
	hand_box.add_theme_constant_override("v_separation", 7)
	hand_scroll.add_child(hand_box)

	play_button = _action_button("出牌", Vector2(400, 570), Color("#f6c453"))
	play_button.pressed.connect(_on_play_pressed)

	pass_button = _action_button("不出", Vector2(535, 570), Color("#d8e0e5"))
	pass_button.pressed.connect(_on_pass_pressed)

	hint_button = _action_button("提示", Vector2(670, 570), Color("#b9d8ef"))
	hint_button.pressed.connect(_on_hint_pressed)

	hint_label = Label.new()
	hint_label.position = Vector2(810, 584)
	hint_label.size = Vector2(380, 50)
	hint_label.add_theme_font_size_override("font_size", 17)
	add_child(hint_label)

	var restart_button := _small_button("重新发牌", Vector2(1012, 22), 140)
	restart_button.pressed.connect(_start_game)

	theme_button = _small_button("", Vector2(846, 22), 152)
	theme_button.pressed.connect(_cycle_table_theme)
	_update_theme_button()

	var menu_button := _small_button("☰ 菜单", Vector2(720, 22), 112)
	menu_button.pressed.connect(_show_menu)

	ai_timer = Timer.new()
	ai_timer.wait_time = 0.7
	ai_timer.one_shot = true
	ai_timer.timeout.connect(_take_ai_turn)
	add_child(ai_timer)

	click_audio = _audio_player(CLICK_SOUND)
	play_audio = _audio_player(PLAY_CARD_SOUND)
	round_end_audio = _audio_player(ROUND_END_SOUND)


func _add_robot_seat(player: int, position: Vector2, texture_index: int) -> void:
	var avatar := TextureRect.new()
	avatar.texture = ROBOT_TEXTURES[texture_index]
	avatar.position = position
	avatar.size = Vector2(72, 72)
	avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	avatar.stretch_mode = TextureRect.STRETCH_SCALE
	avatar.pivot_offset = avatar.size / 2.0
	add_child(avatar)
	avatar_nodes.append(avatar)

	var label := Label.new()
	label.position = position + Vector2(-59, 76)
	label.size = Vector2(190, 34)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 23)
	add_child(label)
	player_labels.append(label)

	var card_back := Label.new()
	card_back.text = "▣ ▣ ▣"
	card_back.position = position + Vector2(-6, 109)
	card_back.add_theme_color_override("font_color", Color("#f0d59a"))
	card_back.add_theme_font_size_override("font_size", 20)
	add_child(card_back)

	var revealed_hand := GridContainer.new()
	revealed_hand.columns = 9 if player == 2 else 4
	revealed_hand.position = _revealed_hand_position(player)
	revealed_hand.add_theme_constant_override("h_separation", 3)
	revealed_hand.add_theme_constant_override("v_separation", 3)
	add_child(revealed_hand)
	revealed_hand_boxes[player] = revealed_hand

	_start_idle_animation(avatar)


func _start_game() -> void:
	game.deal()
	selected_indices = []
	previous_round_over = false
	round_dialog_shown = false
	_reset_hints()
	_play_click()
	_refresh()
	_queue_ai_if_needed()


func _refresh() -> void:
	for child in hand_box.get_children():
		child.queue_free()

	for index in game.hands[HUMAN].size():
		var card: Dictionary = game.hands[HUMAN][index]
		var button := Button.new()
		button.text = _card_face_text(card)
		button.custom_minimum_size = Vector2(72, 92)
		button.toggle_mode = true
		button.button_pressed = index in selected_indices
		button.disabled = game.current_player != HUMAN or game.is_over()
		button.add_theme_font_size_override("font_size", 25)
		button.add_theme_color_override("font_color", _card_color(card))
		button.add_theme_color_override("font_pressed_color", _card_color(card))
		button.add_theme_color_override("font_hover_color", _card_color(card))
		button.add_theme_color_override("font_disabled_color", Color("#777777"))
		button.add_theme_stylebox_override("normal", _card_style(Color("#fffdf6"), Color("#d9d0bd")))
		button.add_theme_stylebox_override("hover", _card_style(Color("#fff3cf"), Color("#f6c453")))
		button.add_theme_stylebox_override("pressed", _card_style(Color("#ffe39a"), Color("#f6c453"), 5))
		button.add_theme_stylebox_override("disabled", _card_style(Color("#e9e5dc"), Color("#c9c3b8")))
		button.pressed.connect(_select_card.bind(index))
		hand_box.add_child(button)

	_refresh_revealed_hands()

	var player_order := [2, 3, 1, 0]
	for label_index in player_labels.size():
		var player: int = player_order[label_index]
		var marker := "  ● 当前" if game.current_player == player and not game.is_over() else ""
		player_labels[label_index].text = "%s：%d 张%s" % [
			GameState.PLAYER_NAMES[player],
			game.hands[player].size(),
			marker,
		]

	if game.last_play.is_empty():
		table_label.text = "桌面\n等待领出"
	else:
		table_label.text = "%s\n%s 出牌" % [
			CardRules.play_label(game.last_play, game.level_rank),
			GameState.PLAYER_NAMES[game.last_player],
		]

	status_label.text = game.result_text() if game.is_over() else "当前级牌：%s　我方等级：%s　对方等级：%s\n红心级牌 * 可作为万能牌" % [
		game.level_rank,
		game.team_levels[0],
		game.team_levels[1],
	]
	if not game.is_over() and not game.tribute_summary.is_empty():
		status_label.text += "\n%s" % game.tribute_summary
	score_label.position.y = status_label.position.y + status_label.get_line_count() * 30 + 12
	score_label.text = game.score_text()
	if game.is_over() and not previous_round_over:
		round_end_audio.play()
		call_deferred("_show_round_end_dialog")
	previous_round_over = game.is_over()
	play_button.disabled = game.current_player != HUMAN or not _selected_cards_are_playable() or game.is_over()
	pass_button.disabled = game.current_player != HUMAN or game.last_play.is_empty() or game.is_over()
	hint_button.disabled = game.current_player != HUMAN or game.is_over()


func _select_card(index: int) -> void:
	_play_click()
	if index in selected_indices:
		selected_indices.erase(index)
	else:
		selected_indices.append(index)
	_refresh()


func _on_play_pressed() -> void:
	if game.play_cards(HUMAN, selected_indices):
		play_audio.play()
		selected_indices = []
		_reset_hints()
		_animate_table_play()
		_refresh()
		_queue_ai_if_needed()


func _on_pass_pressed() -> void:
	if game.pass_turn(HUMAN):
		_play_click()
		selected_indices = []
		_reset_hints()
		_refresh()
		_queue_ai_if_needed()


func _queue_ai_if_needed() -> void:
	if not game.is_over() and game.current_player != HUMAN:
		ai_timer.start()


func _take_ai_turn() -> void:
	var player := game.current_player
	var card_indices := game.first_ai_play(player)
	if not card_indices.is_empty():
		game.play_cards(player, card_indices)
		play_audio.play()
		_animate_robot_play(player)
		_animate_table_play()
	else:
		game.pass_turn(player)
	_reset_hints()
	_refresh()
	_queue_ai_if_needed()


func _selected_cards_are_playable() -> bool:
	var cards: Array = []
	for index in selected_indices:
		cards.append(game.hands[HUMAN][index])
	return game.can_play(cards)


func _on_hint_pressed() -> void:
	_play_click()
	var suggestions := game.human_play_suggestions()
	if suggestions.is_empty():
		selected_indices = []
		if not game.last_play.is_empty() and game.pass_turn(HUMAN):
			hint_label.text = "没有可压过的牌，已自动不出"
			_refresh()
			_queue_ai_if_needed()
			return
		hint_label.text = "请领出一组牌"
		_refresh()
		return
	if hint_index >= suggestions.size():
		hint_index = 0
	selected_indices.assign(suggestions[hint_index])
	var play := CardRules.analyze(_selected_cards(), game.level_rank)
	hint_label.text = "建议 %d/%d：%s\n%s" % [
		hint_index + 1,
		suggestions.size(),
		play.name,
		CardRules.hint_explanation(_selected_cards(), game.level_rank),
	]
	hint_index += 1
	_refresh()


func _selected_cards() -> Array:
	var cards: Array = []
	for index in selected_indices:
		cards.append(game.hands[HUMAN][index])
	return cards


func _reset_hints() -> void:
	hint_index = 0
	if hint_label:
		hint_label.text = ""


func _cycle_table_theme() -> void:
	_play_click()
	table_theme_index = (table_theme_index + 1) % TABLE_THEMES.size()
	background.color = TABLE_THEMES[table_theme_index].color
	_update_theme_button()
	var tween := create_tween()
	tween.tween_property(background, "modulate", Color("#ffffffaa"), 0.12)
	tween.tween_property(background, "modulate", Color.WHITE, 0.2)


func _update_theme_button() -> void:
	theme_button.text = "桌布：%s" % TABLE_THEMES[table_theme_index].name


func _animate_table_play() -> void:
	table_label.scale = Vector2(0.86, 0.86)
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(table_label, "scale", Vector2.ONE, 0.28)


func _animate_robot_play(player: int) -> void:
	var avatar_index := [2, 3, 1].find(player)
	if avatar_index < 0:
		return
	var avatar := avatar_nodes[avatar_index]
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK)
	tween.tween_property(avatar, "scale", Vector2(1.16, 1.16), 0.16)
	tween.tween_property(avatar, "scale", Vector2.ONE, 0.2)


func _start_idle_animation(avatar: TextureRect) -> void:
	var tween := create_tween().set_loops()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(avatar, "rotation_degrees", 2.0, 1.4)
	tween.tween_property(avatar, "rotation_degrees", -2.0, 1.4)


func _card_face_text(card: Dictionary) -> String:
	if card.suit.is_empty():
		return card.rank
	var wild_marker := "\n*" if CardRules.is_wild(card, game.level_rank) else ""
	return "%s\n%s%s" % [card.rank, card.suit, wild_marker]


func _card_color(card: Dictionary) -> Color:
	return Color("#c93b42") if card.suit in ["♥", "♦"] else Color("#20242a")


func _refresh_revealed_hands() -> void:
	var reveal := game.hands[HUMAN].is_empty()
	for player in revealed_hand_boxes:
		var box: GridContainer = revealed_hand_boxes[player]
		for child in box.get_children():
			child.queue_free()
		box.visible = reveal
		if not reveal:
			continue
		for card in game.hands[player]:
			var label := Label.new()
			label.text = CardRules.label(card, game.level_rank)
			label.custom_minimum_size = Vector2(42, 30)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.add_theme_font_size_override("font_size", 15)
			label.add_theme_color_override("font_color", _card_color(card))
			label.add_theme_stylebox_override("normal", _card_style(Color("#fffdf6"), Color("#d9d0bd"), 1))
			box.add_child(label)


func _revealed_hand_position(player: int) -> Vector2:
	if player == 2:
		return Vector2(380, 300)
	if player == 3:
		return Vector2(145, 250)
	return Vector2(850, 250)


func _action_button(text: String, position: Vector2, fill: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.position = position
	button.size = Vector2(120, 54)
	button.add_theme_font_size_override("font_size", 23)
	button.add_theme_color_override("font_color", Color("#24282d"))
	button.add_theme_stylebox_override("normal", _panel_style(fill, 12))
	button.add_theme_stylebox_override("hover", _panel_style(fill.lightened(0.12), 12))
	button.add_theme_stylebox_override("pressed", _panel_style(fill.darkened(0.1), 12))
	add_child(button)
	return button


func _small_button(text: String, position: Vector2, width := 160) -> Button:
	var button := Button.new()
	button.text = text
	button.position = position
	button.size = Vector2(width, 44)
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_stylebox_override("normal", _panel_style(Color("#132d2dbb"), 10))
	button.add_theme_stylebox_override("hover", _panel_style(Color("#1b4242dd"), 10))
	add_child(button)
	return button


func _show_menu() -> void:
	_play_click()
	var dialog := ConfirmationDialog.new()
	dialog.title = "菜单"
	dialog.dialog_text = "选择要查看的内容"
	dialog.ok_button_text = "查看规则"
	dialog.add_button("查看战绩", true, "history")
	dialog.add_button("关闭", true, "close")
	dialog.confirmed.connect(_show_rules)
	dialog.custom_action.connect(_on_menu_action)
	add_child(dialog)
	dialog.popup_centered(Vector2i(420, 230))


func _on_menu_action(action: StringName) -> void:
	_play_click()
	if action == "history":
		_show_history()


func _show_rules() -> void:
	_play_click()
	var dialog := AcceptDialog.new()
	dialog.title = "掼蛋规则速览"
	dialog.dialog_text = """目标
两副牌，四人对家组队。先出完牌者为上游，先打过 A 的队伍获胜。

出牌
依次压牌或选择“不出”。三家不出后，由最后出牌者领出下一圈。

常见牌型
单张、对子、三同张、三带二、顺子、三连对、二连三、炸弹、同花顺、天王炸。

级牌与万能牌
当前级牌高于 A、低于小王。红心级牌 * 可以替代普通牌组成牌型。

升级
上游与二游为同队：升 3 级。
上游与三游为同队：升 2 级。
上游与下游为同队：升 1 级。

继续比赛
每副牌结束后可选择开始下一副。顶部比分会保留双方等级，菜单中的“查看战绩”可查看每副记录。
比赛进度自动保存到本机，重新安装应用后仍会恢复。"""
	add_child(dialog)
	dialog.popup_centered(Vector2i(700, 620))


func _show_history() -> void:
	_play_click()
	var dialog := AcceptDialog.new()
	dialog.title = "比赛战绩"
	dialog.dialog_text = "%s\n\n%s" % [game.score_text(), game.history_text()]
	add_child(dialog)
	dialog.popup_centered(Vector2i(680, 500))


func _show_round_end_dialog() -> void:
	if round_dialog_shown:
		return
	round_dialog_shown = true
	var dialog := ConfirmationDialog.new()
	dialog.title = "本副牌结束"
	dialog.dialog_text = "%s\n\n是否开始下一副牌？" % game.result_text()
	dialog.ok_button_text = "开始下一副"
	dialog.cancel_button_text = "暂不继续"
	dialog.confirmed.connect(_start_game)
	add_child(dialog)
	dialog.popup_centered(Vector2i(620, 360))


func _show_resume_dialog() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "发现未完成牌局"
	dialog.dialog_text = "上次牌局可能被异常中断。\n\n是否继续上次的牌局？"
	dialog.ok_button_text = "继续打"
	dialog.cancel_button_text = "重新开局"
	dialog.confirmed.connect(_resume_saved_game)
	dialog.canceled.connect(_restart_interrupted_game)
	add_child(dialog)
	dialog.popup_centered(Vector2i(560, 300))


func _resume_saved_game() -> void:
	_refresh()
	_queue_ai_if_needed()


func _restart_interrupted_game() -> void:
	game.discard_active_deal()
	game.save_match()
	_start_game()


func _card_style(fill: Color, border: Color, width := 2) -> StyleBoxFlat:
	var style := _panel_style(fill, 8, border)
	style.border_width_left = width
	style.border_width_top = width
	style.border_width_right = width
	style.border_width_bottom = width
	style.shadow_color = Color("#00000055")
	style.shadow_size = 4
	style.shadow_offset = Vector2(2, 3)
	return style


func _panel_style(fill: Color, radius: int, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	return style


func _audio_player(stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	add_child(player)
	return player


func _play_click() -> void:
	if click_audio:
		click_audio.play()
