# HogDrop - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

extends Control

## Główna scena rozgrywki HogDrop (split-screen pionowy: plansza u góry, panel graczy u dołu).

var _board_view: BoardView
var _hole_counter_lbl: Label
var _tabs_container: HBoxContainer
var _tab_panels: Array[PanelContainer] = []
var _tab_labels: Array[Label] = []

var _active_card_panel: PanelContainer
var _active_player_title: Label
var _active_pigs_text: Label
var _pigs_visual_grid: GridContainer
var _status_left_label: Label
var _status_right_label: Label
var _die_widget: DieWidget
var _roll_value_label: Label
var _roll_button: Button
var _pass_button: Button
var _quick_sound_icon: SpeakerIcon
var _quick_vib_icon: VibrateIcon

var _exit_overlay: ColorRect
var _win_overlay: ColorRect
var _win_title_label: Label
var _win_stats_label: Label
var _win_rematch_btn: Button
var _net_pause_overlay: ColorRect
var _net_pause_title: Label
var _net_pause_body: Label

var _is_animating_roll: bool = false
var _is_exit_popup_open: bool = false
var _is_net_paused: bool = false
var _ai_session_id: int = 0
var _bold_font: FontVariation


func _ready() -> void:
	# Zabezpieczenie na wypadek uruchomienia samej sceny Game.tscn (F6)
	if GameState.players.is_empty():
		GameState.start_new_game()

	_bold_font = FontVariation.new()
	_bold_font.base_font = ThemeDB.fallback_font
	_bold_font.variation_embolden = 0.72

	_connect_net_signals()
	_build_ui()
	var init_msg := I18n.t("game_r1_start") if GameState.total_rolls_count == 0 else I18n.t("game_resumed", [GameState.get_current_player().get("name", "")])
	_refresh_all_ui(init_msg)
	_maybe_start_bot_turn()


func _exit_tree() -> void:
	_disconnect_net_signals()


func _connect_net_signals() -> void:
	if GameState.net == null:
		return
	if not GameState.net.net_roll_received.is_connected(_on_net_roll_received):
		GameState.net.net_roll_received.connect(_on_net_roll_received)
	if not GameState.net.net_pass_received.is_connected(_on_net_pass_received):
		GameState.net.net_pass_received.connect(_on_net_pass_received)
	if not GameState.net.net_rematch_received.is_connected(_on_net_rematch_received):
		GameState.net.net_rematch_received.connect(_on_net_rematch_received)
	if not GameState.net.peer_disconnected.is_connected(_on_net_peer_disconnected):
		GameState.net.peer_disconnected.connect(_on_net_peer_disconnected)
	if not GameState.net.player_connection_paused.is_connected(_on_net_player_paused):
		GameState.net.player_connection_paused.connect(_on_net_player_paused)
	if not GameState.net.player_connection_resumed.is_connected(_on_net_player_resumed):
		GameState.net.player_connection_resumed.connect(_on_net_player_resumed)


func _disconnect_net_signals() -> void:
	if GameState.net == null:
		return
	if GameState.net.net_roll_received.is_connected(_on_net_roll_received):
		GameState.net.net_roll_received.disconnect(_on_net_roll_received)
	if GameState.net.net_pass_received.is_connected(_on_net_pass_received):
		GameState.net.net_pass_received.disconnect(_on_net_pass_received)
	if GameState.net.net_rematch_received.is_connected(_on_net_rematch_received):
		GameState.net.net_rematch_received.disconnect(_on_net_rematch_received)
	if GameState.net.peer_disconnected.is_connected(_on_net_peer_disconnected):
		GameState.net.peer_disconnected.disconnect(_on_net_peer_disconnected)
	if GameState.net.player_connection_paused.is_connected(_on_net_player_paused):
		GameState.net.player_connection_paused.disconnect(_on_net_player_paused)
	if GameState.net.player_connection_resumed.is_connected(_on_net_player_resumed):
		GameState.net.player_connection_resumed.disconnect(_on_net_player_resumed)


func _build_ui() -> void:
	# Ciepłe tło drewnianego stołu w zagrodzie
	var bg := FarmBackground.new()
	bg.style_mode = "game"
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# Główny kontener z bezpiecznymi marginesami Androida
	var safe_margin := MarginContainer.new()
	safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if GameState.landscape_mode:
		UIStyle.apply_safe_margins(safe_margin, 28, 28, 36)
	else:
		UIStyle.apply_safe_margins(safe_margin, 64, 48, 28)
	add_child(safe_margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 18)
	safe_margin.add_child(root_vbox)

	# --- GÓRNY STAŁY PASEK (w pionie u góry ekranu, w poziomie TYLKO nad prawym panelem graczy!) ---
	var header_card := PanelContainer.new()
	header_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_card.add_theme_stylebox_override("panel", UIStyle.make_panel(UIStyle.CARD_BG, UIStyle.CARD_BORDER, 22, 3, 6))

	var header_pad := MarginContainer.new()
	header_pad.add_theme_constant_override("margin_top", 10 if GameState.landscape_mode else 12)
	header_pad.add_theme_constant_override("margin_bottom", 10 if GameState.landscape_mode else 12)
	header_pad.add_theme_constant_override("margin_left", 18)
	header_pad.add_theme_constant_override("margin_right", 14)
	header_card.add_child(header_pad)

	var top_bar := HBoxContainer.new()
	top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_theme_constant_override("separation", 14)
	header_pad.add_child(top_bar)

	var mini_pig := PigIcon.new()
	mini_pig.custom_minimum_size = Vector2(54, 54)
	top_bar.add_child(mini_pig)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 0)
	top_bar.add_child(title_col)

	var game_title := Label.new()
	game_title.text = "HogDrop"
	game_title.add_theme_font_size_override("font_size", 34 if GameState.landscape_mode else 38)
	game_title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	title_col.add_child(game_title)

	_hole_counter_lbl = Label.new()
	_hole_counter_lbl.text = I18n.t("game_in_pen", [0])
	_hole_counter_lbl.add_theme_font_size_override("font_size", 22 if GameState.landscape_mode else 23)
	_hole_counter_lbl.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	title_col.add_child(_hole_counter_lbl)

	# Szybkie przełączniki Dźwięku i Wibracji bezpośrednio na ekranie gry
	var sound_btn := Button.new()
	sound_btn.custom_minimum_size = Vector2(64, 64)
	sound_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_tactile_button(
		sound_btn,
		UIStyle.BTN_NEUTRAL,
		UIStyle.BTN_NEUTRAL_HOVER,
		Color("#D8C1A4"),
		UIStyle.WOOD_DARK,
		16,
		22
	)
	sound_btn.pressed.connect(func():
		GameState.set_sound_enabled(not GameState.sound_enabled)
		if _quick_sound_icon != null:
			_quick_sound_icon.is_on = GameState.sound_enabled
	)
	top_bar.add_child(sound_btn)

	var sound_center := CenterContainer.new()
	sound_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sound_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sound_btn.add_child(sound_center)

	_quick_sound_icon = SpeakerIcon.new()
	_quick_sound_icon.custom_minimum_size = Vector2(38, 38)
	_quick_sound_icon.is_on = GameState.sound_enabled
	_quick_sound_icon.icon_color = UIStyle.WOOD_DARK
	sound_center.add_child(_quick_sound_icon)

	var vib_btn := Button.new()
	vib_btn.custom_minimum_size = Vector2(64, 64)
	vib_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_tactile_button(
		vib_btn,
		UIStyle.BTN_NEUTRAL,
		UIStyle.BTN_NEUTRAL_HOVER,
		Color("#D8C1A4"),
		UIStyle.WOOD_DARK,
		16,
		22
	)
	vib_btn.pressed.connect(func():
		GameState.set_vibration_enabled(not GameState.vibration_enabled)
		if _quick_vib_icon != null:
			_quick_vib_icon.is_on = GameState.vibration_enabled
		if GameState.vibration_enabled:
			GameState.vibrate_roll()
	)
	top_bar.add_child(vib_btn)

	var vib_center := CenterContainer.new()
	vib_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vib_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vib_btn.add_child(vib_center)

	_quick_vib_icon = VibrateIcon.new()
	_quick_vib_icon.custom_minimum_size = Vector2(38, 38)
	_quick_vib_icon.is_on = GameState.vibration_enabled
	_quick_vib_icon.icon_color = UIStyle.WOOD_DARK
	vib_center.add_child(_quick_vib_icon)

	var exit_btn := Button.new()
	exit_btn.text = I18n.t("btn_exit")
	exit_btn.custom_minimum_size = Vector2(142, 64)
	exit_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_tactile_button(
		exit_btn,
		UIStyle.BTN_NEUTRAL,
		UIStyle.BTN_NEUTRAL_HOVER,
		Color("#D8C1A4"),
		UIStyle.WOOD_DARK,
		18,
		27
	)
	exit_btn.pressed.connect(_open_exit_popup)
	top_bar.add_child(exit_btn)

	if not GameState.landscape_mode:
		root_vbox.add_child(header_card)

	# --- PODZIAŁ EKRANU: PIONOWY (plansza góra / panel dół) lub POZIOMY (plansza na pełną wysokość po lewej / header + panel po prawej) ---
	var split_container: BoxContainer = HBoxContainer.new() if GameState.landscape_mode else VBoxContainer.new()
	split_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split_container.add_theme_constant_override("separation", 24 if GameState.landscape_mode else 18)
	root_vbox.add_child(split_container)

	# PLANSZA 1:1
	var board_holder := AspectRatioContainer.new()
	board_holder.ratio = 1.0
	board_holder.stretch_mode = AspectRatioContainer.STRETCH_FIT
	board_holder.alignment_horizontal = AspectRatioContainer.ALIGNMENT_CENTER
	board_holder.alignment_vertical = AspectRatioContainer.ALIGNMENT_CENTER if GameState.landscape_mode else AspectRatioContainer.ALIGNMENT_BEGIN
	board_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_holder.size_flags_stretch_ratio = 1.05 if GameState.landscape_mode else 1.14
	split_container.add_child(board_holder)

	_board_view = BoardView.new()
	_board_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_holder.add_child(_board_view)

	# PRAWA KOLUMNA (w poziomie: header + panel graczy) lub DOLNA POŁOWA (w pionie: sam panel graczy)
	var right_or_bottom_host: VBoxContainer
	if GameState.landscape_mode:
		var right_col := VBoxContainer.new()
		right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
		right_col.size_flags_stretch_ratio = 1.05
		right_col.add_theme_constant_override("separation", 16)
		split_container.add_child(right_col)
		right_col.add_child(header_card)
		right_or_bottom_host = right_col
	else:
		right_or_bottom_host = null

	# PANEL GRACZY Z ZAKŁADKAMI
	var bottom_section := VBoxContainer.new()
	bottom_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_section.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bottom_section.size_flags_stretch_ratio = 1.0 if GameState.landscape_mode else 0.84
	bottom_section.add_theme_constant_override("separation", 0)
	if right_or_bottom_host != null:
		right_or_bottom_host.add_child(bottom_section)
	else:
		split_container.add_child(bottom_section)

	# Pasek zakładek graczy
	_tabs_container = HBoxContainer.new()
	_tabs_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs_container.add_theme_constant_override("separation", 8)
	bottom_section.add_child(_tabs_container)

	_tab_panels.clear()
	_tab_labels.clear()
	for i in range(GameState.players.size()):
		var tab_panel := PanelContainer.new()
		tab_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_panel.custom_minimum_size = Vector2(0, 74)
		_tabs_container.add_child(tab_panel)

		var tab_lbl := Label.new()
		tab_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tab_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tab_lbl.clip_text = true
		tab_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tab_lbl.add_theme_font_size_override("font_size", 25)
		tab_panel.add_child(tab_lbl)

		_tab_panels.append(tab_panel)
		_tab_labels.append(tab_lbl)

	# Rozwinięta karta aktywnego gracza
	_active_card_panel = PanelContainer.new()
	_active_card_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_active_card_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bottom_section.add_child(_active_card_panel)

	var card_pad := MarginContainer.new()
	card_pad.add_theme_constant_override("margin_top", 22)
	card_pad.add_theme_constant_override("margin_bottom", 22)
	card_pad.add_theme_constant_override("margin_left", 24)
	card_pad.add_theme_constant_override("margin_right", 24)
	_active_card_panel.add_child(card_pad)

	var card_vbox := VBoxContainer.new()
	card_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card_vbox.add_theme_constant_override("separation", 18)
	card_pad.add_child(card_vbox)

	# Wiersz nagłówka karty aktywnego gracza
	var player_header := HBoxContainer.new()
	player_header.add_theme_constant_override("separation", 12)
	card_vbox.add_child(player_header)

	_active_player_title = Label.new()
	_active_player_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_active_player_title.add_theme_font_size_override("font_size", 36)
	_active_player_title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	player_header.add_child(_active_player_title)

	_active_pigs_text = Label.new()
	_active_pigs_text.add_theme_font_size_override("font_size", 30)
	_active_pigs_text.add_theme_color_override("font_color", UIStyle.PIG_PINK_PRESSED)
	player_header.add_child(_active_pigs_text)

	# Graficzna siatka świnek aktywnego gracza — hojne, wyraźne świnki wypełniające szerokość
	var pigs_bg := PanelContainer.new()
	pigs_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if GameState.landscape_mode:
		pigs_bg.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pigs_bg.size_flags_stretch_ratio = 1.65
		pigs_bg.custom_minimum_size = Vector2(0, 252)
	else:
		pigs_bg.custom_minimum_size = Vector2(0, 232)
	pigs_bg.add_theme_stylebox_override("panel", UIStyle.make_panel(Color("#FAF1E4"), Color("#E6D4BC"), 18, 2, 0))
	card_vbox.add_child(pigs_bg)

	var pigs_margin := MarginContainer.new()
	pigs_margin.add_theme_constant_override("margin_top", 10)
	pigs_margin.add_theme_constant_override("margin_bottom", 10)
	pigs_margin.add_theme_constant_override("margin_left", 14)
	pigs_margin.add_theme_constant_override("margin_right", 14)
	pigs_bg.add_child(pigs_margin)

	var pigs_center := CenterContainer.new()
	pigs_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pigs_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pigs_margin.add_child(pigs_center)

	_pigs_visual_grid = GridContainer.new()
	_pigs_visual_grid.columns = 10
	_pigs_visual_grid.add_theme_constant_override("h_separation", 8)
	_pigs_visual_grid.add_theme_constant_override("v_separation", 6)
	pigs_center.add_child(_pigs_visual_grid)

	# Pasek statusu / komunikatu tury: ZAWSZE stała 1 linia (nigdy nie przeskakuje w górę/dół!)
	var status_row := HBoxContainer.new()
	status_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	status_row.custom_minimum_size = Vector2(0, 42)
	status_row.add_theme_constant_override("separation", 12)
	card_vbox.add_child(status_row)

	_status_left_label = Label.new()
	_status_left_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_left_label.size_flags_stretch_ratio = 0.85
	_status_left_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_status_left_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_left_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_status_left_label.clip_text = true
	_status_left_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_left_label.add_theme_font_size_override("font_size", 22)
	_status_left_label.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	status_row.add_child(_status_left_label)

	_status_right_label = Label.new()
	_status_right_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_right_label.size_flags_stretch_ratio = 1.15
	_status_right_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_right_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_right_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_status_right_label.clip_text = true
	_status_right_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_right_label.add_theme_font_size_override("font_size", 22)
	_status_right_label.add_theme_color_override("font_color", UIStyle.TEXT_MAIN)
	status_row.add_child(_status_right_label)

	# Wiersz przycisków akcji: [ Rzut kostką z ikoną ] + [ Pas ]
	var actions_row := HBoxContainer.new()
	actions_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions_row.add_theme_constant_override("separation", 18)
	card_vbox.add_child(actions_row)

	# Przycisk rzutu kostką (3D dotykowy, z wbudowaną kostką i wynikiem)
	_roll_button = Button.new()
	_roll_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roll_button.size_flags_stretch_ratio = 1.65
	_roll_button.custom_minimum_size = Vector2(0, 106)
	_roll_button.focus_mode = Control.FOCUS_NONE
	UIStyle.style_tactile_button(
		_roll_button,
		UIStyle.PIG_PINK,
		UIStyle.PIG_PINK_HOVER,
		UIStyle.PIG_PINK_PRESSED,
		Color.WHITE,
		22,
		30
	)
	_roll_button.pressed.connect(_on_roll_pressed)
	actions_row.add_child(_roll_button)

	var roll_inner := HBoxContainer.new()
	roll_inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	roll_inner.alignment = BoxContainer.ALIGNMENT_CENTER
	roll_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	roll_inner.add_theme_constant_override("separation", 16)
	_roll_button.add_child(roll_inner)

	_die_widget = DieWidget.new()
	_die_widget.custom_minimum_size = Vector2(72, 72)
	_die_widget.mouse_filter = Control.MOUSE_FILTER_IGNORE
	roll_inner.add_child(_die_widget)

	var roll_text_col := VBoxContainer.new()
	roll_text_col.alignment = BoxContainer.ALIGNMENT_CENTER
	roll_text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	roll_text_col.add_theme_constant_override("separation", 0)
	roll_inner.add_child(roll_text_col)

	var roll_main_lbl := Label.new()
	roll_main_lbl.text = I18n.t("btn_roll")
	roll_main_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	roll_main_lbl.add_theme_font_size_override("font_size", 30)
	roll_main_lbl.add_theme_color_override("font_color", Color.WHITE)
	roll_text_col.add_child(roll_main_lbl)

	_roll_value_label = Label.new()
	_roll_value_label.text = I18n.t("game_result", ["—"])
	_roll_value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_roll_value_label.add_theme_font_size_override("font_size", 22)
	_roll_value_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.96, 0.92))
	roll_text_col.add_child(_roll_value_label)

	# Przycisk Pas (3D dotykowy)
	_pass_button = Button.new()
	_pass_button.text = I18n.t("btn_pass")
	_pass_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pass_button.size_flags_stretch_ratio = 1.0
	_pass_button.custom_minimum_size = Vector2(0, 106)
	_pass_button.focus_mode = Control.FOCUS_NONE
	UIStyle.style_tactile_button(
		_pass_button,
		UIStyle.ACCENT_GREEN,
		UIStyle.ACCENT_GREEN_HOVER,
		Color("#236E44"),
		Color.WHITE,
		22,
		34
	)
	_pass_button.pressed.connect(_on_pass_pressed)
	actions_row.add_child(_pass_button)

	# --- POPUPY (Wyjście, Wygrana, Pauza sieciowa / Reconnect) ---
	_build_exit_popup()
	_build_win_popup()
	_build_net_pause_popup()


func _build_exit_popup() -> void:
	_exit_overlay = ColorRect.new()
	_exit_overlay.color = Color(0.10, 0.06, 0.03, 0.62)
	_exit_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_exit_overlay.visible = false
	_exit_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_exit_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_exit_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(820, 0)
	card.add_theme_stylebox_override("panel", UIStyle.make_panel(UIStyle.CARD_BG, UIStyle.CARD_BORDER, 30, 3, 12))
	center.add_child(card)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 44)
	pad.add_theme_constant_override("margin_bottom", 40)
	pad.add_theme_constant_override("margin_left", 40)
	pad.add_theme_constant_override("margin_right", 40)
	card.add_child(pad)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 34)
	pad.add_child(vbox)

	var prompt := Label.new()
	prompt.text = I18n.t("game_exit_prompt")
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt.add_theme_font_size_override("font_size", 36)
	prompt.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	vbox.add_child(prompt)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 24)
	vbox.add_child(btn_row)

	# Oba przyciski bez domyślnego fokusu ani domyślnego podświetlenia
	var yes_btn := Button.new()
	yes_btn.text = I18n.t("btn_yes")
	yes_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	yes_btn.custom_minimum_size = Vector2(0, 96)
	yes_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_button(
		yes_btn,
		UIStyle.BTN_NEUTRAL,
		UIStyle.BTN_NEUTRAL_HOVER,
		Color("#D6BE9F"),
		UIStyle.TEXT_MAIN,
		22,
		UIStyle.BTN_NEUTRAL_BORDER,
		2,
		34
	)
	yes_btn.pressed.connect(_on_exit_confirm_yes)
	btn_row.add_child(yes_btn)

	var no_btn := Button.new()
	no_btn.text = I18n.t("btn_no")
	no_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	no_btn.custom_minimum_size = Vector2(0, 96)
	no_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_button(
		no_btn,
		UIStyle.BTN_NEUTRAL,
		UIStyle.BTN_NEUTRAL_HOVER,
		Color("#D6BE9F"),
		UIStyle.TEXT_MAIN,
		22,
		UIStyle.BTN_NEUTRAL_BORDER,
		2,
		34
	)
	no_btn.pressed.connect(_on_exit_confirm_no)
	btn_row.add_child(no_btn)


func _build_win_popup() -> void:
	_win_overlay = ColorRect.new()
	_win_overlay.color = Color(0.10, 0.06, 0.03, 0.68)
	_win_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_win_overlay.visible = false
	_win_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_win_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_win_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(840, 0)
	card.add_theme_stylebox_override("panel", UIStyle.make_panel(UIStyle.CARD_BG, UIStyle.PIG_PINK, 32, 4, 14))
	center.add_child(card)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 44)
	pad.add_theme_constant_override("margin_bottom", 42)
	pad.add_theme_constant_override("margin_left", 40)
	pad.add_theme_constant_override("margin_right", 40)
	card.add_child(pad)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 24)
	pad.add_child(vbox)

	var pig_holder := CenterContainer.new()
	vbox.add_child(pig_holder)

	var winner_pig := PigIcon.new()
	winner_pig.custom_minimum_size = Vector2(150, 150)
	pig_holder.add_child(winner_pig)

	_win_title_label = Label.new()
	_win_title_label.text = "Wygrywa Gracz!"
	_win_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_win_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_win_title_label.add_theme_font_size_override("font_size", 48)
	_win_title_label.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	vbox.add_child(_win_title_label)

	_win_stats_label = Label.new()
	_win_stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_win_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_win_stats_label.add_theme_font_size_override("font_size", 28)
	_win_stats_label.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	vbox.add_child(_win_stats_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 20)
	vbox.add_child(btn_row)

	_win_rematch_btn = Button.new()
	_win_rematch_btn.text = I18n.t("btn_rematch")
	_win_rematch_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_win_rematch_btn.custom_minimum_size = Vector2(0, 104)
	_win_rematch_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_tactile_button(
		_win_rematch_btn,
		UIStyle.PIG_PINK,
		UIStyle.PIG_PINK_HOVER,
		UIStyle.PIG_PINK_PRESSED,
		Color.WHITE,
		22,
		36
	)
	_win_rematch_btn.pressed.connect(_on_rematch_pressed)
	btn_row.add_child(_win_rematch_btn)

	var menu_btn := Button.new()
	menu_btn.text = I18n.t("btn_menu")
	menu_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_btn.custom_minimum_size = Vector2(0, 100)
	menu_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_button(
		menu_btn,
		UIStyle.BTN_NEUTRAL,
		UIStyle.BTN_NEUTRAL_HOVER,
		Color("#D6BE9F"),
		UIStyle.WOOD_DARK,
		22,
		UIStyle.BTN_NEUTRAL_BORDER,
		2,
		34
	)
	menu_btn.pressed.connect(_on_exit_confirm_yes)
	btn_row.add_child(menu_btn)


func _build_net_pause_popup() -> void:
	_net_pause_overlay = ColorRect.new()
	_net_pause_overlay.color = Color(0.10, 0.06, 0.03, 0.68)
	_net_pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_net_pause_overlay.visible = false
	add_child(_net_pause_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_net_pause_overlay.add_child(center)

	var popup_card := PanelContainer.new()
	popup_card.custom_minimum_size = Vector2(840, 0)
	popup_card.add_theme_stylebox_override("panel", UIStyle.make_panel(UIStyle.CARD_BG, UIStyle.PIG_PINK, 30, 4, 14))
	center.add_child(popup_card)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 40)
	pad.add_theme_constant_override("margin_bottom", 36)
	pad.add_theme_constant_override("margin_left", 38)
	pad.add_theme_constant_override("margin_right", 38)
	popup_card.add_child(pad)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 22)
	pad.add_child(vbox)

	_net_pause_title = Label.new()
	_net_pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_net_pause_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_net_pause_title.add_theme_font_size_override("font_size", 40)
	_net_pause_title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	vbox.add_child(_net_pause_title)

	_net_pause_body = Label.new()
	_net_pause_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_net_pause_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_net_pause_body.add_theme_font_size_override("font_size", 28)
	_net_pause_body.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	vbox.add_child(_net_pause_body)

	var exit_net_btn := Button.new()
	exit_net_btn.text = I18n.t("btn_menu")
	exit_net_btn.custom_minimum_size = Vector2(0, 94)
	exit_net_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exit_net_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_button(
		exit_net_btn,
		Color("#F3DFDC"),
		Color("#ECD0CC"),
		Color("#DFB8B2"),
		Color("#8E2C2F"),
		20,
		Color("#D9ACA6"),
		2,
		32
	)
	exit_net_btn.pressed.connect(_on_exit_confirm_yes)
	vbox.add_child(exit_net_btn)


func _refresh_all_ui(status_msg: String = "") -> void:
	_hole_counter_lbl.text = I18n.t("game_in_pen", [GameState.pigs_in_hole])

	var active_idx := GameState.current_player_index
	var active_player := GameState.get_current_player()
	var active_color: Color = active_player.get("color", UIStyle.PIG_PINK)

	# Aktualizacja zakładek wszystkich graczy (poniżej 10 świnek = BOLD!)
	for i in range(GameState.players.size()):
		var p: Dictionary = GameState.players[i]
		var p_pigs: int = int(p["pigs"])
		var is_active := (i == active_idx)
		var is_low := (p_pigs < 10)
		var lbl := _tab_labels[i]
		lbl.text = "%s (%d)" % [p["name"], p_pigs]

		if is_low:
			lbl.add_theme_font_override("font", _bold_font)
			lbl.add_theme_font_size_override("font_size", 27)
		else:
			lbl.remove_theme_font_override("font")
			lbl.add_theme_font_size_override("font_size", 25)

		var tab_sb := StyleBoxFlat.new()
		tab_sb.corner_radius_top_left = 20
		tab_sb.corner_radius_top_right = 20
		tab_sb.corner_radius_bottom_left = 0
		tab_sb.corner_radius_bottom_right = 0
		tab_sb.content_margin_left = 10
		tab_sb.content_margin_right = 10

		if is_active:
			tab_sb.bg_color = UIStyle.CARD_BG
			tab_sb.border_color = active_color
			tab_sb.border_width_top = 5
			tab_sb.border_width_left = 3
			tab_sb.border_width_right = 3
			tab_sb.border_width_bottom = 0
			lbl.add_theme_color_override("font_color", Color("#C42F4E") if is_low else UIStyle.WOOD_DARK)
		else:
			tab_sb.bg_color = Color("#E7D8C5")
			tab_sb.border_color = UIStyle.CARD_BORDER
			tab_sb.border_width_top = 2
			tab_sb.border_width_left = 2
			tab_sb.border_width_right = 2
			tab_sb.border_width_bottom = 2
			lbl.add_theme_color_override("font_color", Color("#A6334B") if is_low else UIStyle.TEXT_MUTED)

		_tab_panels[i].add_theme_stylebox_override("panel", tab_sb)

	# Styl karty aktywnego gracza dopasowany do jego zakładki
	var card_sb := UIStyle.make_panel(UIStyle.CARD_BG, active_color, 24, 3, 6)
	card_sb.corner_radius_top_left = 0 if active_idx == 0 else 20
	card_sb.corner_radius_top_right = 0 if active_idx == GameState.players.size() - 1 else 20
	_active_card_panel.add_theme_stylebox_override("panel", card_sb)

	# Nagłówek i świnki: w Multiplayerze (Opcja 2) ZAWSZE pokazujemy TWOJE własne świnki!
	var displayed_player := GameState.get_displayed_player()
	var bot_suffix := " (Bot)" if bool(displayed_player.get("is_bot", false)) else ""
	_active_player_title.text = "%s%s" % [displayed_player.get("name", ""), bot_suffix]

	var pigs_count: int = int(displayed_player.get("pigs", 0))
	_active_pigs_text.text = I18n.t("game_pigs_count", [pigs_count])
	_rebuild_pigs_visual(pigs_count)

	if not status_msg.is_empty():
		_set_status_message(status_msg)

	# Kostka
	_die_widget.die_value = GameState.last_roll
	_roll_value_label.text = I18n.t("game_result", [str(GameState.last_roll) if GameState.last_roll > 0 else "—"])

	# Stan przycisków: w 1. rundzie przycisk Pas jest całkowicie ukryty (dokładnie 2 rzuty)
	var is_first_round := GameState.is_first_turn_for_current_player()
	var human_can_act := GameState.is_local_players_turn() and (not _is_animating_roll) and (not GameState.is_game_over()) and (not _is_exit_popup_open) and (not _is_net_paused)
	_roll_button.disabled = not human_can_act

	_pass_button.visible = not is_first_round
	_pass_button.disabled = (not human_can_act) or (not GameState.can_pass_now())
	_pass_button.text = I18n.t("btn_pass")
	_pass_button.add_theme_font_size_override("font_size", 34)

	if _quick_sound_icon != null:
		_quick_sound_icon.is_on = GameState.sound_enabled
	if _quick_vib_icon != null:
		_quick_vib_icon.is_on = GameState.vibration_enabled

	_board_view.refresh()


func _set_status_message(msg: String) -> void:
	var parts := msg.split("\n", false, 1)
	if parts.size() >= 2:
		_status_left_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_status_left_label.text = parts[0].strip_edges()
		_status_right_label.text = parts[1].strip_edges()
		_status_right_label.visible = true
	else:
		_status_left_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_status_left_label.text = msg.strip_edges()
		_status_right_label.text = ""
		_status_right_label.visible = false


func _rebuild_pigs_visual(count: int) -> void:
	for child in _pigs_visual_grid.get_children():
		child.queue_free()

	if count <= 0:
		_pigs_visual_grid.columns = 1
		var empty_lbl := Label.new()
		empty_lbl.text = I18n.t("game_no_pigs")
		empty_lbl.add_theme_font_size_override("font_size", 28)
		empty_lbl.add_theme_color_override("font_color", UIStyle.ACCENT_GREEN)
		_pigs_visual_grid.add_child(empty_lbl)
		return

	# Zawsze grupujemy: Big Pig (×10) -> Skrzynka (×5) -> pojedyncze świnki (×1).
	# Nawet przy maksymalnych 59 świnkach (5×10 + 1×5 + 4×1) to maksymalnie 6 dużych ikon + 4 małe = ZAWSZE max 2 rzędy!
	var big_px: int = 132 if GameState.landscape_mode else 142
	var pack_px: int = 116 if GameState.landscape_mode else 124
	var single_px: int = 92 if GameState.landscape_mode else 96
	var sep: int = 8 if GameState.landscape_mode else 10

	@warning_ignore("integer_division")
	var tens: int = count / 10
	@warning_ignore("integer_division")
	var fives: int = (count % 10) / 5
	var singles: int = count % 5

	var major_count: int = tens + fives

	_pigs_visual_grid.columns = 1
	var layout_container := VBoxContainer.new()
	layout_container.alignment = BoxContainer.ALIGNMENT_CENTER
	layout_container.add_theme_constant_override("separation", 8)
	_pigs_visual_grid.add_child(layout_container)

	# Grupa dużych nominałów: najpierw Big Pig (×10), potem skrzynka (×5)
	if major_count > 0:
		var major_row := HBoxContainer.new()
		major_row.alignment = BoxContainer.ALIGNMENT_CENTER
		major_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		major_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		major_row.add_theme_constant_override("separation", sep)
		layout_container.add_child(major_row)

		for _i in range(tens):
			var big_icon := PigIcon.new()
			big_icon.badge_text = "×10"
			big_icon.custom_minimum_size = Vector2(big_px, big_px)
			big_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			big_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			major_row.add_child(big_icon)

		for _i in range(fives):
			var pack_icon := PigIcon.new()
			pack_icon.badge_text = "×5"
			pack_icon.custom_minimum_size = Vector2(pack_px, pack_px)
			pack_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			pack_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			major_row.add_child(pack_icon)

	# Pojedyncze świnki (×1)
	if singles > 0:
		var singles_row := HBoxContainer.new()
		singles_row.alignment = BoxContainer.ALIGNMENT_CENTER
		singles_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		singles_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		singles_row.add_theme_constant_override("separation", sep)
		layout_container.add_child(singles_row)

		for _i in range(singles):
			var single_icon := PigIcon.new()
			single_icon.custom_minimum_size = Vector2(single_px, single_px)
			single_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			single_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			singles_row.add_child(single_icon)


func _on_roll_pressed() -> void:
	if _is_animating_roll or not GameState.is_local_players_turn() or GameState.is_game_over():
		return
	if GameState.is_network_game:
		_roll_button.disabled = true
		_pass_button.disabled = true
		GameState.net.request_roll()
		return
	await _perform_roll_sequence()


func _on_pass_pressed() -> void:
	if _is_animating_roll or not GameState.is_local_players_turn() or not GameState.can_pass_now() or GameState.is_game_over():
		return
	if GameState.is_network_game:
		_roll_button.disabled = true
		_pass_button.disabled = true
		GameState.net.request_pass()
		return
	_execute_pass_turn()


func _execute_pass_turn() -> void:
	GameState.sfx.play_pass()
	var prev_name: String = GameState.get_current_player()["name"]
	GameState.pass_turn()
	GameState.save_match_state()
	var next_name: String = GameState.get_current_player()["name"]
	var line2 := I18n.t("game_pass_next_r1", [next_name]) if GameState.is_first_turn_for_current_player() else I18n.t("game_pass_next", [next_name])
	_refresh_all_ui(I18n.t("game_player_passed", [prev_name, line2]))
	_maybe_start_bot_turn()


func _on_net_roll_received(player_index: int, face: int) -> void:
	if not GameState.is_network_game or GameState.is_game_over():
		return
	if player_index != GameState.current_player_index:
		GameState.current_player_index = clampi(player_index, 0, GameState.players.size() - 1)
	await _perform_roll_sequence(face)


func _on_net_pass_received(player_index: int) -> void:
	if not GameState.is_network_game or GameState.is_game_over():
		return
	if player_index == GameState.current_player_index:
		_execute_pass_turn()


func _on_net_rematch_received() -> void:
	_ai_session_id += 1
	_is_animating_roll = false
	_win_overlay.visible = false
	_refresh_all_ui(I18n.t("game_new_match", [GameState.get_current_player()["name"]]))


func _on_net_player_paused(player_name: String) -> void:
	if not GameState.is_network_game:
		return
	_is_net_paused = true
	_net_pause_title.text = I18n.t("mp_player_dropped_title", [player_name])
	_net_pause_body.text = I18n.t("mp_player_dropped_body")
	_net_pause_overlay.visible = true
	_refresh_all_ui()


func _on_net_player_resumed(player_name: String) -> void:
	if not GameState.is_network_game:
		return
	_is_net_paused = false
	_net_pause_overlay.visible = false
	_refresh_all_ui(I18n.t("mp_player_rejoined", [player_name, GameState.get_current_player().get("name", "")]))


func _on_net_peer_disconnected(_reason: String) -> void:
	if not GameState.is_network_game:
		return
	_is_animating_roll = false
	_is_net_paused = true
	_net_pause_title.text = I18n.t("mp_host_left_title")
	_net_pause_body.text = I18n.t("mp_host_left_body")
	_net_pause_overlay.visible = true
	_refresh_all_ui(I18n.t("mp_game_disconnected"))


func _perform_roll_sequence(forced_face: int = -1) -> Dictionary:
	_is_animating_roll = true
	_roll_button.disabled = true
	_pass_button.disabled = true
	GameState.vibrate_roll()
	GameState.sfx.play_dice_roll()

	# Najpierw wylosuj (lub użyj sieciowej) docelową ściankę, żeby kostka płynnie wylądowała DOKŁADNIE na niej!
	var rolled_face: int = forced_face if (forced_face >= 1 and forced_face <= 6) else GameState.roll_random_face()
	_die_widget.play_roll_to(rolled_face, 1.25)
	await get_tree().create_timer(1.25).timeout

	if not is_inside_tree():
		return {}

	var p_name: String = str(GameState.get_current_player()["name"])
	var will_bust: bool = GameState.is_zone_full(rolled_face)

	# FAZA 1 WPADKI: wyraźnie pokaż i potrząśnij TYM pełnym polem przez ~1.5s, zanim świnki odlecą!
	if will_bust:
		_roll_value_label.text = I18n.t("game_result", [str(rolled_face)])
		_set_status_message("%s\n%s" % [
			I18n.t("game_bust_warn_l1", [rolled_face, rolled_face]),
			I18n.t("game_bust_warn_l2", [p_name]),
		])
		_board_view.trigger_bust_warning(rolled_face, 1.50)
		GameState.vibrate_bust()
		GameState.sfx.play_bust()
		await get_tree().create_timer(1.50).timeout
		if not is_inside_tree():
			return {}

	# Zapisz stan planszy przed zastosowaniem wyniku, żeby zanimować odlatujące świnki
	var slots_before: Dictionary = GameState.board_slots.duplicate()
	var result: Dictionary = GameState.apply_roll(rolled_face)
	_is_animating_roll = false

	if result.is_empty():
		return {}

	var roll: int = int(result["roll"])
	var action: String = str(result["action"])
	var line1 := ""
	var line2 := ""

	match action:
		"hole":
			_board_view.trigger_hole_effect()
			GameState.vibrate_six()
			GameState.sfx.play_hole()
			line1 = I18n.t("game_rolled_6_l1")
			line2 = I18n.t("game_rolled_6_l2", [p_name])
		"placed":
			_board_view.trigger_place_effect(roll, int(result["slot_index"]))
			GameState.sfx.play_place()
			line1 = I18n.t("game_rolled_n_l1", [roll])
			line2 = I18n.t("game_rolled_n_l2", [int(result["occupied_after"]), int(result["capacity"])])
		"bust":
			_board_view.trigger_bust_effect(roll, true, slots_before)
			var taken: int = int(result["count"])
			var noun := I18n.pig_noun(taken)
			line1 = I18n.t("game_bust_l1", [roll, roll])
			line2 = I18n.t("game_bust_l2", [p_name, taken, noun])

	var first_turn_done_now: bool = bool(result.get("first_turn_completed", false))
	if action != "bust" and not bool(result.get("won", false)):
		if first_turn_done_now:
			line1 += I18n.t("game_r1_done_tag")
		elif GameState.is_first_turn_for_current_player():
			line1 += I18n.t("game_r1_more_tag")

	_refresh_all_ui("%s\n%s" % [line1, line2])
	GameState.save_match_state()

	if bool(result.get("won", false)):
		GameState.clear_saved_match()
		_show_win_popup()
		return result

	if action == "bust" or first_turn_done_now:
		_is_animating_roll = true
		_roll_button.disabled = true
		_pass_button.disabled = true
		var sid := _ai_session_id
		var wait_time := 1.25 if action == "bust" else 0.90
		await get_tree().create_timer(wait_time).timeout
		if not is_inside_tree() or sid != _ai_session_id or GameState.is_game_over():
			return result
		_is_animating_roll = false
		GameState.pass_turn()
		GameState.save_match_state()
		var next_name: String = str(GameState.get_current_player()["name"])
		var next_line := I18n.t("game_pass_next_r1", [next_name]) if GameState.is_first_turn_for_current_player() else I18n.t("game_pass_next", [next_name])
		_refresh_all_ui(I18n.t("game_turn_end", [p_name, next_line]))
		_maybe_start_bot_turn()

	return result


func _maybe_start_bot_turn() -> void:
	if GameState.is_network_game or GameState.is_game_over() or _is_exit_popup_open:
		return
	if not GameState.is_current_player_bot():
		return

	_ai_session_id += 1
	var my_session := _ai_session_id
	_run_bot_turn(my_session)


func _run_bot_turn(session_id: int) -> void:
	while is_inside_tree() and session_id == _ai_session_id and GameState.is_current_player_bot() and not GameState.is_game_over():
		if _is_exit_popup_open:
			await get_tree().create_timer(0.15).timeout
			continue

		await get_tree().create_timer(GameState.AI_STEP_DELAY).timeout
		if not is_inside_tree() or session_id != _ai_session_id or GameState.is_game_over():
			return
		if _is_exit_popup_open:
			continue

		# Jeśli komputer wykonał już wymagane rzuty (2 w 1. turze, 1 w kolejnych), decyduje czy spasować
		if GameState.can_pass_now() and GameState.should_bot_pass():
			var bot_name: String = str(GameState.get_current_player()["name"])
			GameState.pass_turn()
			var next_name: String = str(GameState.get_current_player()["name"])
			var next_line := I18n.t("game_pass_next_r1", [next_name]) if GameState.is_first_turn_for_current_player() else I18n.t("game_pass_next", [next_name])
			_refresh_all_ui(I18n.t("game_bot_passed", [bot_name, next_line]))
			_maybe_start_bot_turn()
			return

		var res := await _perform_roll_sequence()
		if res.is_empty() or bool(res.get("won", false)) or bool(res.get("turn_ended", false)):
			return


func _open_exit_popup() -> void:
	_is_exit_popup_open = true
	_exit_overlay.visible = true
	# Upewnij się, że żaden przycisk w popupie nie ma fokusu ani podświetlenia
	get_viewport().gui_release_focus()
	_refresh_all_ui()


func _on_exit_confirm_no() -> void:
	_is_exit_popup_open = false
	_exit_overlay.visible = false
	get_viewport().gui_release_focus()
	_refresh_all_ui()


func _on_exit_confirm_yes() -> void:
	_ai_session_id += 1
	if GameState.is_network_game:
		GameState.net.stop_all()
	elif not GameState.is_game_over():
		GameState.save_match_state()
	get_tree().change_scene_to_file("res://scenes/Menu.tscn")


func _show_win_popup() -> void:
	_ai_session_id += 1
	GameState.sfx.play_win()
	var winner: Dictionary = GameState.players[GameState.winner_index]
	_win_title_label.text = I18n.t("game_winner_title", [winner["name"]])
	_win_stats_label.text = I18n.t("game_winner_stats", [GameState.total_rolls_count, GameState.pigs_in_hole])
	if _win_rematch_btn != null:
		_win_rematch_btn.visible = (not GameState.is_network_game) or GameState.net.is_host()
	_win_overlay.visible = true
	get_viewport().gui_release_focus()


func _on_rematch_pressed() -> void:
	_ai_session_id += 1
	if GameState.is_network_game:
		if GameState.net.is_host():
			GameState.net.request_rematch()
		return
	_win_overlay.visible = false
	GameState.start_new_game()
	_refresh_all_ui(I18n.t("game_new_match", [GameState.get_current_player()["name"]]))
	_maybe_start_bot_turn()
