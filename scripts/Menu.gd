# HogDrop - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

extends Control

## Ekran powitalny HogDrop z menu głównym i podmenu Ustawień (PL / EN / DE).

const HOGWORKS_LOGO_PATH: String = "res://pictures/hogworks_logo.png"

enum MenuView {
	HOME,
	SETTINGS,
	SETTINGS_PLAYERS,
	SETTINGS_HAPTICS,
	SETTINGS_LANGUAGE,
	SETTINGS_RULES,
	SETTINGS_ABOUT,
	MP_MODE,
	MP_WLAN_ROLE,
	MP_HOST_LOBBY,
	MP_GUEST_LOBBY,
}

var _current_view: MenuView = MenuView.HOME
var _safe_margin: MarginContainer
var _content_host: VBoxContainer
var _hogworks_logo_tex: Texture2D = null

var _player_count_buttons: Array[Button] = []
var _human_count_buttons: Array[Button] = []
var _difficulty_buttons: Array[Button] = []
var _game_level_buttons: Array[Button] = []
var _players_list_box: VBoxContainer
var _bot_section_label: Label
var _level_hint_label: Label
var _rules_tab: int = 0 # 0 = ilustrowane karty zasad, 1 = interaktywny pokaz na żywo

# Multiplayer lobby UI
var _mp_use_bluetooth: bool = false
var _mp_device_name: String = ""
var _mp_mode_status_lbl: Label
var _mp_pen_radar: PenRadarView
var _mp_host_start_btn: Button
var _mp_host_vis_btn: Button
var _mp_bt_vis_timer: float = 0.0
var _mp_host_pool_buttons: Array[Button] = []
var _mp_guest_status_lbl: Label
var _mp_guest_connect_btn: Button
var _mp_discovered_hosts: Array = []
var _mp_guest_joined: bool = false


func _ready() -> void:
	if ResourceLoader.exists(HOGWORKS_LOGO_PATH):
		_hogworks_logo_tex = load(HOGWORKS_LOGO_PATH)
	_mp_device_name = GameState.get_local_device_name()
	_connect_net_signals()
	_build_shell()
	_show_view(MenuView.HOME)
	get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	_disconnect_net_signals()


func _process(delta: float) -> void:
	if _current_view == MenuView.MP_HOST_LOBBY and _mp_use_bluetooth and _mp_host_vis_btn != null:
		if _mp_bt_vis_timer > 0.0:
			_mp_bt_vis_timer = maxf(0.0, _mp_bt_vis_timer - delta)
			var secs := int(ceil(_mp_bt_vis_timer))
			if secs > 0:
				_mp_host_vis_btn.text = I18n.t("mp_bt_visible_countdown", [secs])
			else:
				_mp_host_vis_btn.text = I18n.t("mp_bt_visible_expired")


func _connect_net_signals() -> void:
	if GameState.net == null:
		return
	if not GameState.net.hosts_discovered.is_connected(_on_net_hosts_discovered):
		GameState.net.hosts_discovered.connect(_on_net_hosts_discovered)
	if not GameState.net.lobby_updated.is_connected(_on_net_lobby_updated):
		GameState.net.lobby_updated.connect(_on_net_lobby_updated)
	if not GameState.net.guest_connected.is_connected(_on_net_guest_connected):
		GameState.net.guest_connected.connect(_on_net_guest_connected)
	if not GameState.net.connection_failed.is_connected(_on_net_connection_failed):
		GameState.net.connection_failed.connect(_on_net_connection_failed)
	if not GameState.net.game_started.is_connected(_on_net_game_started):
		GameState.net.game_started.connect(_on_net_game_started)
	if not GameState.net.peer_disconnected.is_connected(_on_net_peer_disconnected):
		GameState.net.peer_disconnected.connect(_on_net_peer_disconnected)
	if not GameState.net.bt_permissions_ready.is_connected(_on_net_bt_permissions_ready):
		GameState.net.bt_permissions_ready.connect(_on_net_bt_permissions_ready)


func _disconnect_net_signals() -> void:
	if GameState.net == null:
		return
	if GameState.net.hosts_discovered.is_connected(_on_net_hosts_discovered):
		GameState.net.hosts_discovered.disconnect(_on_net_hosts_discovered)
	if GameState.net.lobby_updated.is_connected(_on_net_lobby_updated):
		GameState.net.lobby_updated.disconnect(_on_net_lobby_updated)
	if GameState.net.guest_connected.is_connected(_on_net_guest_connected):
		GameState.net.guest_connected.disconnect(_on_net_guest_connected)
	if GameState.net.connection_failed.is_connected(_on_net_connection_failed):
		GameState.net.connection_failed.disconnect(_on_net_connection_failed)
	if GameState.net.game_started.is_connected(_on_net_game_started):
		GameState.net.game_started.disconnect(_on_net_game_started)
	if GameState.net.peer_disconnected.is_connected(_on_net_peer_disconnected):
		GameState.net.peer_disconnected.disconnect(_on_net_peer_disconnected)
	if GameState.net.bt_permissions_ready.is_connected(_on_net_bt_permissions_ready):
		GameState.net.bt_permissions_ready.disconnect(_on_net_bt_permissions_ready)


func _on_viewport_resized() -> void:
	_apply_menu_margins()
	if _safe_margin != null:
		_safe_margin.queue_sort()
	if _content_host != null:
		_content_host.queue_sort()


func _build_shell() -> void:
	var bg := FarmBackground.new()
	bg.style_mode = "menu"
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_safe_margin = MarginContainer.new()
	_safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_apply_menu_margins()
	add_child(_safe_margin)

	_content_host = VBoxContainer.new()
	_content_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_host.add_theme_constant_override("separation", 24)
	_safe_margin.add_child(_content_host)


func _apply_menu_margins() -> void:
	if _safe_margin == null:
		return
	if GameState.landscape_mode:
		var side_m: int = 120 if (_current_view == MenuView.HOME or _current_view == MenuView.SETTINGS_ABOUT or _current_view == MenuView.SETTINGS_RULES) else 260
		UIStyle.apply_safe_margins(_safe_margin, 44, 52, side_m)
	else:
		UIStyle.apply_safe_margins(_safe_margin, 72, 56, 40)


func _clear_content() -> void:
	for child in _content_host.get_children():
		_content_host.remove_child(child)
		child.queue_free()
	_player_count_buttons.clear()
	_human_count_buttons.clear()
	_difficulty_buttons.clear()
	_game_level_buttons.clear()
	_players_list_box = null
	_bot_section_label = null
	_level_hint_label = null
	_mp_mode_status_lbl = null
	_mp_pen_radar = null
	_mp_host_start_btn = null
	_mp_host_vis_btn = null
	_mp_bt_vis_timer = 0.0
	_mp_host_pool_buttons.clear()
	_mp_guest_status_lbl = null
	_mp_guest_connect_btn = null


func _show_view(view: MenuView) -> void:
	if _current_view in [MenuView.MP_HOST_LOBBY, MenuView.MP_GUEST_LOBBY] and not (view in [MenuView.MP_HOST_LOBBY, MenuView.MP_GUEST_LOBBY]):
		GameState.net.stop_all()
	_current_view = view
	_apply_menu_margins()
	_clear_content()

	match view:
		MenuView.HOME:
			_build_home_view()
		MenuView.SETTINGS:
			_build_settings_hub_view()
		MenuView.SETTINGS_PLAYERS:
			_build_players_settings_view()
		MenuView.SETTINGS_HAPTICS:
			_build_haptics_settings_view()
		MenuView.SETTINGS_LANGUAGE:
			_build_language_settings_view()
		MenuView.SETTINGS_RULES:
			_build_rules_view()
		MenuView.SETTINGS_ABOUT:
			_build_about_view()
		MenuView.MP_MODE:
			_build_mp_mode_view()
		MenuView.MP_WLAN_ROLE:
			_build_mp_wlan_role_view()
		MenuView.MP_HOST_LOBBY:
			_build_mp_host_lobby_view()
		MenuView.MP_GUEST_LOBBY:
			_build_mp_guest_lobby_view()

	# Stała stopka studia HogWorks na samym dole wszystkich ekranów Menu (oprócz ekranu „O grze”)
	if view != MenuView.SETTINGS_ABOUT:
		_add_studio_footer()


func _add_studio_footer() -> void:
	var has_vertical_expander := false
	for child in _content_host.get_children():
		if child is Control and ((child as Control).size_flags_vertical & Control.SIZE_EXPAND) != 0:
			has_vertical_expander = true
			break
	if not has_vertical_expander:
		var push_spacer := Control.new()
		push_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_content_host.add_child(push_spacer)

	var is_land := GameState.landscape_mode
	var btn_h := 62 if is_land else 80
	var logo_px := 56 if is_land else 72
	var font_px := 23 if is_land else 26

	var footer_center := CenterContainer.new()
	footer_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_host.add_child(footer_center)

	var studio_btn := Button.new()
	studio_btn.flat = true
	studio_btn.focus_mode = Control.FOCUS_NONE
	studio_btn.custom_minimum_size = Vector2(540, btn_h)
	studio_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var empty_sb := StyleBoxEmpty.new()
	studio_btn.add_theme_stylebox_override("normal", empty_sb)
	studio_btn.add_theme_stylebox_override("hover", empty_sb)
	studio_btn.add_theme_stylebox_override("pressed", empty_sb)
	studio_btn.add_theme_stylebox_override("focus", empty_sb)
	studio_btn.pressed.connect(func():
		OS.shell_open("https://hogworks.de")
	)
	footer_center.add_child(studio_btn)

	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	studio_btn.add_child(row)

	if _hogworks_logo_tex != null:
		var logo_rect := TextureRect.new()
		logo_rect.texture = _hogworks_logo_tex
		logo_rect.custom_minimum_size = Vector2(logo_px, logo_px)
		logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		logo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		logo_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(logo_rect)

	var lbl := Label.new()
	lbl.text = "by HogWorks  •  hogworks.de"
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", font_px)
	lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.add_theme_color_override("font_outline_color", Color("#FFF9EE", 0.90))
	row.add_child(lbl)


# =============================================================================
# 1. EKRAN GŁÓWNY (HOME)
# =============================================================================

func _build_home_view() -> void:
	var is_land := GameState.landscape_mode

	# Nagłówek: świnka + HogDrop + podtytuł (z miękką jasną obwódką, żeby napis był ZAWSZE czytelny na każdym tle)
	var header_box := VBoxContainer.new()
	header_box.alignment = BoxContainer.ALIGNMENT_CENTER
	header_box.add_theme_constant_override("separation", 8)

	var pig_holder := CenterContainer.new()
	header_box.add_child(pig_holder)

	var hero_pig := PigIcon.new()
	hero_pig.custom_minimum_size = Vector2(184, 184) if is_land else Vector2(168, 168)
	pig_holder.add_child(hero_pig)

	var title_lbl := Label.new()
	title_lbl.text = "HogDrop"
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 86 if is_land else 92)
	title_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	title_lbl.add_theme_constant_override("outline_size", 10)
	title_lbl.add_theme_color_override("font_outline_color", Color("#FFF9EE", 0.94))
	header_box.add_child(title_lbl)

	var subtitle := Label.new()
	subtitle.text = I18n.t("subtitle")
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", 28 if is_land else 32)
	subtitle.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	subtitle.add_theme_constant_override("outline_size", 6)
	subtitle.add_theme_color_override("font_outline_color", Color("#FFF9EE", 0.94))
	header_box.add_child(subtitle)

	# Karta z przyciskami głównymi (w poziomie zgrabniejsza i smuklejsza)
	var menu_card := _make_card()
	menu_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var card_vbox := _make_card_vbox(menu_card, 22 if is_land else 28, 12 if is_land else 16)

	# 1) START (lub [ Graj dalej | Nowa gra ] jeśli jest zapisana przerwana partia!)
	if GameState.has_saved_match():
		var play_row := HBoxContainer.new()
		play_row.add_theme_constant_override("separation", 14)
		card_vbox.add_child(play_row)

		var resume_btn := Button.new()
		resume_btn.text = I18n.t("btn_resume")
		resume_btn.custom_minimum_size = Vector2(0, 88 if is_land else 110)
		resume_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		resume_btn.focus_mode = Control.FOCUS_NONE
		UIStyle.style_tactile_button(
			resume_btn,
			UIStyle.ACCENT_GREEN,
			UIStyle.ACCENT_GREEN_HOVER,
			Color("#236E44"),
			Color.WHITE,
			22,
			32 if is_land else 36
		)
		resume_btn.pressed.connect(_on_resume_game_pressed)
		play_row.add_child(resume_btn)

		var new_btn := Button.new()
		new_btn.text = I18n.t("btn_start")
		new_btn.custom_minimum_size = Vector2(0, 88 if is_land else 110)
		new_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		new_btn.focus_mode = Control.FOCUS_NONE
		UIStyle.style_tactile_button(
			new_btn,
			UIStyle.PIG_PINK,
			UIStyle.PIG_PINK_HOVER,
			UIStyle.PIG_PINK_PRESSED,
			Color.WHITE,
			22,
			32 if is_land else 36
		)
		new_btn.pressed.connect(_on_start_game_pressed)
		play_row.add_child(new_btn)
	else:
		var start_btn := Button.new()
		start_btn.text = I18n.t("btn_start")
		start_btn.custom_minimum_size = Vector2(0, 88 if is_land else 110)
		start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		start_btn.focus_mode = Control.FOCUS_NONE
		UIStyle.style_tactile_button(
			start_btn,
			UIStyle.PIG_PINK,
			UIStyle.PIG_PINK_HOVER,
			UIStyle.PIG_PINK_PRESSED,
			Color.WHITE,
			24,
			36 if is_land else 42
		)
		start_btn.pressed.connect(_on_start_game_pressed)
		card_vbox.add_child(start_btn)

	# Podgląd aktualnych ustawień pod przyciskiem START
	var bots_count := GameState.total_players - GameState.human_players
	var summary_text := ""
	if bots_count > 0:
		var bot_word := I18n.t("bot_word_1") if bots_count == 1 else I18n.t("bot_word_many")
		summary_text = I18n.t("summary_bots", [
			GameState.total_players,
			GameState.human_players,
			bots_count,
			bot_word,
			GameState.get_difficulty_label(),
			GameState.get_game_length_label(),
			GameState.get_pigs_per_player(),
		])
	else:
		summary_text = I18n.t("summary_live", [
			GameState.total_players,
			GameState.get_game_length_label(),
			GameState.get_pigs_per_player(),
		])

	var summary_lbl := Label.new()
	summary_lbl.text = summary_text
	summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary_lbl.add_theme_font_size_override("font_size", 22 if is_land else 24)
	summary_lbl.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	card_vbox.add_child(summary_lbl)

	# 2) Multiplayer (WLAN / Bluetooth)
	var mp_btn := Button.new()
	mp_btn.text = I18n.t("btn_multiplayer")
	mp_btn.custom_minimum_size = Vector2(0, 76 if is_land else 94)
	mp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mp_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_tactile_button(
		mp_btn,
		Color("#2F6BB2"),
		Color("#3A7BC6"),
		Color("#22528C"),
		Color.WHITE,
		22,
		32 if is_land else 36
	)
	mp_btn.pressed.connect(_show_view.bind(MenuView.MP_MODE))
	card_vbox.add_child(mp_btn)

	# 3) Jak grać / Anleitung (własny pełny wiersz w ciepłym miodowo-słomkowym kolorze)
	var guide_btn := Button.new()
	guide_btn.text = I18n.t("btn_how_to_play")
	guide_btn.custom_minimum_size = Vector2(0, 68 if is_land else 84)
	guide_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guide_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_button(
		guide_btn,
		Color("#EED39B"),
		Color("#F5DFB0"),
		Color("#DFBE7E"),
		UIStyle.WOOD_DARK,
		20,
		Color("#C9A25F"),
		3,
		30 if is_land else 34
	)
	guide_btn.pressed.connect(func():
		_rules_tab = 0
		_show_view(MenuView.SETTINGS_RULES)
	)
	card_vbox.add_child(guide_btn)

	# 4) Ustawienia (pełny wiersz z kołem zębatym po prawej)
	var settings_btn := Button.new()
	settings_btn.custom_minimum_size = Vector2(0, 68 if is_land else 84)
	settings_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_button(
		settings_btn,
		UIStyle.BTN_NEUTRAL,
		UIStyle.BTN_NEUTRAL_HOVER,
		Color("#DAC3A6"),
		UIStyle.WOOD_DARK,
		20,
		UIStyle.BTN_NEUTRAL_BORDER,
		3,
		30 if is_land else 34
	)
	settings_btn.pressed.connect(_show_view.bind(MenuView.SETTINGS))
	card_vbox.add_child(settings_btn)

	var settings_inner := MarginContainer.new()
	settings_inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settings_inner.add_theme_constant_override("margin_left", 32)
	settings_inner.add_theme_constant_override("margin_right", 28)
	settings_btn.add_child(settings_inner)

	var settings_row := HBoxContainer.new()
	settings_row.alignment = BoxContainer.ALIGNMENT_CENTER
	settings_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settings_inner.add_child(settings_row)

	var gear_px := 40 if is_land else 46
	var left_balance := Control.new()
	left_balance.custom_minimum_size = Vector2(gear_px, gear_px)
	left_balance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settings_row.add_child(left_balance)

	var settings_lbl := Label.new()
	settings_lbl.text = I18n.t("btn_settings")
	settings_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settings_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	settings_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settings_lbl.add_theme_font_size_override("font_size", 30 if is_land else 34)
	settings_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	settings_row.add_child(settings_lbl)

	var gear := GearIcon.new()
	gear.custom_minimum_size = Vector2(gear_px, gear_px)
	gear.icon_color = UIStyle.WOOD_DARK
	settings_row.add_child(gear)

	# 4) Wyjdź z gry
	var quit_btn := Button.new()
	quit_btn.text = I18n.t("btn_quit")
	quit_btn.custom_minimum_size = Vector2(0, 64 if is_land else 80)
	quit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quit_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_button(
		quit_btn,
		Color("#F3DFDC"),
		Color("#ECD0CC"),
		Color("#DFB8B2"),
		Color("#8E2C2F"),
		20,
		Color("#D9ACA6"),
		2,
		30 if is_land else 34
	)
	quit_btn.pressed.connect(func():
		get_tree().quit()
	)
	card_vbox.add_child(quit_btn)

	# Układ główny: w Poziomie 2 kolumny obok siebie (lewo logo, prawo przyciski), w Pionie klasycznie pod sobą
	if is_land:
		var land_top_spacer := Control.new()
		land_top_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_content_host.add_child(land_top_spacer)

		var split := HBoxContainer.new()
		split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		split.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		split.alignment = BoxContainer.ALIGNMENT_CENTER
		split.add_theme_constant_override("separation", 56)
		_content_host.add_child(split)

		header_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		header_box.size_flags_stretch_ratio = 0.90
		split.add_child(header_box)

		menu_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		menu_card.size_flags_stretch_ratio = 1.10
		split.add_child(menu_card)

		var land_bot_spacer := Control.new()
		land_bot_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_content_host.add_child(land_bot_spacer)
	else:
		var top_spacer := Control.new()
		top_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		top_spacer.size_flags_stretch_ratio = 0.20
		_content_host.add_child(top_spacer)

		_content_host.add_child(header_box)

		var mid_spacer := Control.new()
		mid_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		mid_spacer.size_flags_stretch_ratio = 0.16
		_content_host.add_child(mid_spacer)

		_content_host.add_child(menu_card)

		var bot_spacer := Control.new()
		bot_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		bot_spacer.size_flags_stretch_ratio = 1.05
		_content_host.add_child(bot_spacer)

	# Dyskretna stopka: O grze + ramka wsparcia [ PayPal | Ko-fi ] z podpisem "Postaw mi kawę"
	var footer_row := HBoxContainer.new()
	footer_row.alignment = BoxContainer.ALIGNMENT_CENTER
	footer_row.add_theme_constant_override("separation", 14)
	_content_host.add_child(footer_row)

	var about_btn := Button.new()
	about_btn.text = I18n.t("btn_about")
	about_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	about_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	about_btn.size_flags_stretch_ratio = 0.52
	about_btn.custom_minimum_size = Vector2(0, 92 if is_land else 114)
	about_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_button(
		about_btn,
		Color("#FFF8EE", 0.94),
		Color("#FFFDF9"),
		Color("#E9D8C0"),
		UIStyle.WOOD_DARK,
		22,
		UIStyle.CARD_BORDER,
		2,
		24 if is_land else 26
	)
	about_btn.pressed.connect(_show_view.bind(MenuView.SETTINGS_ABOUT))
	footer_row.add_child(about_btn)

	# Ramka grupująca PayPal i Ko-fi z podpisem u dołu
	var support_frame := PanelContainer.new()
	support_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	support_frame.size_flags_stretch_ratio = 1.48
	support_frame.add_theme_stylebox_override("panel", UIStyle.make_panel(Color("#FFF8EE", 0.94), UIStyle.CARD_BORDER, 22, 2, 4))
	footer_row.add_child(support_frame)

	var support_pad := MarginContainer.new()
	support_pad.add_theme_constant_override("margin_top", 8 if is_land else 10)
	support_pad.add_theme_constant_override("margin_bottom", 6 if is_land else 8)
	support_pad.add_theme_constant_override("margin_left", 12)
	support_pad.add_theme_constant_override("margin_right", 12)
	support_frame.add_child(support_pad)

	var support_vbox := VBoxContainer.new()
	support_vbox.add_theme_constant_override("separation", 4 if is_land else 6)
	support_pad.add_child(support_vbox)

	var support_btns := HBoxContainer.new()
	support_btns.add_theme_constant_override("separation", 10)
	support_vbox.add_child(support_btns)

	var paypal_home_btn := Button.new()
	paypal_home_btn.text = "PayPal"
	paypal_home_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	paypal_home_btn.custom_minimum_size = Vector2(0, 54 if is_land else 68)
	paypal_home_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_button(
		paypal_home_btn,
		Color("#2B6CB0"),
		Color("#357CC8"),
		Color("#22568E"),
		Color.WHITE,
		16,
		Color("#1E4E82"),
		2,
		24 if is_land else 26
	)
	paypal_home_btn.pressed.connect(func():
		OS.shell_open("https://paypal.me/jarekporombka")
	)
	support_btns.add_child(paypal_home_btn)

	var kofi_home_btn := Button.new()
	kofi_home_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kofi_home_btn.custom_minimum_size = Vector2(0, 54 if is_land else 68)
	kofi_home_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_button(
		kofi_home_btn,
		Color("#FF5E5B"),
		Color("#FF7370"),
		Color("#E04845"),
		Color.WHITE,
		16,
		Color("#C93B38"),
		2,
		24 if is_land else 26
	)
	kofi_home_btn.pressed.connect(func():
		OS.shell_open("https://ko-fi.com/jarekporombka")
	)
	support_btns.add_child(kofi_home_btn)

	var kofi_inner := HBoxContainer.new()
	kofi_inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	kofi_inner.alignment = BoxContainer.ALIGNMENT_CENTER
	kofi_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kofi_inner.add_theme_constant_override("separation", 8)
	kofi_home_btn.add_child(kofi_inner)

	var kofi_icon := CoffeeIcon.new()
	kofi_icon.custom_minimum_size = Vector2(30, 30) if is_land else Vector2(36, 36)
	kofi_inner.add_child(kofi_icon)

	var kofi_lbl := Label.new()
	kofi_lbl.text = "Ko-fi"
	kofi_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kofi_lbl.add_theme_font_size_override("font_size", 24 if is_land else 26)
	kofi_lbl.add_theme_color_override("font_color", Color.WHITE)
	kofi_inner.add_child(kofi_lbl)

	var coffee_caption := Label.new()
	coffee_caption.text = I18n.t("buy_me_coffee")
	coffee_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	coffee_caption.add_theme_font_size_override("font_size", 19 if is_land else 21)
	coffee_caption.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	support_vbox.add_child(coffee_caption)


# =============================================================================
# 2. HUB USTAWIEŃ
# =============================================================================

func _build_settings_hub_view() -> void:
	_add_subpage_header(I18n.t("settings_title"), MenuView.HOME)

	var scroll := _make_touch_scroll()
	_content_host.add_child(scroll)

	# Karta kończy się dokładnie pod ostatnim przyciskiem (Język), odsłaniając świnkę na dole!
	var card := _make_card()
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	scroll.add_child(card)
	var vbox := _make_card_vbox(card, 28, 18)

	var vib_status := "ON" if GameState.vibration_enabled else "OFF"
	var snd_status := "ON" if GameState.sound_enabled else "OFF"
	var orient_status := I18n.t("orient_landscape") if GameState.landscape_mode else I18n.t("orient_portrait")

	_add_settings_tile(
		vbox,
		I18n.t("tile_players_title"),
		I18n.t("tile_players_sub", [GameState.total_players, GameState.get_game_length_label(), GameState.total_pigs_in_game]),
		MenuView.SETTINGS_PLAYERS,
		""
	)
	_add_settings_tile(
		vbox,
		I18n.t("tile_display_title"),
		I18n.t("tile_display_sub", [orient_status, snd_status, vib_status]),
		MenuView.SETTINGS_HAPTICS,
		""
	)
	_add_settings_tile(
		vbox,
		I18n.t("tile_lang_title"),
		I18n.current_language_name(),
		MenuView.SETTINGS_LANGUAGE,
		GameState.language
	)


func _add_settings_tile(parent: VBoxContainer, title: String, sub: String, target: MenuView, flag_code: String) -> void:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 102 if GameState.landscape_mode else 128)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_PASS
	UIStyle.style_button(
		btn,
		UIStyle.BTN_NEUTRAL,
		UIStyle.BTN_NEUTRAL_HOVER,
		Color("#DAC3A6"),
		UIStyle.WOOD_DARK,
		22,
		UIStyle.BTN_NEUTRAL_BORDER,
		2,
		32
	)
	btn.pressed.connect(_show_view.bind(target))
	parent.add_child(btn)

	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 28)
	pad.add_theme_constant_override("margin_right", 28)
	btn.add_child(pad)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 18)
	pad.add_child(row)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.alignment = BoxContainer.ALIGNMENT_CENTER
	text_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_col.add_theme_constant_override("separation", 4)
	row.add_child(text_col)

	var title_row := HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_theme_constant_override("separation", 14)
	text_col.add_child(title_row)

	var t_lbl := Label.new()
	t_lbl.text = title
	t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_lbl.add_theme_font_size_override("font_size", 34)
	t_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	title_row.add_child(t_lbl)

	if not flag_code.is_empty():
		var flag := FlagIcon.new()
		flag.country_code = flag_code
		flag.custom_minimum_size = Vector2(62, 40)
		flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		title_row.add_child(flag)

	var s_lbl := Label.new()
	s_lbl.text = sub
	s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s_lbl.add_theme_font_size_override("font_size", 25)
	s_lbl.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	text_col.add_child(s_lbl)


# =============================================================================
# 3. USTAWIENIA: GRACZE I PULA ŚWINEK
# =============================================================================

func _build_players_settings_view() -> void:
	_add_subpage_header(I18n.t("tile_players_title"), MenuView.SETTINGS)

	var scroll := _make_touch_scroll()
	_content_host.add_child(scroll)

	var scroll_vbox := VBoxContainer.new()
	scroll_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_vbox.add_theme_constant_override("separation", 22)
	scroll.add_child(scroll_vbox)

	var card1 := _make_card()
	scroll_vbox.add_child(card1)
	var v1 := _make_card_vbox(card1, 26, 20)

	v1.add_child(_make_section_label(I18n.t("sec_players_count")))
	var pcount_row := HBoxContainer.new()
	pcount_row.add_theme_constant_override("separation", 16)
	v1.add_child(pcount_row)

	for count in [2, 3, 4]:
		var btn := Button.new()
		btn.text = str(count)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 80)
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(_on_total_players_selected.bind(count))
		pcount_row.add_child(btn)
		_player_count_buttons.append(btn)

	v1.add_child(_make_section_label(I18n.t("sec_humans_count")))
	var hcount_row := HBoxContainer.new()
	hcount_row.add_theme_constant_override("separation", 16)
	v1.add_child(hcount_row)

	for count in [1, 2, 3, 4]:
		var btn := Button.new()
		btn.text = str(count)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 80)
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(_on_human_players_selected.bind(count))
		hcount_row.add_child(btn)
		_human_count_buttons.append(btn)

	_bot_section_label = _make_section_label(I18n.t("sec_bot_style"))
	v1.add_child(_bot_section_label)
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 16)
	v1.add_child(diff_row)

	var difficulties := [
		{ "enum": GameState.BotDifficulty.EASY, "label": I18n.t("bot_cautious") },
		{ "enum": GameState.BotDifficulty.MEDIUM, "label": I18n.t("bot_balanced") },
		{ "enum": GameState.BotDifficulty.HARD, "label": I18n.t("bot_risky") },
	]
	for item in difficulties:
		var btn := Button.new()
		btn.text = item["label"]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 80)
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(_on_difficulty_selected.bind(item["enum"]))
		diff_row.add_child(btn)
		_difficulty_buttons.append(btn)

	var card2 := _make_card()
	scroll_vbox.add_child(card2)
	var v2 := _make_card_vbox(card2, 26, 16)
	v2.add_child(_make_section_label(I18n.t("sec_players_list")))

	_players_list_box = VBoxContainer.new()
	_players_list_box.add_theme_constant_override("separation", 12)
	v2.add_child(_players_list_box)

	var card3 := _make_card()
	scroll_vbox.add_child(card3)
	var v3 := _make_card_vbox(card3, 26, 18)
	v3.add_child(_make_section_label(I18n.t("sec_pig_pool")))

	var level_row := HBoxContainer.new()
	level_row.add_theme_constant_override("separation", 14)
	v3.add_child(level_row)

	var lengths := [
		{ "enum": GameState.GameLength.QUICK, "label": I18n.t("pool_36") },
		{ "enum": GameState.GameLength.MEDIUM, "label": I18n.t("pool_48") },
		{ "enum": GameState.GameLength.CLASSIC, "label": I18n.t("pool_60") },
	]
	for item in lengths:
		var btn := Button.new()
		btn.text = item["label"]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0, 96)
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(_on_game_length_selected.bind(item["enum"]))
		level_row.add_child(btn)
		_game_level_buttons.append(btn)

	_level_hint_label = Label.new()
	_level_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_level_hint_label.add_theme_font_size_override("font_size", 25)
	_level_hint_label.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	v3.add_child(_level_hint_label)

	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 14)
	_content_host.add_child(bottom_row)

	var reset_btn := Button.new()
	reset_btn.text = I18n.t("btn_default")
	reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_btn.size_flags_stretch_ratio = 0.72
	reset_btn.custom_minimum_size = Vector2(0, 100)
	reset_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_button(
		reset_btn,
		Color("#F3DFDC"),
		Color("#ECD0CC"),
		Color("#DFB8B2"),
		Color("#8E2C2F"),
		22,
		Color("#D9ACA6"),
		2,
		32
	)
	reset_btn.pressed.connect(_on_reset_players_pressed)
	bottom_row.add_child(reset_btn)

	var save_btn := Button.new()
	save_btn.text = I18n.t("btn_done")
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.size_flags_stretch_ratio = 0.85
	save_btn.custom_minimum_size = Vector2(0, 100)
	save_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_button(
		save_btn,
		UIStyle.BTN_NEUTRAL,
		UIStyle.BTN_NEUTRAL_HOVER,
		Color("#DAC3A6"),
		UIStyle.WOOD_DARK,
		22,
		UIStyle.BTN_NEUTRAL_BORDER,
		2,
		32
	)
	save_btn.pressed.connect(_show_view.bind(MenuView.SETTINGS))
	bottom_row.add_child(save_btn)

	var play_btn := Button.new()
	play_btn.text = I18n.t("btn_play_now")
	play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play_btn.size_flags_stretch_ratio = 1.15
	play_btn.custom_minimum_size = Vector2(0, 104)
	play_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_tactile_button(
		play_btn,
		UIStyle.PIG_PINK,
		UIStyle.PIG_PINK_HOVER,
		UIStyle.PIG_PINK_PRESSED,
		Color.WHITE,
		22,
		34
	)
	play_btn.pressed.connect(_on_start_game_pressed)
	bottom_row.add_child(play_btn)

	_refresh_players_settings_ui()


func _refresh_players_settings_ui() -> void:
	var counts := [2, 3, 4]
	for i in range(counts.size()):
		_apply_choice_style(_player_count_buttons[i], GameState.total_players == counts[i])

	for i in range(4):
		var count := i + 1
		var btn := _human_count_buttons[i]
		btn.disabled = count > GameState.total_players
		_apply_choice_style(btn, GameState.human_players == count)

	var has_bots: bool = GameState.human_players < GameState.total_players
	_bot_section_label.modulate.a = 1.0 if has_bots else 0.50
	var diff_enums: Array[GameState.BotDifficulty] = [
		GameState.BotDifficulty.EASY,
		GameState.BotDifficulty.MEDIUM,
		GameState.BotDifficulty.HARD,
	]
	for i in range(3):
		var btn := _difficulty_buttons[i]
		btn.disabled = not has_bots
		var selected: bool = (GameState.bot_difficulty == diff_enums[i]) and has_bots
		_apply_choice_style(btn, selected)

	var len_enums: Array[GameState.GameLength] = [
		GameState.GameLength.QUICK,
		GameState.GameLength.MEDIUM,
		GameState.GameLength.CLASSIC,
	]
	for i in range(len_enums.size()):
		_apply_choice_style(_game_level_buttons[i], GameState.game_length == len_enums[i])

	_level_hint_label.text = I18n.t("pool_hint", [GameState.total_players, GameState.get_pigs_per_player()])
	_rebuild_player_rows()


func _rebuild_player_rows() -> void:
	if _players_list_box == null:
		return
	for child in _players_list_box.get_children():
		child.queue_free()

	for i in range(GameState.total_players):
		var is_human: bool = i < GameState.human_players
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		_players_list_box.add_child(row)

		var badge_panel := PanelContainer.new()
		badge_panel.custom_minimum_size = Vector2(150, 70)
		var badge_bg: Color = GameState.PLAYER_ACCENT_COLORS[i % GameState.PLAYER_ACCENT_COLORS.size()] if is_human else Color("#8E7A69")
		badge_panel.add_theme_stylebox_override("panel", UIStyle.make_panel(badge_bg, Color.TRANSPARENT, 16, 0, 0))
		row.add_child(badge_panel)

		var badge_lbl := Label.new()
		badge_lbl.text = I18n.t("badge_human") if is_human else I18n.t("badge_bot")
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge_lbl.add_theme_font_size_override("font_size", 26)
		badge_lbl.add_theme_color_override("font_color", Color.WHITE)
		badge_panel.add_child(badge_lbl)

		if is_human:
			var edit := LineEdit.new()
			edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			edit.custom_minimum_size = Vector2(0, 70)
			edit.max_length = 16
			edit.placeholder_text = GameState.get_default_player_name(i)
			edit.text = GameState.get_effective_player_name(i)
			edit.add_theme_font_size_override("font_size", 30)
			edit.add_theme_color_override("font_color", UIStyle.TEXT_MAIN)
			edit.add_theme_color_override("font_placeholder_color", UIStyle.TEXT_MUTED)

			var normal_edit := UIStyle.make_panel(Color("#FFFFFF"), UIStyle.BTN_NEUTRAL_BORDER, 16, 2, 0)
			normal_edit.content_margin_left = 18
			normal_edit.content_margin_right = 18
			var focus_edit := UIStyle.make_panel(Color("#FFFFFF"), UIStyle.PIG_PINK, 16, 3, 0)
			focus_edit.content_margin_left = 18
			focus_edit.content_margin_right = 18
			edit.add_theme_stylebox_override("normal", normal_edit)
			edit.add_theme_stylebox_override("focus", focus_edit)

			edit.text_changed.connect(_on_player_name_changed.bind(i))
			row.add_child(edit)
		else:
			var bot_panel := PanelContainer.new()
			bot_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bot_panel.custom_minimum_size = Vector2(0, 70)
			var bot_sb := UIStyle.make_panel(Color("#F0E5D7"), Color("#DAC9B4"), 16, 2, 0)
			bot_sb.content_margin_left = 18
			bot_sb.content_margin_right = 18
			bot_panel.add_theme_stylebox_override("panel", bot_sb)
			row.add_child(bot_panel)

			var bot_lbl := Label.new()
			bot_lbl.text = GameState.get_default_player_name(i)
			bot_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			bot_lbl.add_theme_font_size_override("font_size", 30)
			bot_lbl.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
			bot_panel.add_child(bot_lbl)


# =============================================================================
# 4. USTAWIENIA: EKRAN, DŹWIĘK I WIBRACJE
# =============================================================================

func _build_haptics_settings_view() -> void:
	_add_subpage_header(I18n.t("display_header"), MenuView.SETTINGS)

	var card := _make_card()
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_content_host.add_child(card)
	var vbox := _make_card_vbox(card, 28, 22)

	vbox.add_child(_make_section_label(I18n.t("sec_orientation")))
	var orient_row := HBoxContainer.new()
	orient_row.add_theme_constant_override("separation", 18)
	vbox.add_child(orient_row)

	var port_btn := Button.new()
	port_btn.text = I18n.t("orient_portrait")
	port_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	port_btn.custom_minimum_size = Vector2(0, 88)
	port_btn.focus_mode = Control.FOCUS_NONE
	_apply_choice_style(port_btn, not GameState.landscape_mode)
	port_btn.pressed.connect(func():
		GameState.set_landscape_mode(false)
		_apply_menu_margins()
		_show_view(MenuView.SETTINGS_HAPTICS)
	)
	orient_row.add_child(port_btn)

	var land_btn := Button.new()
	land_btn.text = I18n.t("orient_landscape")
	land_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	land_btn.custom_minimum_size = Vector2(0, 88)
	land_btn.focus_mode = Control.FOCUS_NONE
	_apply_choice_style(land_btn, GameState.landscape_mode)
	land_btn.pressed.connect(func():
		GameState.set_landscape_mode(true)
		_apply_menu_margins()
		_show_view(MenuView.SETTINGS_HAPTICS)
	)
	orient_row.add_child(land_btn)

	vbox.add_child(HSeparator.new())

	# Dźwięk: ON / OFF + głośnik
	var snd_btn := Button.new()
	snd_btn.custom_minimum_size = Vector2(0, 112)
	snd_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	snd_btn.focus_mode = Control.FOCUS_NONE
	_apply_choice_style(snd_btn, GameState.sound_enabled)
	snd_btn.pressed.connect(func():
		GameState.set_sound_enabled(not GameState.sound_enabled)
		if GameState.sound_enabled:
			GameState.sfx.play_place()
		_show_view(MenuView.SETTINGS_HAPTICS)
	)
	vbox.add_child(snd_btn)

	var snd_row := HBoxContainer.new()
	snd_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	snd_row.alignment = BoxContainer.ALIGNMENT_CENTER
	snd_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	snd_row.add_theme_constant_override("separation", 22)
	snd_btn.add_child(snd_row)

	var snd_lbl := Label.new()
	snd_lbl.text = I18n.t("label_sound", ["ON" if GameState.sound_enabled else "OFF"])
	snd_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	snd_lbl.add_theme_font_size_override("font_size", 34)
	snd_lbl.add_theme_color_override("font_color", Color.WHITE if GameState.sound_enabled else UIStyle.TEXT_MAIN)
	snd_row.add_child(snd_lbl)

	var speaker := SpeakerIcon.new()
	speaker.is_on = GameState.sound_enabled
	speaker.icon_color = Color.WHITE if GameState.sound_enabled else UIStyle.WOOD_DARK
	speaker.custom_minimum_size = Vector2(56, 56)
	snd_row.add_child(speaker)

	# Wibracje: ON / OFF + telefon
	var vib_btn := Button.new()
	vib_btn.custom_minimum_size = Vector2(0, 112)
	vib_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vib_btn.focus_mode = Control.FOCUS_NONE
	_apply_choice_style(vib_btn, GameState.vibration_enabled)
	vib_btn.pressed.connect(func():
		GameState.set_vibration_enabled(not GameState.vibration_enabled)
		if GameState.vibration_enabled:
			GameState.vibrate_roll()
		_show_view(MenuView.SETTINGS_HAPTICS)
	)
	vbox.add_child(vib_btn)

	var vib_row := HBoxContainer.new()
	vib_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vib_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vib_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vib_row.add_theme_constant_override("separation", 22)
	vib_btn.add_child(vib_row)

	var vib_lbl := Label.new()
	vib_lbl.text = I18n.t("label_vibrate", ["ON" if GameState.vibration_enabled else "OFF"])
	vib_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vib_lbl.add_theme_font_size_override("font_size", 34)
	vib_lbl.add_theme_color_override("font_color", Color.WHITE if GameState.vibration_enabled else UIStyle.TEXT_MAIN)
	vib_row.add_child(vib_lbl)

	var vib_icon := VibrateIcon.new()
	vib_icon.is_on = GameState.vibration_enabled
	vib_icon.icon_color = Color.WHITE if GameState.vibration_enabled else UIStyle.WOOD_DARK
	vib_icon.custom_minimum_size = Vector2(60, 56)
	vib_row.add_child(vib_icon)


# =============================================================================
# 5. USTAWIENIA: JĘZYK (PL / EN / DE — WSZYSTKIE AKTYWNE!)
# =============================================================================

func _build_language_settings_view() -> void:
	_add_subpage_header(I18n.t("tile_lang_title"), MenuView.SETTINGS)

	var card := _make_card()
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_content_host.add_child(card)
	var vbox := _make_card_vbox(card, 28, 18)

	var langs := [
		{ "code": "de", "label": "Deutsch" },
		{ "code": "en", "label": "English" },
		{ "code": "pl", "label": "Polski" },
	]
	for item in langs:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 102)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_NONE
		var is_selected: bool = (GameState.language == item["code"])
		_apply_choice_style(btn, is_selected)
		btn.pressed.connect(func():
			GameState.set_language(item["code"])
			_show_view(MenuView.SETTINGS_LANGUAGE)
		)
		vbox.add_child(btn)

		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 20)
		btn.add_child(row)

		var flag := FlagIcon.new()
		flag.country_code = item["code"]
		flag.custom_minimum_size = Vector2(74, 48)
		flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(flag)

		var lbl := Label.new()
		lbl.text = item["label"]
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 34)
		lbl.add_theme_color_override("font_color", Color.WHITE if is_selected else UIStyle.TEXT_MAIN)
		row.add_child(lbl)


# =============================================================================
# 6. JAK GRAĆ / ANLEITUNG / HOW TO PLAY (2 zakładki: Ilustrowane karty + Pokaz na żywo!)
# =============================================================================

func _build_rules_view() -> void:
	_add_subpage_header(I18n.t("btn_how_to_play"), MenuView.HOME)

	# Pasek 2 zakładek (jak w przewodniku: [ Zasady | Pokaz na żywo ])
	var tabs_row := HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 12)
	_content_host.add_child(tabs_row)

	var tab_defs := [
		{ "idx": 0, "key": "rules_tab_cards" },
		{ "idx": 1, "key": "rules_tab_demo" },
	]
	for td in tab_defs:
		var t_idx: int = int(td["idx"])
		var is_sel := (_rules_tab == t_idx)
		var tbtn := Button.new()
		tbtn.text = I18n.t(td["key"])
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tbtn.custom_minimum_size = Vector2(0, 74)
		tbtn.focus_mode = Control.FOCUS_NONE
		if is_sel:
			UIStyle.style_tactile_button(
				tbtn,
				UIStyle.PIG_PINK,
				UIStyle.PIG_PINK_HOVER,
				UIStyle.PIG_PINK_PRESSED,
				Color.WHITE,
				20,
				28
			)
		else:
			UIStyle.style_button(
				tbtn,
				Color("#FFF8EE", 0.94),
				Color("#FFFDF9"),
				Color("#E9D8C0"),
				UIStyle.WOOD_DARK,
				20,
				UIStyle.CARD_BORDER,
				2,
				28
			)
		tbtn.pressed.connect(func():
			if _rules_tab != t_idx:
				_rules_tab = t_idx
				_show_view(MenuView.SETTINGS_RULES)
		)
		tabs_row.add_child(tbtn)

	if _rules_tab == 1:
		var demo := TutorialDemoView.new()
		demo.play_now_requested.connect(_on_start_game_pressed)
		_content_host.add_child(demo)
		return

	# Zakładka 0: Ilustrowane karty zasad (ikona po lewej + krótki, czytelny opis po prawej)
	var scroll := _make_touch_scroll()
	_content_host.add_child(scroll)

	var cards_list := VBoxContainer.new()
	cards_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_list.mouse_filter = Control.MOUSE_FILTER_PASS
	cards_list.add_theme_constant_override("separation", 16)
	scroll.add_child(cards_list)

	var items := [
		{ "mode": "rounds", "t": "rcard_1_title", "b": "rcard_1_body" },
		{ "mode": "zones",  "t": "rcard_2_title", "b": "rcard_2_body" },
		{ "mode": "six",    "t": "rcard_3_title", "b": "rcard_3_body" },
		{ "mode": "bust",   "t": "rcard_4_title", "b": "rcard_4_body" },
		{ "mode": "pigs",   "t": "rcard_5_title", "b": "rcard_5_body" },
	]
	var icon_px: int = 122 if GameState.landscape_mode else 136
	for it in items:
		var rcard := _make_card()
		rcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cards_list.add_child(rcard)

		var pad := MarginContainer.new()
		pad.mouse_filter = Control.MOUSE_FILTER_PASS
		pad.add_theme_constant_override("margin_top", 18)
		pad.add_theme_constant_override("margin_bottom", 18)
		pad.add_theme_constant_override("margin_left", 20)
		pad.add_theme_constant_override("margin_right", 22)
		rcard.add_child(pad)

		var card_col := VBoxContainer.new()
		card_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_col.mouse_filter = Control.MOUSE_FILTER_PASS
		card_col.add_theme_constant_override("separation", 14)
		pad.add_child(card_col)

		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 22)
		card_col.add_child(row)

		var icon := RuleIconView.new()
		icon.icon_mode = it["mode"]
		icon.custom_minimum_size = Vector2(icon_px, icon_px)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)

		var text_col := VBoxContainer.new()
		text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_col.mouse_filter = Control.MOUSE_FILTER_PASS
		text_col.add_theme_constant_override("separation", 6)
		row.add_child(text_col)

		var tl := Label.new()
		tl.text = I18n.t(it["t"])
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.add_theme_font_size_override("font_size", 30)
		tl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
		text_col.add_child(tl)

		var bl := Label.new()
		bl.text = I18n.t(it["b"])
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bl.add_theme_font_size_override("font_size", 24)
		bl.add_theme_color_override("font_color", UIStyle.TEXT_MAIN)
		text_col.add_child(bl)

		if it["mode"] == "zones":
			var strip := RuleIconView.new()
			strip.icon_mode = "zones_strip"
			strip.custom_minimum_size = Vector2(0, 82)
			strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card_col.add_child(strip)


# =============================================================================
# 7. O GRZE (ABOUT — ujednolicony układ studia HogWorks)
# =============================================================================

func _build_about_view() -> void:
	_add_subpage_header(I18n.t("about_title"), MenuView.HOME)

	var scroll := _make_touch_scroll()
	_content_host.add_child(scroll)

	var card := _make_card()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	scroll.add_child(card)

	var vbox := _make_card_vbox(card, 30, 22)

	# 1. Góra karty: po lewej duży stempel HogWorks (248×248), po prawej metadane (28 px)
	var top_hbox := HBoxContainer.new()
	top_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top_hbox.mouse_filter = Control.MOUSE_FILTER_PASS
	top_hbox.add_theme_constant_override("separation", 26)
	vbox.add_child(top_hbox)

	var logo_rect := TextureRect.new()
	if _hogworks_logo_tex != null:
		logo_rect.texture = _hogworks_logo_tex
	logo_rect.custom_minimum_size = Vector2(248, 248)
	logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	logo_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	logo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_child(logo_rect)

	var meta_lbl := Label.new()
	meta_lbl.text = I18n.t("about_meta")
	meta_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	meta_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meta_lbl.add_theme_font_size_override("font_size", 28)
	meta_lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	top_hbox.add_child(meta_lbl)

	# 2. Krótki, 1–2 zdaniowy opis gry
	var desc_lbl := Label.new()
	desc_lbl.text = I18n.t("about_desc")
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.add_theme_font_size_override("font_size", 25)
	desc_lbl.add_theme_color_override("font_color", UIStyle.TEXT_MAIN)
	vbox.add_child(desc_lbl)

	# 3. Wiersz z 2 przyciskami obok siebie (wysokość 70 px, czcionka 25 px, odstęp 14 px)
	var links_row := HBoxContainer.new()
	links_row.mouse_filter = Control.MOUSE_FILTER_PASS
	links_row.add_theme_constant_override("separation", 14)
	vbox.add_child(links_row)

	var web_btn := Button.new()
	web_btn.text = I18n.t("about_website_btn")
	web_btn.custom_minimum_size = Vector2(0, 70)
	web_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	web_btn.focus_mode = Control.FOCUS_NONE
	web_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	UIStyle.style_tactile_button(
		web_btn,
		Color("#C28E36"),
		Color("#D19D44"),
		Color("#A37426"),
		Color.WHITE,
		18,
		25
	)
	web_btn.pressed.connect(func():
		OS.shell_open("https://hogworks.de")
	)
	links_row.add_child(web_btn)

	var source_btn := Button.new()
	source_btn.text = I18n.t("source_code_link")
	source_btn.custom_minimum_size = Vector2(0, 70)
	source_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	source_btn.focus_mode = Control.FOCUS_NONE
	source_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	UIStyle.style_button(
		source_btn,
		UIStyle.BTN_NEUTRAL,
		UIStyle.BTN_NEUTRAL_HOVER,
		Color("#DAC3A6"),
		UIStyle.WOOD_DARK,
		18,
		UIStyle.BTN_NEUTRAL_BORDER,
		2,
		25
	)
	source_btn.pressed.connect(func():
		OS.shell_open("https://github.com/jarekporombka/HogDrop")
	)
	links_row.add_child(source_btn)

	# 4. Ramka wsparcia na dole: podpis + dwa średnie przyciski (220×64 px) PayPal i Ko-fi
	var about_support_frame := PanelContainer.new()
	about_support_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	about_support_frame.mouse_filter = Control.MOUSE_FILTER_PASS
	about_support_frame.add_theme_stylebox_override("panel", UIStyle.make_panel(Color("#FAF1E4"), UIStyle.CARD_BORDER, 22, 2, 0))
	vbox.add_child(about_support_frame)

	var about_support_pad := MarginContainer.new()
	about_support_pad.mouse_filter = Control.MOUSE_FILTER_PASS
	about_support_pad.add_theme_constant_override("margin_top", 14)
	about_support_pad.add_theme_constant_override("margin_bottom", 16)
	about_support_pad.add_theme_constant_override("margin_left", 18)
	about_support_pad.add_theme_constant_override("margin_right", 18)
	about_support_frame.add_child(about_support_pad)

	var about_support_vbox := VBoxContainer.new()
	about_support_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	about_support_vbox.add_theme_constant_override("separation", 12)
	about_support_pad.add_child(about_support_vbox)

	var about_coffee_caption := Label.new()
	about_coffee_caption.text = I18n.t("buy_me_coffee")
	about_coffee_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	about_coffee_caption.add_theme_font_size_override("font_size", 24)
	about_coffee_caption.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	about_support_vbox.add_child(about_coffee_caption)

	var support_row := HBoxContainer.new()
	support_row.alignment = BoxContainer.ALIGNMENT_CENTER
	support_row.mouse_filter = Control.MOUSE_FILTER_PASS
	support_row.add_theme_constant_override("separation", 18)
	about_support_vbox.add_child(support_row)

	var donate_btn := Button.new()
	donate_btn.text = "PayPal"
	donate_btn.custom_minimum_size = Vector2(220, 64)
	donate_btn.focus_mode = Control.FOCUS_NONE
	donate_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	UIStyle.style_tactile_button(
		donate_btn,
		Color("#2B6CB0"),
		Color("#357CC8"),
		Color("#22568E"),
		Color.WHITE,
		18,
		26
	)
	donate_btn.pressed.connect(func():
		OS.shell_open("https://paypal.me/jarekporombka")
	)
	support_row.add_child(donate_btn)

	var kofi_about_btn := Button.new()
	kofi_about_btn.custom_minimum_size = Vector2(220, 64)
	kofi_about_btn.focus_mode = Control.FOCUS_NONE
	kofi_about_btn.mouse_filter = Control.MOUSE_FILTER_PASS
	UIStyle.style_tactile_button(
		kofi_about_btn,
		Color("#FF5E5B"),
		Color("#FF7370"),
		Color("#E04845"),
		Color.WHITE,
		18,
		26
	)
	kofi_about_btn.pressed.connect(func():
		OS.shell_open("https://ko-fi.com/jarekporombka")
	)
	support_row.add_child(kofi_about_btn)

	var kofi_about_inner := HBoxContainer.new()
	kofi_about_inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	kofi_about_inner.alignment = BoxContainer.ALIGNMENT_CENTER
	kofi_about_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kofi_about_inner.add_theme_constant_override("separation", 8)
	kofi_about_btn.add_child(kofi_about_inner)

	var kofi_about_icon := CoffeeIcon.new()
	kofi_about_icon.custom_minimum_size = Vector2(34, 34)
	kofi_about_inner.add_child(kofi_about_icon)

	var kofi_about_lbl := Label.new()
	kofi_about_lbl.text = "Ko-fi"
	kofi_about_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kofi_about_lbl.add_theme_font_size_override("font_size", 26)
	kofi_about_lbl.add_theme_color_override("font_color", Color.WHITE)
	kofi_about_inner.add_child(kofi_about_lbl)


# =============================================================================
# POMOCNIKI UI I HANDLERY
# =============================================================================

func _add_subpage_header(title_text: String, back_target: MenuView) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	_content_host.add_child(row)

	var back_btn := Button.new()
	back_btn.text = I18n.t("btn_back")
	back_btn.custom_minimum_size = Vector2(180, 78)
	back_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_button(
		back_btn,
		UIStyle.BTN_NEUTRAL,
		UIStyle.BTN_NEUTRAL_HOVER,
		Color("#DAC3A6"),
		UIStyle.WOOD_DARK,
		20,
		UIStyle.BTN_NEUTRAL_BORDER,
		2,
		28
	)
	back_btn.pressed.connect(_show_view.bind(back_target))
	row.add_child(back_btn)

	var lbl := Label.new()
	lbl.text = title_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 42)
	lbl.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	row.add_child(lbl)


func _make_touch_scroll() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.follow_focus = false
	scroll.scroll_deadzone = 12

	# Wyraźny, czytelny pasek przewijania po prawej (oprócz płynnego przewijania palcem po całym ekranie)
	var vbar := scroll.get_v_scroll_bar()
	if vbar != null:
		vbar.custom_minimum_size = Vector2(16, 0)
		var track := StyleBoxFlat.new()
		track.bg_color = Color("#EADBC4", 0.55)
		track.set_corner_radius_all(8)
		var grabber := StyleBoxFlat.new()
		grabber.bg_color = Color("#A6754B", 0.85)
		grabber.set_corner_radius_all(8)
		var grabber_hl := StyleBoxFlat.new()
		grabber_hl.bg_color = Color("#7D4D26", 0.95)
		grabber_hl.set_corner_radius_all(8)
		vbar.add_theme_stylebox_override("scroll", track)
		vbar.add_theme_stylebox_override("grabber", grabber)
		vbar.add_theme_stylebox_override("grabber_highlight", grabber_hl)
		vbar.add_theme_stylebox_override("grabber_pressed", grabber_hl)

	return scroll


func _make_card() -> PanelContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.add_theme_stylebox_override("panel", UIStyle.make_panel(UIStyle.CARD_BG, UIStyle.CARD_BORDER, 28, 3, 8))
	return card


func _make_card_vbox(card: PanelContainer, pad: int, sep: int) -> VBoxContainer:
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_PASS
	m.add_theme_constant_override("margin_top", pad)
	m.add_theme_constant_override("margin_bottom", pad)
	m.add_theme_constant_override("margin_left", pad)
	m.add_theme_constant_override("margin_right", pad)
	card.add_child(m)

	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_theme_constant_override("separation", sep)
	m.add_child(v)
	return v


func _make_section_label(text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 29)
	lbl.add_theme_color_override("font_color", UIStyle.TEXT_MAIN)
	return lbl


func _apply_choice_style(btn: Button, selected: bool) -> void:
	btn.mouse_filter = Control.MOUSE_FILTER_PASS
	if selected:
		UIStyle.style_button(
			btn,
			UIStyle.WOOD_MED,
			Color("#8C5734"),
			UIStyle.WOOD_DARK,
			Color.WHITE,
			18,
			UIStyle.WOOD_DARK,
			3,
			29
		)
	else:
		UIStyle.style_button(
			btn,
			UIStyle.BTN_NEUTRAL,
			UIStyle.BTN_NEUTRAL_HOVER,
			Color("#DAC3A6"),
			UIStyle.TEXT_MAIN,
			18,
			UIStyle.BTN_NEUTRAL_BORDER,
			2,
			29
		)


func _on_total_players_selected(count: int) -> void:
	GameState.set_total_players(count)
	_refresh_players_settings_ui()


func _on_human_players_selected(count: int) -> void:
	GameState.set_human_players(count)
	_refresh_players_settings_ui()


func _on_difficulty_selected(diff: GameState.BotDifficulty) -> void:
	GameState.set_bot_difficulty(diff)
	_refresh_players_settings_ui()


func _on_game_length_selected(length: GameState.GameLength) -> void:
	GameState.set_game_length(length)
	_refresh_players_settings_ui()


func _on_reset_players_pressed() -> void:
	GameState.reset_players_and_pool()
	_refresh_players_settings_ui()


func _on_player_name_changed(new_text: String, index: int) -> void:
	GameState.set_player_name(index, new_text)


func _on_start_game_pressed() -> void:
	GameState.start_new_game()
	get_tree().change_scene_to_file("res://scenes/Game.tscn")


func _on_resume_game_pressed() -> void:
	if GameState.load_saved_match():
		get_tree().change_scene_to_file("res://scenes/Game.tscn")
	else:
		_on_start_game_pressed()


# =============================================================================
# 8. MULTIPLAYER (WLAN + BLUETOOTH + ZAGRODA-RADAR)
# =============================================================================

func _build_mp_mode_view() -> void:
	_add_subpage_header(I18n.t("mp_title"), MenuView.HOME)

	var card := _make_card()
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_content_host.add_child(card)
	var vbox := _make_card_vbox(card, 28, 20)

	var hint := Label.new()
	hint.text = I18n.t("mp_mode_hint")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 25)
	hint.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	vbox.add_child(hint)

	# 1) WLAN (Wi-Fi)
	var wlan_btn := Button.new()
	wlan_btn.text = I18n.t("mp_wlan_btn")
	wlan_btn.custom_minimum_size = Vector2(0, 114)
	wlan_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wlan_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_tactile_button(
		wlan_btn,
		Color("#2F6BB2"),
		Color("#3A7BC6"),
		Color("#22528C"),
		Color.WHITE,
		22,
		34
	)
	wlan_btn.pressed.connect(func():
		_mp_use_bluetooth = false
		_show_view(MenuView.MP_WLAN_ROLE)
	)
	vbox.add_child(wlan_btn)

	# 2) Bluetooth (Android RFCOMM — bez Wi-Fi!)
	var bt_btn := Button.new()
	bt_btn.text = I18n.t("mp_bt_btn")
	bt_btn.custom_minimum_size = Vector2(0, 114)
	bt_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bt_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_tactile_button(
		bt_btn,
		Color("#3B5998"),
		Color("#4A6BB0"),
		Color("#2B4275"),
		Color.WHITE,
		22,
		34
	)
	bt_btn.pressed.connect(_on_mp_bt_button_pressed)
	vbox.add_child(bt_btn)

	_mp_mode_status_lbl = Label.new()
	_mp_mode_status_lbl.text = ""
	_mp_mode_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mp_mode_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mp_mode_status_lbl.add_theme_font_size_override("font_size", 22)
	_mp_mode_status_lbl.add_theme_color_override("font_color", Color("#A6334B"))
	vbox.add_child(_mp_mode_status_lbl)


func _on_mp_bt_button_pressed() -> void:
	if not GameState.net.is_bluetooth_supported():
		if _mp_mode_status_lbl != null:
			_mp_mode_status_lbl.text = I18n.t("mp_bt_android_only")
		return
	if GameState.net.has_bluetooth_permissions():
		_mp_use_bluetooth = true
		_show_view(MenuView.MP_WLAN_ROLE)
	else:
		if _mp_mode_status_lbl != null:
			_mp_mode_status_lbl.text = I18n.t("mp_bt_requesting_perm")
		GameState.net.request_bluetooth_permissions()


func _on_net_bt_permissions_ready(granted: bool) -> void:
	if _current_view != MenuView.MP_MODE:
		return
	if granted:
		_mp_use_bluetooth = true
		_show_view(MenuView.MP_WLAN_ROLE)
	elif _mp_mode_status_lbl != null:
		_mp_mode_status_lbl.text = I18n.t("mp_bt_perm_denied")


func _build_mp_wlan_role_view() -> void:
	_add_subpage_header(I18n.t("mp_bt_title" if _mp_use_bluetooth else "mp_wlan_title"), MenuView.MP_MODE)

	var scroll := _make_touch_scroll()
	_content_host.add_child(scroll)

	var card := _make_card()
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	scroll.add_child(card)
	var vbox := _make_card_vbox(card, 28, 20)

	vbox.add_child(_make_section_label(I18n.t("mp_your_name")))

	var name_input := LineEdit.new()
	name_input.text = _mp_device_name
	name_input.placeholder_text = GameState.get_local_device_name()
	name_input.max_length = 18
	name_input.custom_minimum_size = Vector2(0, 76)
	name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_input.add_theme_font_size_override("font_size", 30)
	name_input.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	var le_sb := UIStyle.make_panel(Color.WHITE, UIStyle.CARD_BORDER, 16, 2, 0)
	le_sb.content_margin_left = 18
	le_sb.content_margin_right = 18
	name_input.add_theme_stylebox_override("normal", le_sb)
	var le_focus := UIStyle.make_panel(Color.WHITE, UIStyle.PIG_PINK, 16, 3, 0)
	le_focus.content_margin_left = 18
	le_focus.content_margin_right = 18
	name_input.add_theme_stylebox_override("focus", le_focus)
	name_input.text_changed.connect(func(txt: String):
		var cleaned := txt.strip_edges()
		GameState.set_mp_player_name(cleaned)
		_mp_device_name = cleaned if not cleaned.is_empty() else GameState.get_local_device_name()
	)
	vbox.add_child(name_input)

	var role_row := HBoxContainer.new()
	role_row.add_theme_constant_override("separation", 18)
	vbox.add_child(role_row)

	var host_btn := Button.new()
	host_btn.text = I18n.t("mp_role_host")
	host_btn.custom_minimum_size = Vector2(0, 124)
	host_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_tactile_button(
		host_btn,
		UIStyle.PIG_PINK,
		UIStyle.PIG_PINK_HOVER,
		UIStyle.PIG_PINK_PRESSED,
		Color.WHITE,
		22,
		36
	)
	host_btn.pressed.connect(_show_view.bind(MenuView.MP_HOST_LOBBY))
	role_row.add_child(host_btn)

	var guest_btn := Button.new()
	guest_btn.text = I18n.t("mp_role_guest")
	guest_btn.custom_minimum_size = Vector2(0, 124)
	guest_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guest_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_tactile_button(
		guest_btn,
		UIStyle.ACCENT_GREEN,
		UIStyle.ACCENT_GREEN_HOVER,
		Color("#236E44"),
		Color.WHITE,
		22,
		36
	)
	guest_btn.pressed.connect(_show_view.bind(MenuView.MP_GUEST_LOBBY))
	role_row.add_child(guest_btn)

	var tip := Label.new()
	tip.text = I18n.t("mp_bt_hint" if _mp_use_bluetooth else "mp_wlan_hint")
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_font_size_override("font_size", 23)
	tip.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	vbox.add_child(tip)


func _build_mp_host_lobby_view() -> void:
	_add_subpage_header(I18n.t("mp_host_bt_title" if _mp_use_bluetooth else "mp_host_title"), MenuView.MP_WLAN_ROLE)

	var is_land := GameState.landscape_mode
	var scroll := _make_touch_scroll()
	_content_host.add_child(scroll)

	var card := _make_card()
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	scroll.add_child(card)
	var vbox := _make_card_vbox(card, 22 if is_land else 26, 16)

	# Zagroda-radar pokazująca Hosta i wyskakujące świnki gości
	_mp_pen_radar = PenRadarView.new()
	_mp_pen_radar.custom_minimum_size = Vector2(0, 330 if is_land else 540)
	_mp_pen_radar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mp_pen_radar.set_selectable(false)
	_mp_pen_radar.set_scanning(true)
	vbox.add_child(_mp_pen_radar)

	# Wybór puli świnek (bez botów!)
	vbox.add_child(_make_section_label(I18n.t("sec_pig_pool")))
	var pool_row := HBoxContainer.new()
	pool_row.add_theme_constant_override("separation", 12)
	vbox.add_child(pool_row)

	var pool_defs := [
		{ "pigs": 36, "key": "pool_36" },
		{ "pigs": 48, "key": "pool_48" },
		{ "pigs": 60, "key": "pool_60" },
	]
	_mp_host_pool_buttons.clear()
	for pd in pool_defs:
		var pbtn := Button.new()
		pbtn.text = I18n.t(pd["key"])
		pbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pbtn.custom_minimum_size = Vector2(0, 82)
		pbtn.focus_mode = Control.FOCUS_NONE
		pbtn.pressed.connect(func():
			GameState.net.host_set_pool(int(pd["pigs"]))
			_refresh_mp_host_pool_buttons()
		)
		pool_row.add_child(pbtn)
		_mp_host_pool_buttons.append(pbtn)

	# W trybie Bluetooth: odliczanie 180s widoczności + przycisk ponownego włączenia
	if _mp_use_bluetooth:
		_mp_bt_vis_timer = 180.0
		_mp_host_vis_btn = Button.new()
		_mp_host_vis_btn.text = I18n.t("mp_bt_visible_countdown", [180])
		_mp_host_vis_btn.custom_minimum_size = Vector2(0, 74)
		_mp_host_vis_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_mp_host_vis_btn.focus_mode = Control.FOCUS_NONE
		UIStyle.style_button(
			_mp_host_vis_btn,
			UIStyle.BTN_NEUTRAL,
			UIStyle.BTN_NEUTRAL_HOVER,
			Color("#DAC3A6"),
			UIStyle.WOOD_DARK,
			20,
			UIStyle.BTN_NEUTRAL_BORDER,
			2,
			26
		)
		_mp_host_vis_btn.pressed.connect(func():
			GameState.net.bt_request_discoverable()
			_mp_bt_vis_timer = 180.0
			_mp_host_vis_btn.text = I18n.t("mp_bt_visible_countdown", [180])
		)
		vbox.add_child(_mp_host_vis_btn)

	# Przycisk startu gry: Czekam na graczy... (1/4) -> Gramy! (2/4)
	_mp_host_start_btn = Button.new()
	_mp_host_start_btn.custom_minimum_size = Vector2(0, 98)
	_mp_host_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mp_host_start_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_tactile_button(
		_mp_host_start_btn,
		UIStyle.PIG_PINK,
		UIStyle.PIG_PINK_HOVER,
		UIStyle.PIG_PINK_PRESSED,
		Color.WHITE,
		22,
		34
	)
	_mp_host_start_btn.pressed.connect(func():
		GameState.net.host_start_game()
	)
	vbox.add_child(_mp_host_start_btn)

	var my_name := _mp_device_name if not _mp_device_name.is_empty() else GameState.get_local_device_name()
	GameState.net.start_host(my_name, GameState.total_pigs_in_game, _mp_use_bluetooth)
	_refresh_mp_host_pool_buttons()


func _refresh_mp_host_pool_buttons() -> void:
	var pools := [36, 48, 60]
	for i in range(mini(_mp_host_pool_buttons.size(), pools.size())):
		_apply_choice_style(_mp_host_pool_buttons[i], GameState.net.lobby_pool == pools[i])
		_mp_host_pool_buttons[i].add_theme_font_size_override("font_size", 23)


func _build_mp_guest_lobby_view() -> void:
	_add_subpage_header(I18n.t("mp_guest_bt_title" if _mp_use_bluetooth else "mp_guest_title"), MenuView.MP_WLAN_ROLE)

	var is_land := GameState.landscape_mode
	var scroll := _make_touch_scroll()
	_content_host.add_child(scroll)

	var card := _make_card()
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	scroll.add_child(card)
	var vbox := _make_card_vbox(card, 22 if is_land else 26, 16)

	_mp_guest_joined = false
	_mp_discovered_hosts.clear()

	_mp_pen_radar = PenRadarView.new()
	_mp_pen_radar.custom_minimum_size = Vector2(0, 360 if is_land else 640)
	_mp_pen_radar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mp_pen_radar.set_selectable(true)
	_mp_pen_radar.set_scanning(true)
	_mp_pen_radar.item_selected.connect(func(_idx: int):
		_refresh_mp_guest_buttons()
	)
	vbox.add_child(_mp_pen_radar)

	_mp_guest_status_lbl = Label.new()
	_mp_guest_status_lbl.text = I18n.t("mp_guest_bt_scanning" if _mp_use_bluetooth else "mp_guest_scanning")
	_mp_guest_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mp_guest_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mp_guest_status_lbl.add_theme_font_size_override("font_size", 25)
	_mp_guest_status_lbl.add_theme_color_override("font_color", UIStyle.TEXT_MAIN)
	vbox.add_child(_mp_guest_status_lbl)

	var guest_btn_row := HBoxContainer.new()
	guest_btn_row.add_theme_constant_override("separation", 14)
	vbox.add_child(guest_btn_row)

	var rescan_btn := Button.new()
	rescan_btn.text = I18n.t("mp_btn_rescan")
	rescan_btn.custom_minimum_size = Vector2(0, 92)
	rescan_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rescan_btn.size_flags_stretch_ratio = 0.75
	rescan_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_button(
		rescan_btn,
		UIStyle.BTN_NEUTRAL,
		UIStyle.BTN_NEUTRAL_HOVER,
		Color("#DAC3A6"),
		UIStyle.WOOD_DARK,
		20,
		UIStyle.BTN_NEUTRAL_BORDER,
		2,
		26
	)
	rescan_btn.pressed.connect(func():
		_mp_guest_joined = false
		_mp_discovered_hosts.clear()
		if _mp_pen_radar != null:
			_mp_pen_radar.set_selectable(true)
			_mp_pen_radar.set_items([])
		if _mp_guest_status_lbl != null:
			_mp_guest_status_lbl.text = I18n.t("mp_guest_bt_scanning" if _mp_use_bluetooth else "mp_guest_scanning")
		GameState.net.start_guest_scan(_mp_use_bluetooth)
		_refresh_mp_guest_buttons()
	)
	guest_btn_row.add_child(rescan_btn)

	_mp_guest_connect_btn = Button.new()
	_mp_guest_connect_btn.text = I18n.t("mp_btn_connect")
	_mp_guest_connect_btn.custom_minimum_size = Vector2(0, 92)
	_mp_guest_connect_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mp_guest_connect_btn.size_flags_stretch_ratio = 1.25
	_mp_guest_connect_btn.focus_mode = Control.FOCUS_NONE
	_mp_guest_connect_btn.disabled = true
	UIStyle.style_tactile_button(
		_mp_guest_connect_btn,
		UIStyle.ACCENT_GREEN,
		UIStyle.ACCENT_GREEN_HOVER,
		Color("#236E44"),
		Color.WHITE,
		22,
		32
	)
	_mp_guest_connect_btn.pressed.connect(_on_mp_guest_connect_pressed)
	guest_btn_row.add_child(_mp_guest_connect_btn)

	GameState.net.start_guest_scan(_mp_use_bluetooth)


func _refresh_mp_guest_buttons() -> void:
	if _mp_guest_connect_btn == null or _mp_pen_radar == null:
		return
	if _mp_guest_joined:
		_mp_guest_connect_btn.visible = false
		return
	_mp_guest_connect_btn.visible = true
	var sel := _mp_pen_radar.get_selected_index()
	_mp_guest_connect_btn.disabled = (sel < 0 or sel >= _mp_discovered_hosts.size())


func _on_mp_guest_connect_pressed() -> void:
	if _mp_pen_radar == null:
		return
	var sel := _mp_pen_radar.get_selected_index()
	if sel < 0 or sel >= _mp_discovered_hosts.size():
		return
	var target: Dictionary = _mp_discovered_hosts[sel]
	var my_name := _mp_device_name if not _mp_device_name.is_empty() else GameState.get_local_device_name()
	if _mp_guest_status_lbl != null:
		_mp_guest_status_lbl.text = I18n.t("mp_guest_connecting", [str(target.get("host_name", "Host"))])
	if _mp_guest_connect_btn != null:
		_mp_guest_connect_btn.disabled = true
	GameState.net.guest_connect(str(target["ip"]), int(target["port"]), my_name)


func _on_net_hosts_discovered(hosts: Array) -> void:
	if _current_view != MenuView.MP_GUEST_LOBBY or _mp_guest_joined:
		return
	_mp_discovered_hosts = hosts.duplicate(true)
	var items: Array = []
	for h in _mp_discovered_hosts:
		var is_rejoin: bool = bool(h.get("rejoin", false))
		var is_bt_dev: bool = bool(h.get("is_bt", false))
		var sub_str := "" if is_bt_dev else ("↻" if is_rejoin else "%d/%d" % [int(h.get("players", 1)), int(h.get("max_players", 4))])
		items.append({
			"name": str(h.get("host_name", "Host")),
			"sub": sub_str,
			"is_host": true,
		})
	var sel := 0 if items.size() == 1 else (_mp_pen_radar.get_selected_index() if _mp_pen_radar != null else -1)
	if _mp_pen_radar != null:
		_mp_pen_radar.set_items(items, sel)
	if _mp_guest_status_lbl != null:
		if items.is_empty():
			_mp_guest_status_lbl.text = I18n.t("mp_guest_scanning")
		else:
			_mp_guest_status_lbl.text = I18n.t("mp_guest_found", [items.size()])
	_refresh_mp_guest_buttons()


func _on_net_lobby_updated(players_list: Array, pool_pigs: int) -> void:
	var items: Array = []
	for p in players_list:
		items.append({
			"name": str(p.get("name", "Player")),
			"sub": "",
			"is_host": bool(p.get("is_host", false)),
		})
	if _current_view == MenuView.MP_HOST_LOBBY:
		if _mp_pen_radar != null:
			_mp_pen_radar.set_items(items)
		if _mp_host_start_btn != null:
			var cnt := players_list.size()
			_mp_host_start_btn.disabled = (cnt < 2)
			if cnt < 2:
				_mp_host_start_btn.text = I18n.t("mp_host_waiting", [cnt])
			else:
				_mp_host_start_btn.text = I18n.t("mp_host_start", [cnt])
		_refresh_mp_host_pool_buttons()
	elif _current_view == MenuView.MP_GUEST_LOBBY and _mp_guest_joined:
		if _mp_pen_radar != null:
			_mp_pen_radar.set_items(items)
		if _mp_guest_status_lbl != null:
			_mp_guest_status_lbl.text = I18n.t("mp_guest_waiting_start", [GameState.net.connected_host_name, players_list.size(), pool_pigs])


func _on_net_guest_connected(host_name: String) -> void:
	if _current_view != MenuView.MP_GUEST_LOBBY:
		return
	_mp_guest_joined = true
	if _mp_pen_radar != null:
		_mp_pen_radar.set_selectable(false)
		_mp_pen_radar.set_scanning(true)
	if _mp_guest_status_lbl != null:
		_mp_guest_status_lbl.text = I18n.t("mp_guest_waiting_start", [host_name, GameState.net.lobby_players.size(), GameState.net.lobby_pool])
	_refresh_mp_guest_buttons()
	GameState.sfx.play_oink()


func _on_net_connection_failed(_reason: String) -> void:
	if _current_view == MenuView.MP_GUEST_LOBBY:
		_mp_guest_joined = false
		if _mp_guest_status_lbl != null:
			_mp_guest_status_lbl.text = I18n.t("mp_connect_failed")
		_refresh_mp_guest_buttons()


func _on_net_peer_disconnected(_reason: String) -> void:
	if _current_view == MenuView.MP_GUEST_LOBBY:
		_mp_guest_joined = false
		if _mp_pen_radar != null:
			_mp_pen_radar.set_selectable(true)
			_mp_pen_radar.set_items([])
		if _mp_guest_status_lbl != null:
			_mp_guest_status_lbl.text = I18n.t("mp_host_disconnected")
		_refresh_mp_guest_buttons()
		GameState.net.start_guest_scan(_mp_use_bluetooth)


func _on_net_game_started() -> void:
	get_tree().change_scene_to_file("res://scenes/Game.tscn")
