# HogDrop - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name PenRadarView
extends Control

## Ilustrowana drewniana zagroda-radar dla trybu Multiplayer:
## - Pulsujące kręgi radaru na miękkiej łące w środku ogrodzonej zagrody
## - Każde znalezione / podłączone urządzenie wyskakuje jako świnka z nazwą telefonu pod spodem
## - W trybie Gościa kliknięcie świnki wybiera Hosta do połączenia.

signal item_selected(index: int)

const PIG_TEX_PATH: String = "res://pictures/pig_token.png"

var _pig_tex: Texture2D = null
var _items: Array = [] # Array[Dictionary]: {"name": String, "sub": String, "is_host": bool}
var _selected_index: int = -1
var _selectable: bool = false
var _scanning: bool = true
var _pulse_time: float = 0.0
var _pop_timers: Array[float] = []
var _slot_rects: Array[Rect2] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if ResourceLoader.exists(PIG_TEX_PATH):
		_pig_tex = load(PIG_TEX_PATH)


func set_selectable(enabled: bool) -> void:
	_selectable = enabled
	queue_redraw()


func set_scanning(active: bool) -> void:
	_scanning = active
	queue_redraw()


func set_items(items: Array, selected_idx: int = -1) -> void:
	var old_count := _items.size()
	_items = items.duplicate(true)
	_selected_index = selected_idx
	if _selected_index >= _items.size():
		_selected_index = _items.size() - 1 if _selectable and _items.size() > 0 else -1
	while _pop_timers.size() < _items.size():
		_pop_timers.append(0.0 if _pop_timers.size() >= old_count else 1.0)
	if _pop_timers.size() > _items.size():
		_pop_timers.resize(_items.size())
	queue_redraw()


func get_selected_index() -> int:
	return _selected_index


func _process(delta: float) -> void:
	var redraw := false
	if _scanning:
		_pulse_time = fmod(_pulse_time + delta * 0.55, 1.0)
		redraw = true
	for i in range(_pop_timers.size()):
		if _pop_timers[i] < 1.0:
			_pop_timers[i] = minf(1.0, _pop_timers[i] + delta * 2.6)
			redraw = true
	if redraw:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not _selectable or _items.is_empty():
		return
	var click_pos := Vector2(-1, -1)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		click_pos = event.position
	elif event is InputEventScreenTouch and event.pressed:
		click_pos = event.position
	else:
		return

	for i in range(_slot_rects.size()):
		if _slot_rects[i].has_point(click_pos):
			_selected_index = i
			item_selected.emit(i)
			queue_redraw()
			accept_event()
			return


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w < 40.0 or h < 40.0:
		return

	# 1. Trawa łąki wewnątrz zagrody
	var pen_rect := Rect2(8.0, 8.0, w - 16.0, h - 16.0)
	var grass_sb := StyleBoxFlat.new()
	grass_sb.bg_color = Color("#B7D88A")
	grass_sb.border_color = Color("#8EB85C")
	grass_sb.set_border_width_all(3)
	grass_sb.set_corner_radius_all(22)
	draw_style_box(grass_sb, pen_rect)

	# Delikatna cieplejsza polanka w środku zagrody
	var center := pen_rect.get_center()
	var max_r := minf(pen_rect.size.x, pen_rect.size.y) * 0.44
	draw_circle(center, max_r * 0.88, Color("#C6E29B", 0.55))

	# 2. Pulsujące kręgi radaru w zagrodzie
	if _scanning:
		for ring_i in range(3):
			var phase := fmod(_pulse_time + float(ring_i) * 0.333, 1.0)
			var r := lerpf(max_r * 0.14, max_r * 1.05, phase)
			var alpha := (1.0 - phase) * 0.48
			draw_arc(center, r, 0.0, TAU, 48, Color(1.0, 0.98, 0.88, alpha), 3.5, true)

	# Kilka kępek siana/trawy dla klimatu
	var straw_col := Color("#88AE54", 0.55)
	var tufts := [
		Vector2(0.14, 0.22), Vector2(0.86, 0.24),
		Vector2(0.16, 0.80), Vector2(0.84, 0.78),
	]
	for t in tufts:
		var p := pen_rect.position + Vector2(pen_rect.size.x * t.x, pen_rect.size.y * t.y)
		draw_line(p, p + Vector2(-7, -9), straw_col, 2.5, true)
		draw_line(p, p + Vector2(0, -11), straw_col, 2.5, true)
		draw_line(p, p + Vector2(7, -8), straw_col, 2.5, true)

	# 3. Drewniany płotek zagrody dookoła
	_draw_wooden_fence(pen_rect)

	# 4. Świnki (znalezione Hosty lub podłączeni gracze) z podpisem nazwy telefonu na dole
	_slot_rects.clear()
	var count := _items.size()
	if count == 0:
		return

	var positions := _compute_slot_centers(pen_rect, count)
	var cols: int = 1 if count == 1 else (2 if count <= 4 else 3)
	var rows: int = int(ceil(float(count) / float(cols)))
	var cell_w := pen_rect.size.x / float(cols)
	var cell_h := pen_rect.size.y / float(rows)
	var pig_size := clampf(minf(cell_w * 0.48, cell_h * 0.56), 54.0, 118.0)
	var font := ThemeDB.fallback_font
	var fsize := clampi(int(pig_size * 0.22), 16, 23)

	for i in range(count):
		var item: Dictionary = _items[i]
		var pos: Vector2 = positions[i]
		var pop_t: float = _pop_timers[i] if i < _pop_timers.size() else 1.0
		var scale_f := lerpf(0.25, 1.0, pop_t) + sin(pop_t * PI) * 0.16
		var cur_s := pig_size * scale_f
		var is_sel := (_selectable and i == _selected_index)

		var hit_rect := Rect2(pos - Vector2(pig_size * 0.72, pig_size * 0.58), Vector2(pig_size * 1.44, pig_size * 1.42))
		_slot_rects.append(hit_rect)

		# Podświetlenie zaznaczonej świnki (w trybie Gościa)
		if is_sel:
			draw_circle(pos, cur_s * 0.62, Color(0.92, 0.35, 0.50, 0.28))
			draw_arc(pos, cur_s * 0.60, 0.0, TAU, 36, UIStyle.PIG_PINK, 5.0, true)

		# Miękki cień pod świnką
		draw_circle(pos + Vector2(2, 6), cur_s * 0.44, Color(0.14, 0.20, 0.06, 0.28))

		# Grafika świnki
		var draw_rect_pig := Rect2(pos - Vector2(cur_s * 0.5, cur_s * 0.5), Vector2(cur_s, cur_s))
		if _pig_tex != null:
			draw_texture_rect(_pig_tex, draw_rect_pig, false)
		else:
			PigDrawer.draw_pig(self, pos, cur_s * 0.42, 1.0)

		# Plakietka z nazwą telefonu / gracza pod świnką
		var display_name := str(item.get("name", "Player"))
		if bool(item.get("is_host", false)):
			display_name = "★ " + display_name
		var sub_text := str(item.get("sub", ""))
		var label_text := display_name if sub_text.is_empty() else "%s (%s)" % [display_name, sub_text]
		if label_text.length() > 22:
			label_text = label_text.substr(0, 21) + "…"

		var tsize := font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		var pill_w := maxf(tsize.x + 24.0, 90.0)
		var pill_h := float(fsize) + 14.0
		var pill_rect := Rect2(pos.x - pill_w * 0.5, pos.y + pig_size * 0.52, pill_w, pill_h)

		var pill_sb := StyleBoxFlat.new()
		pill_sb.bg_color = UIStyle.PIG_PINK if is_sel else Color("#FFF8EE", 0.94)
		pill_sb.border_color = UIStyle.PIG_PINK_PRESSED if is_sel else UIStyle.WOOD_MED
		pill_sb.set_border_width_all(2)
		pill_sb.set_corner_radius_all(int(pill_h * 0.5))
		draw_style_box(pill_sb, pill_rect)

		var text_col := Color.WHITE if is_sel else UIStyle.WOOD_DARK
		var tpos := pill_rect.get_center() + Vector2(-tsize.x * 0.5, tsize.y * 0.30)
		draw_string(font, tpos, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, text_col)


func _compute_slot_centers(r: Rect2, count: int) -> Array[Vector2]:
	var res: Array[Vector2] = []
	if count <= 0:
		return res
	var cols: int = 1 if count == 1 else (2 if count <= 4 else 3)
	var rows: int = int(ceil(float(count) / float(cols)))
	var inner_top := r.position.y + 18.0
	var inner_h := r.size.y - 42.0
	var row_h := inner_h / float(rows)

	for i in range(count):
		@warning_ignore("integer_division")
		var row_idx: int = i / cols
		var col_idx: int = i % cols
		var items_in_this_row: int = mini(cols, count - row_idx * cols)
		var col_w := (r.size.x - 24.0) / float(items_in_this_row)
		var cx := r.position.x + 12.0 + col_w * (float(col_idx) + 0.5)
		var cy := inner_top + row_h * (float(row_idx) + 0.42)
		res.append(Vector2(cx, cy))
	return res


func _draw_wooden_fence(r: Rect2) -> void:
	var rail_dark := Color("#784823")
	var rail_light := Color("#B87E4C")
	# Górna i dolna belka
	draw_rect(Rect2(r.position.x + 8, r.position.y - 3, r.size.x - 16, 8), rail_dark)
	draw_rect(Rect2(r.position.x + 8, r.position.y - 3, r.size.x - 16, 3), rail_light)
	draw_rect(Rect2(r.position.x + 8, r.end.y - 5, r.size.x - 16, 8), rail_dark)
	draw_rect(Rect2(r.position.x + 8, r.end.y - 5, r.size.x - 16, 3), rail_light)
	# Lewa i prawa belka
	draw_rect(Rect2(r.position.x - 3, r.position.y + 8, 8, r.size.y - 16), rail_dark)
	draw_rect(Rect2(r.position.x - 3, r.position.y + 8, 3, r.size.y - 16), rail_light)
	draw_rect(Rect2(r.end.x - 5, r.position.y + 8, 8, r.size.y - 16), rail_dark)
	draw_rect(Rect2(r.end.x - 5, r.position.y + 8, 3, r.size.y - 16), rail_light)

	# Słupki drewniane na rogach i w połowie boków
	var posts := [
		Vector2(r.position.x - 6, r.position.y - 6),
		Vector2(r.position.x + r.size.x * 0.5 - 7, r.position.y - 6),
		Vector2(r.end.x - 8, r.position.y - 6),
		Vector2(r.position.x - 6, r.end.y - 8),
		Vector2(r.position.x + r.size.x * 0.5 - 7, r.end.y - 8),
		Vector2(r.end.x - 8, r.end.y - 8),
	]
	for p in posts:
		draw_rect(Rect2(p + Vector2(1.5, 2.0), Vector2(14, 14)), Color(0.15, 0.07, 0.02, 0.30))
		draw_rect(Rect2(p, Vector2(14, 14)), Color("#5E3516"))
		draw_rect(Rect2(p + Vector2(2, 2), Vector2(10, 10)), Color("#A56D3E"))
