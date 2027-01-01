# HogDrop - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name TutorialDemoView
extends VBoxContainer

## Interaktywny, animowany pokaz zasad krok po kroku na prawdziwej planszy HogDrop!
## Kostka kula się, zatrzymuje, świnka wskakuje / wpada do dziury / następuje wpadka,
## a gracz czyta krótki opis i klika „Dalej ->”.

signal play_now_requested()

const BOARD_TEX_PATH: String = "res://pictures/board.png"
const PIG_TEX_PATH: String = "res://pictures/pig_token.png"

var _demo_canvas: Control
var _die: DieWidget
var _step_badge: Label
var _step_title: Label
var _step_desc: Label
var _choice_preview_row: HBoxContainer
var _demo_roll_pill: PanelContainer
var _demo_pass_pill: PanelContainer
var _choice_pulse_time: float = 0.0
var _next_btn: Button
var _replay_btn: Button

var _board_tex: Texture2D = null
var _pig_tex: Texture2D = null

var _step: int = 0 # 0..4
var _is_animating: bool = false
var _demo_slots: Dictionary = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
var _pop_zone: int = 0
var _pop_slot: int = -1
var _pop_t: float = 1.0
var _drop_t: float = 1.0
var _bust_warn_t: float = 0.0
var _bust_warn_zone: int = 0
var _flying: Array[Dictionary] = []


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 14)

	if ResourceLoader.exists(BOARD_TEX_PATH):
		_board_tex = load(BOARD_TEX_PATH)
	if ResourceLoader.exists(PIG_TEX_PATH):
		_pig_tex = load(PIG_TEX_PATH)

	_build_ui()
	_reset_demo()


func _build_ui() -> void:
	var is_land := GameState.landscape_mode

	var main_box: BoxContainer = HBoxContainer.new() if is_land else VBoxContainer.new()
	main_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_box.add_theme_constant_override("separation", 20 if is_land else 14)
	add_child(main_box)

	# Plansza pokazowa 1:1
	var board_wrap := AspectRatioContainer.new()
	board_wrap.ratio = 1.0
	board_wrap.stretch_mode = AspectRatioContainer.STRETCH_FIT
	board_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_wrap.custom_minimum_size = Vector2(320, 320) if is_land else Vector2(460, 460)
	main_box.add_child(board_wrap)

	_demo_canvas = Control.new()
	_demo_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_demo_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_demo_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_demo_canvas.draw.connect(_on_canvas_draw)
	board_wrap.add_child(_demo_canvas)

	# Prawa/dolna karta z kostką, opisem kroku i przyciskiem "Dalej ->"
	var info_card := PanelContainer.new()
	info_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER if is_land else Control.SIZE_SHRINK_BEGIN
	info_card.add_theme_stylebox_override("panel", UIStyle.make_panel(UIStyle.CARD_BG, UIStyle.CARD_BORDER, 24, 3, 6))
	main_box.add_child(info_card)

	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_top", 20)
	pad.add_theme_constant_override("margin_bottom", 20)
	pad.add_theme_constant_override("margin_left", 24)
	pad.add_theme_constant_override("margin_right", 24)
	info_card.add_child(pad)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	pad.add_child(col)

	var top_row := HBoxContainer.new()
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	top_row.add_theme_constant_override("separation", 18)
	col.add_child(top_row)

	_die = DieWidget.new()
	_die.custom_minimum_size = Vector2(88, 88)
	top_row.add_child(_die)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 4)
	top_row.add_child(title_col)

	_step_badge = Label.new()
	_step_badge.add_theme_font_size_override("font_size", 22)
	_step_badge.add_theme_color_override("font_color", UIStyle.PIG_PINK)
	title_col.add_child(_step_badge)

	_step_title = Label.new()
	_step_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_step_title.add_theme_font_size_override("font_size", 30)
	_step_title.add_theme_color_override("font_color", UIStyle.WOOD_DARK)
	title_col.add_child(_step_title)

	_step_desc = Label.new()
	_step_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_step_desc.custom_minimum_size = Vector2(0, 88)
	_step_desc.add_theme_font_size_override("font_size", 24)
	_step_desc.add_theme_color_override("font_color", UIStyle.TEXT_MAIN)
	col.add_child(_step_desc)

	# Podgląd wyboru [ Rzuć kostką | Pas ] z naprzemiennym miganiem (widoczny w Kroku 3!)
	_choice_preview_row = HBoxContainer.new()
	_choice_preview_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_choice_preview_row.add_theme_constant_override("separation", 16)
	_choice_preview_row.visible = false
	col.add_child(_choice_preview_row)

	_demo_roll_pill = _make_demo_action_pill(I18n.t("btn_roll"), UIStyle.PIG_PINK)
	_choice_preview_row.add_child(_demo_roll_pill)

	var or_lbl := Label.new()
	or_lbl.text = "/"
	or_lbl.add_theme_font_size_override("font_size", 28)
	or_lbl.add_theme_color_override("font_color", UIStyle.TEXT_MUTED)
	_choice_preview_row.add_child(or_lbl)

	_demo_pass_pill = _make_demo_action_pill(I18n.t("btn_pass"), UIStyle.ACCENT_GREEN)
	_choice_preview_row.add_child(_demo_pass_pill)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 14)
	col.add_child(btn_row)

	_replay_btn = Button.new()
	_replay_btn.text = I18n.t("demo_btn_replay")
	_replay_btn.custom_minimum_size = Vector2(0, 86)
	_replay_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_replay_btn.size_flags_stretch_ratio = 0.75
	_replay_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_button(
		_replay_btn,
		UIStyle.BTN_NEUTRAL,
		UIStyle.BTN_NEUTRAL_HOVER,
		Color("#DAC3A6"),
		UIStyle.WOOD_DARK,
		20,
		UIStyle.BTN_NEUTRAL_BORDER,
		2,
		26
	)
	_replay_btn.pressed.connect(_reset_demo)
	btn_row.add_child(_replay_btn)

	_next_btn = Button.new()
	_next_btn.text = I18n.t("demo_btn_next")
	_next_btn.custom_minimum_size = Vector2(0, 86)
	_next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next_btn.size_flags_stretch_ratio = 1.25
	_next_btn.focus_mode = Control.FOCUS_NONE
	UIStyle.style_tactile_button(
		_next_btn,
		UIStyle.PIG_PINK,
		UIStyle.PIG_PINK_HOVER,
		UIStyle.PIG_PINK_PRESSED,
		Color.WHITE,
		20,
		30
	)
	_next_btn.pressed.connect(_on_next_pressed)
	btn_row.add_child(_next_btn)


func _make_demo_action_pill(label_text: String, bg_col: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(0, 62)
	p.add_theme_stylebox_override("panel", UIStyle.make_panel(bg_col, Color.WHITE, 18, 3, 4))
	var lbl := Label.new()
	lbl.text = label_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 26)
	lbl.add_theme_color_override("font_color", Color.WHITE)
	p.add_child(lbl)
	return p


func _reset_demo() -> void:
	_is_animating = false
	_step = 0
	_choice_pulse_time = 0.0
	if _choice_preview_row != null:
		_choice_preview_row.visible = false
	_demo_slots = {1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
	_pop_zone = 0
	_pop_slot = -1
	_pop_t = 1.0
	_drop_t = 1.0
	_bust_warn_t = 0.0
	_bust_warn_zone = 0
	_flying.clear()
	_die.die_value = 0
	_update_step_text(0)
	_next_btn.disabled = false
	_next_btn.text = I18n.t("demo_btn_start")
	_replay_btn.visible = false
	_demo_canvas.queue_redraw()


func _update_step_text(step_idx: int) -> void:
	_step_badge.text = I18n.t("demo_step_badge", [step_idx, 4]) if step_idx > 0 else I18n.t("demo_intro_badge")
	_step_title.text = I18n.t("demo_s%d_title" % step_idx)
	_step_desc.text = I18n.t("demo_s%d_desc" % step_idx)


func _on_next_pressed() -> void:
	if _is_animating:
		return
	if _step >= 4:
		play_now_requested.emit()
		return
	_step += 1
	await _play_step(_step)


func _play_step(step_idx: int) -> void:
	_is_animating = true
	_next_btn.disabled = true
	_replay_btn.visible = true

	match step_idx:
		1:
			# Krok 1: Rzut 3 -> stawiamy świnkę na żółtym polu 3 (1. runda: rzut 1/2)
			_die.play_roll_to(3, 1.0)
			GameState.sfx.play_dice_roll()
			await get_tree().create_timer(1.0).timeout
			if not is_inside_tree():
				return
			_demo_slots[3] = 1
			_pop_zone = 3
			_pop_slot = 0
			_pop_t = 0.0
			GameState.sfx.play_place()
			_update_step_text(1)
			_next_btn.text = I18n.t("demo_btn_next")

		2:
			# Krok 2: Rzut 6 -> świnka wpada do środka chlewika! (1. runda: rzut 2/2)
			_die.play_roll_to(6, 1.0)
			GameState.sfx.play_dice_roll()
			await get_tree().create_timer(1.0).timeout
			if not is_inside_tree():
				return
			_drop_t = 0.0
			GameState.sfx.play_hole()
			_update_step_text(2)
			_next_btn.text = I18n.t("demo_btn_next")

		3:
			# Krok 3: Rzut 1 -> jedyny biały dołek (1) staje się pełny (można Pas lub ryzykować!)
			_die.play_roll_to(1, 1.0)
			GameState.sfx.play_dice_roll()
			await get_tree().create_timer(1.0).timeout
			if not is_inside_tree():
				return
			_demo_slots[1] = 1
			_pop_zone = 1
			_pop_slot = 0
			_pop_t = 0.0
			GameState.sfx.play_place()
			_update_step_text(3)
			_choice_pulse_time = 0.0
			if _choice_preview_row != null:
				_choice_preview_row.visible = true
			_next_btn.text = I18n.t("demo_btn_next")

		4:
			if _choice_preview_row != null:
				_choice_preview_row.visible = false
			# Krok 4: Znowu rzut 1 -> WPADKA! Pole 1 pulsuje na czerwono i WSZYSTKIE świnki odlatują!
			_die.play_roll_to(1, 1.0)
			GameState.sfx.play_dice_roll()
			await get_tree().create_timer(1.0).timeout
			if not is_inside_tree():
				return
			_bust_warn_zone = 1
			_bust_warn_t = 1.2
			GameState.sfx.play_bust()
			await get_tree().create_timer(1.2).timeout
			if not is_inside_tree():
				return
			_bust_warn_zone = 0
			_bust_warn_t = 0.0
			_flying.clear()
			var c := 0
			for z in [1, 3]:
				var pos_list: Array = BoardView.ZONE_POSITIONS[z]
				for idx in range(int(_demo_slots[z])):
					_flying.append({
						"start": pos_list[idx],
						"delay": float(c) * 0.08,
						"elapsed": 0.0,
						"duration": 0.75,
					})
					c += 1
				_demo_slots[z] = 0
			_update_step_text(4)
			_next_btn.text = I18n.t("btn_play_now")

	_is_animating = false
	_next_btn.disabled = false


func _process(delta: float) -> void:
	if _choice_preview_row != null and _choice_preview_row.visible:
		_choice_pulse_time += delta * 3.4
		var wave := sin(_choice_pulse_time) # -1..+1: naprzemiennie miga Rzuć kostką / Pas!
		var roll_active := wave >= 0.0
		var intensity := absf(wave)
		if _demo_roll_pill != null:
			_demo_roll_pill.modulate = Color(1.0, 1.0, 1.0, 1.0) if roll_active else Color(1.0, 1.0, 1.0, 0.42)
			_demo_roll_pill.scale = Vector2.ONE * (1.0 + 0.05 * intensity if roll_active else 0.96)
			_demo_roll_pill.pivot_offset = _demo_roll_pill.size * 0.5
		if _demo_pass_pill != null:
			_demo_pass_pill.modulate = Color(1.0, 1.0, 1.0, 1.0) if not roll_active else Color(1.0, 1.0, 1.0, 0.42)
			_demo_pass_pill.scale = Vector2.ONE * (1.0 + 0.05 * intensity if not roll_active else 0.96)
			_demo_pass_pill.pivot_offset = _demo_pass_pill.size * 0.5

	var dirty := false
	if _pop_t < 1.0:
		_pop_t = minf(1.0, _pop_t + delta * 2.1)
		dirty = true
	if _drop_t < 1.0:
		_drop_t = minf(1.0, _drop_t + delta * 1.25)
		dirty = true
	if _bust_warn_t > 0.0:
		_bust_warn_t = maxf(0.0, _bust_warn_t - delta)
		dirty = true
	if not _flying.is_empty():
		var keep: Array[Dictionary] = []
		for fp in _flying:
			fp["elapsed"] = float(fp["elapsed"]) + delta
			if float(fp["elapsed"]) < float(fp["delay"]) + float(fp["duration"]):
				keep.append(fp)
		_flying = keep
		dirty = true
	if dirty and _demo_canvas != null:
		_demo_canvas.queue_redraw()


func _on_canvas_draw() -> void:
	var s := minf(_demo_canvas.size.x, _demo_canvas.size.y)
	if s < 20.0:
		return
	var origin := (_demo_canvas.size - Vector2(s, s)) * 0.5
	var rect := Rect2(origin, Vector2(s, s))
	if _board_tex != null:
		_demo_canvas.draw_texture_rect(_board_tex, rect, false)

	var hole_r := s * BoardView.HOLE_RADIUS_RATIO

	# Animacja wpadania do środka (6)
	if _drop_t < 1.0:
		var hc := origin + BoardView.CENTER_HOLE_POS * s
		var hr := s * BoardView.CENTER_HOLE_RATIO
		_demo_canvas.draw_arc(hc, hr * 1.15, 0.0, TAU, 36, Color(1.0, 0.90, 0.45, 0.85 * (1.0 - _drop_t)), 5.0, true)
		var eased := _drop_t * _drop_t
		var pr := hole_r * lerpf(1.2, 0.25, eased)
		var alpha := 1.0 - pow(_drop_t, 2.2)
		var pos := hc + Vector2(0.0, lerpf(-hr * 0.5, hr * 0.1, eased))
		_draw_pig(pos, pr, alpha)

	# Postawione świnki na polach 1..5
	for z in range(1, 6):
		var occ: int = int(_demo_slots.get(z, 0))
		var positions: Array = BoardView.ZONE_POSITIONS[z]
		for i in range(positions.size()):
			var center := origin + (positions[i] as Vector2) * s
			if _bust_warn_t > 0.0 and _bust_warn_zone == z:
				var pulse := 0.55 + 0.45 * sin(_bust_warn_t * 26.0)
				_demo_canvas.draw_circle(center, hole_r * 1.28, Color(1.0, 0.16, 0.16, 0.55 * pulse))
				_demo_canvas.draw_arc(center, hole_r * 1.24, 0.0, TAU, 32, Color("#FF2B2B"), 5.0, true)
			if i < occ:
				var sc := 1.0
				var x_sh := 0.0
				if _bust_warn_t > 0.0 and _bust_warn_zone == z:
					x_sh = sin(_bust_warn_t * 48.0) * 5.0
					sc = 1.08
				elif z == _pop_zone and i == _pop_slot and _pop_t < 1.0:
					sc = lerpf(0.25, 1.0, _pop_t) + sin(_pop_t * PI) * 0.22
				_draw_pig(center + Vector2(x_sh, 0.0), hole_r * 0.88 * sc, 1.0)

	# Odlatujące świnki przy wpadce
	for fp in _flying:
		var el: float = float(fp["elapsed"])
		var dl: float = float(fp["delay"])
		var dur: float = float(fp["duration"])
		var st_pos := origin + (fp["start"] as Vector2) * s
		if el < dl:
			_draw_pig(st_pos, hole_r * 0.88, 1.0)
			continue
		var t := clampf((el - dl) / dur, 0.0, 1.0)
		var pos := st_pos.lerp(origin + Vector2(s * 0.5, s * 1.12), t * t)
		pos.y -= sin(t * PI) * s * 0.12
		var alpha := 1.0 if t < 0.7 else lerpf(1.0, 0.0, (t - 0.7) / 0.3)
		_draw_pig(pos, hole_r * lerpf(0.88, 0.55, t * t), alpha)


func _draw_pig(center: Vector2, radius: float, alpha: float) -> void:
	if radius <= 1.0 or alpha <= 0.01:
		return
	_demo_canvas.draw_circle(center + Vector2(2, 3), radius * 0.92, Color(0.10, 0.04, 0.01, 0.22 * alpha))
	if _pig_tex != null:
		var d := radius * 2.16
		_demo_canvas.draw_texture_rect(_pig_tex, Rect2(center - Vector2(d * 0.5, d * 0.5), Vector2(d, d)), false, Color(1, 1, 1, alpha))
