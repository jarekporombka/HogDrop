# HogDrop - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name BoardView
extends Control

## Plansza HogDrop z ręcznie ilustrowaną drewnianą grafiką (res://pictures/board.png)
## + animowane świnki, podświetlenia aktywnej strefy, 2-fazowa wpadka i odlatujące świnki.

const BOARD_TEX_PATH: String = "res://pictures/board.png"
const PIG_TEX_PATH: String = "res://pictures/pig_token.png"

const HOLE_RADIUS_RATIO: float = 0.058
const CENTER_HOLE_RATIO: float = 0.105
const CENTER_HOLE_POS: Vector2 = Vector2(0.50, 0.485)

# Dokładne znormalizowane środki 15 kolorowych dołków na board.png
const ZONE_POSITIONS: Dictionary = {
	1: [
		Vector2(0.648, 0.630),
	],
	2: [
		Vector2(0.752, 0.730),
		Vector2(0.858, 0.832),
	],
	3: [
		Vector2(0.648, 0.340),
		Vector2(0.752, 0.240),
		Vector2(0.858, 0.138),
	],
	4: [
		Vector2(0.160, 0.155),
		Vector2(0.335, 0.155),
		Vector2(0.160, 0.325),
		Vector2(0.335, 0.325),
	],
	5: [
		Vector2(0.150, 0.625),
		Vector2(0.360, 0.625),
		Vector2(0.255, 0.728),
		Vector2(0.150, 0.830),
		Vector2(0.360, 0.830),
	],
}

var _board_tex: Texture2D = null
var _pig_tex: Texture2D = null

var _highlighted_zone: int = 0
var _highlight_all_board: bool = false
var _highlight_timer: float = 0.0
var _highlight_is_bust: bool = false
var _bust_warning_zone: int = 0
var _bust_warning_timer: float = 0.0

# Animacja wstawiania świnki (pop-in)
var _pop_zone: int = 0
var _pop_slot_index: int = -1
var _pop_progress: float = 1.0

# Animacja wpadania świnki do chlewika (6)
var _drop_progress: float = 1.0

# Animacja zabierania świnek przy wpadce
var _flying_pigs: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if ResourceLoader.exists(BOARD_TEX_PATH):
		_board_tex = load(BOARD_TEX_PATH)
	if ResourceLoader.exists(PIG_TEX_PATH):
		_pig_tex = load(PIG_TEX_PATH)


func _process(delta: float) -> void:
	var needs_redraw := false

	if _highlight_timer > 0.0:
		_highlight_timer = maxf(0.0, _highlight_timer - delta)
		if _highlight_timer == 0.0:
			_highlighted_zone = 0
			_highlight_all_board = false
			_highlight_is_bust = false
		needs_redraw = true

	if _bust_warning_timer > 0.0:
		_bust_warning_timer = maxf(0.0, _bust_warning_timer - delta)
		if _bust_warning_timer == 0.0:
			_bust_warning_zone = 0
		needs_redraw = true

	if _pop_progress < 1.0:
		_pop_progress = minf(1.0, _pop_progress + delta * 1.85)
		needs_redraw = true

	if _drop_progress < 1.0:
		_drop_progress = minf(1.0, _drop_progress + delta * 1.15)
		needs_redraw = true

	if not _flying_pigs.is_empty():
		var still_flying: Array[Dictionary] = []
		for fp in _flying_pigs:
			fp["elapsed"] = float(fp["elapsed"]) + delta
			if float(fp["elapsed"]) < float(fp["delay"]) + float(fp["duration"]):
				still_flying.append(fp)
		_flying_pigs = still_flying
		needs_redraw = true

	if needs_redraw:
		queue_redraw()


func trigger_place_effect(zone: int, slot_index: int) -> void:
	_highlighted_zone = zone
	_highlight_all_board = false
	_highlight_timer = 1.15
	_highlight_is_bust = false
	_pop_zone = zone
	_pop_slot_index = slot_index
	_pop_progress = 0.0
	queue_redraw()


func trigger_hole_effect() -> void:
	_highlighted_zone = 6
	_highlight_all_board = false
	_highlight_timer = 1.25
	_highlight_is_bust = false
	_drop_progress = 0.0
	queue_redraw()


func trigger_bust_warning(zone: int, duration: float = 1.50) -> void:
	_bust_warning_zone = zone
	_bust_warning_timer = duration
	_highlighted_zone = zone
	_highlight_all_board = false
	_highlight_timer = duration
	_highlight_is_bust = true
	queue_redraw()


func trigger_bust_effect(zone: int, all_board: bool = false, cleared_slots: Dictionary = {}) -> void:
	_bust_warning_zone = 0
	_bust_warning_timer = 0.0
	_highlighted_zone = zone
	_highlight_all_board = all_board
	_highlight_timer = 1.15
	_highlight_is_bust = true

	_flying_pigs.clear()
	var idx_counter := 0
	for z in range(1, 6):
		var count := int(cleared_slots.get(z, 0))
		if count <= 0:
			continue
		var positions: Array = ZONE_POSITIONS[z]
		for slot_i in range(mini(count, positions.size())):
			var pos_norm: Vector2 = positions[slot_i]
			_flying_pigs.append({
				"start_norm": pos_norm,
				"delay": float(idx_counter) * 0.045,
				"elapsed": 0.0,
				"duration": 0.85,
				"arc_x": (0.5 - pos_norm.x) * 0.35 + randf_range(-0.06, 0.06),
			})
			idx_counter += 1

	queue_redraw()


func refresh() -> void:
	queue_redraw()


func _draw() -> void:
	var side: float = minf(size.x, size.y)
	if side <= 20.0:
		return

	var origin := (size - Vector2(side, side)) * 0.5
	var board_rect := Rect2(origin, Vector2(side, side))

	# Miękki cień pod drewnianą planszą
	var shadow_sb := StyleBoxFlat.new()
	shadow_sb.bg_color = Color(0.14, 0.07, 0.02, 0.28)
	shadow_sb.set_corner_radius_all(int(side * 0.055))
	draw_style_box(shadow_sb, Rect2(origin + Vector2(6, 12), Vector2(side, side)))

	# Główna ilustracja planszy (board.png)
	if _board_tex != null:
		draw_texture_rect(_board_tex, board_rect, false)
	else:
		draw_rect(board_rect, Color("#B88554"))

	# Efekt podświetlenia i animacja wpadania do chlewika (6)
	_draw_center_effects(origin, side)

	# Podświetlenia i postawione świnki na polach 1-5
	for zone in range(1, 6):
		_draw_zone_overlay(origin, side, zone)

	_draw_flying_pigs(origin, side)


func _draw_center_effects(origin: Vector2, side: float) -> void:
	var center := origin + CENTER_HOLE_POS * side
	var hole_r := side * CENTER_HOLE_RATIO

	if _highlighted_zone == 6 and _highlight_timer > 0.0:
		draw_arc(center, hole_r * 1.18, 0.0, TAU, 48, Color(1.0, 0.90, 0.48, 0.72 * _highlight_timer), 7.0, true)

	if _drop_progress < 1.0:
		var t := _drop_progress
		var eased := t * t
		var pig_r := side * HOLE_RADIUS_RATIO * lerpf(1.22, 0.22, eased)
		var pig_alpha := 1.0 - pow(t, 2.4)
		var pig_pos := center + Vector2(sin(t * PI * 2.0) * hole_r * 0.08, lerpf(-hole_r * 0.55, hole_r * 0.12, eased))
		_draw_pig_sprite(pig_pos, pig_r, pig_alpha)


func _draw_zone_overlay(origin: Vector2, side: float, zone: int) -> void:
	var positions: Array = ZONE_POSITIONS[zone]
	var occupied: int = int(GameState.board_slots.get(zone, 0))
	var hole_r: float = side * HOLE_RADIUS_RATIO

	var is_warning_zone: bool = (_bust_warning_timer > 0.0 and _bust_warning_zone == zone)
	var is_highlighted: bool = (_highlight_timer > 0.0) and (_highlighted_zone == zone or (_highlight_is_bust and _highlight_all_board))

	for idx in range(positions.size()):
		var norm_pos: Vector2 = positions[idx]
		var center: Vector2 = origin + norm_pos * side

		if is_warning_zone:
			var pulse := 0.55 + 0.45 * sin(_bust_warning_timer * 26.0)
			draw_circle(center, hole_r * 1.28, Color(1.0, 0.16, 0.16, 0.55 * pulse))
			draw_arc(center, hole_r * 1.24, 0.0, TAU, 32, Color("#FF2B2B"), 6.0, true)
		elif is_highlighted:
			var glow_col := Color(1.0, 0.30, 0.28, 0.48 * _highlight_timer) if _highlight_is_bust else Color(1.0, 0.94, 0.58, 0.55 * _highlight_timer)
			draw_arc(center, hole_r * 1.15, 0.0, TAU, 32, glow_col, 6.0, true)

		if idx < occupied:
			var scale_mult := 1.0
			var y_offset := 0.0
			var x_shake := 0.0
			if is_warning_zone:
				x_shake = sin(_bust_warning_timer * 48.0 + float(idx)) * 5.0
				scale_mult = 1.08
			elif zone == _pop_zone and idx == _pop_slot_index and _pop_progress < 1.0:
				var t := _pop_progress
				scale_mult = lerpf(0.25, 1.0, minf(1.0, t * 1.15)) + sin(t * PI) * 0.22
				y_offset = -hole_r * 0.55 * (1.0 - t) * (1.0 - t)
			_draw_pig_sprite(center + Vector2(x_shake, y_offset), hole_r * 0.88 * scale_mult, 1.0)


func _draw_flying_pigs(origin: Vector2, side: float) -> void:
	if _flying_pigs.is_empty():
		return

	var hole_r: float = side * HOLE_RADIUS_RATIO
	for fp in _flying_pigs:
		var elapsed: float = float(fp["elapsed"])
		var delay: float = float(fp["delay"])
		var duration: float = float(fp["duration"])
		var start_pos: Vector2 = origin + (fp["start_norm"] as Vector2) * side

		if elapsed < delay:
			_draw_pig_sprite(start_pos, hole_r * 0.88, 1.0)
			continue

		var t := clampf((elapsed - delay) / duration, 0.0, 1.0)
		var eased := t * t
		var target_pos := origin + Vector2(side * (0.5 + float(fp["arc_x"])), side * 1.16)
		var pos := start_pos.lerp(target_pos, eased)
		pos.y -= sin(t * PI) * side * 0.14
		var sc := lerpf(0.88, 0.55, eased) + sin(t * PI) * 0.18
		var alpha := 1.0 if t < 0.72 else lerpf(1.0, 0.0, (t - 0.72) / 0.28)
		_draw_pig_sprite(pos, hole_r * sc, alpha)


func _draw_pig_sprite(center: Vector2, radius: float, alpha: float) -> void:
	if radius <= 1.0 or alpha <= 0.01:
		return
	draw_circle(center + Vector2(2.0, 4.0), radius * 0.94, Color(0.10, 0.04, 0.01, 0.24 * alpha))
	if _pig_tex != null:
		var d := radius * 2.18
		draw_texture_rect(_pig_tex, Rect2(center - Vector2(d * 0.5, d * 0.5), Vector2(d, d)), false, Color(1.0, 1.0, 1.0, alpha))
	else:
		PigDrawer.draw_pig(self, center, radius, alpha)
