# HogDrop - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name PigDrawer
extends RefCounted

## Proceduralne rysowanie uroczych różowych świnek i kostki (bez zewnętrznych PNG).


static func draw_oval(canvas: CanvasItem, center: Vector2, rx: float, ry: float, color: Color, segments: int = 20) -> void:
	var pts := PackedVector2Array()
	pts.resize(segments)
	for i in range(segments):
		var angle: float = TAU * float(i) / float(segments)
		pts[i] = Vector2(center.x + cos(angle) * rx, center.y + sin(angle) * ry)
	canvas.draw_colored_polygon(pts, color)


static func draw_oval_outline(canvas: CanvasItem, center: Vector2, rx: float, ry: float, color: Color, width: float = 2.0, segments: int = 24) -> void:
	var pts := PackedVector2Array()
	pts.resize(segments + 1)
	for i in range(segments + 1):
		var angle: float = TAU * float(i) / float(segments)
		pts[i] = Vector2(center.x + cos(angle) * rx, center.y + sin(angle) * ry)
	canvas.draw_polyline(pts, color, width, true)


static func draw_pig(canvas: CanvasItem, center: Vector2, radius: float, alpha: float = 1.0, golden: bool = false) -> void:
	if radius <= 1.0 or alpha <= 0.01:
		return

	var body_color := Color(0.97, 0.78, 0.30, alpha) if golden else Color(0.97, 0.67, 0.77, alpha)
	var outline_color := Color(0.62, 0.42, 0.08, alpha) if golden else Color(0.75, 0.37, 0.49, alpha)
	var highlight_color := Color(1.0, 0.95, 0.72, 0.75 * alpha) if golden else Color(1.0, 0.89, 0.93, 0.65 * alpha)
	var ear_inner_color := Color(0.84, 0.58, 0.14, alpha) if golden else Color(0.92, 0.49, 0.62, alpha)
	var snout_color := Color(0.99, 0.70, 0.20, alpha) if golden else Color(0.99, 0.56, 0.69, alpha)
	var cheek_color := Color(0.95, 0.55, 0.15, 0.38 * alpha) if golden else Color(0.98, 0.44, 0.57, 0.40 * alpha)
	var dark_color := Color(0.24, 0.12, 0.16, alpha)
	var shadow_color := Color(0.0, 0.0, 0.0, 0.28 * alpha)

	var line_w: float = maxf(1.5, radius * 0.085)

	# Miękki cień pod figurką
	draw_oval(canvas, center + Vector2(radius * 0.06, radius * 0.20), radius * 0.95, radius * 0.82, shadow_color)

	# Uszka (lewe i prawe)
	for side in [-1.0, 1.0]:
		var ear_base := center + Vector2(side * radius * 0.58, -radius * 0.58)
		var ear_tip := center + Vector2(side * radius * 0.92, -radius * 0.95)
		var ear_inner := center + Vector2(side * radius * 0.22, -radius * 0.84)
		var ear_pts := PackedVector2Array([ear_base, ear_tip, ear_inner])
		canvas.draw_colored_polygon(ear_pts, body_color)
		canvas.draw_polyline(PackedVector2Array([ear_base, ear_tip, ear_inner, ear_base]), outline_color, line_w * 0.85, true)

		var inner_center := (ear_base + ear_tip + ear_inner) / 3.0
		canvas.draw_circle(inner_center, radius * 0.14, ear_inner_color)

	# Główna kulista główka/tułów świnki
	canvas.draw_circle(center, radius * 0.88, body_color)
	canvas.draw_arc(center, radius * 0.88, 0.0, TAU, 32, outline_color, line_w, true)

	# Ceramiczny połysk w lewym górnym rogu
	draw_oval(canvas, center + Vector2(-radius * 0.28, -radius * 0.36), radius * 0.30, radius * 0.18, highlight_color)

	# Rumieńce
	draw_oval(canvas, center + Vector2(-radius * 0.50, radius * 0.16), radius * 0.18, radius * 0.12, cheek_color)
	draw_oval(canvas, center + Vector2(radius * 0.50, radius * 0.16), radius * 0.18, radius * 0.12, cheek_color)

	# Oczka z białym błyskiem
	var eye_y := center.y - radius * 0.14
	var eye_dx := radius * 0.32
	var eye_r := maxf(1.5, radius * 0.125)
	for side in [-1.0, 1.0]:
		var eye_pos := Vector2(center.x + side * eye_dx, eye_y)
		canvas.draw_circle(eye_pos, eye_r, dark_color)
		canvas.draw_circle(eye_pos + Vector2(-eye_r * 0.32, -eye_r * 0.32), eye_r * 0.36, Color(1, 1, 1, alpha))

	# Ryjek
	var snout_center := center + Vector2(0.0, radius * 0.24)
	var snout_rx := radius * 0.38
	var snout_ry := radius * 0.26
	draw_oval(canvas, snout_center, snout_rx, snout_ry, snout_color)
	draw_oval_outline(canvas, snout_center, snout_rx, snout_ry, outline_color, line_w * 0.8)

	# Dziurki w ryjku
	var nostril_dx := radius * 0.13
	draw_oval(canvas, snout_center + Vector2(-nostril_dx, 0.0), radius * 0.065, radius * 0.095, dark_color)
	draw_oval(canvas, snout_center + Vector2(nostril_dx, 0.0), radius * 0.065, radius * 0.095, dark_color)


static func draw_die(canvas: CanvasItem, rect: Rect2, value: int, rolling: bool = false) -> void:
	var corner_r: int = int(minf(rect.size.x, rect.size.y) * 0.22)

	# Korpus kostki z wyraźną głębią 3D (dolna ścianka + kremowa góra)
	var body_sb := StyleBoxFlat.new()
	body_sb.bg_color = Color("#FFF7EA") if not rolling else Color("#FFECD0")
	body_sb.border_color = Color("#B88B5A")
	body_sb.border_width_left = 2
	body_sb.border_width_right = 2
	body_sb.border_width_top = 2
	body_sb.border_width_bottom = 7
	body_sb.set_corner_radius_all(corner_r)
	canvas.draw_style_box(body_sb, rect)

	# Subtelny górny blik na kostce
	var shine_rect := Rect2(rect.position + Vector2(rect.size.x * 0.14, 4.0), Vector2(rect.size.x * 0.72, 4.0))
	canvas.draw_rect(shine_rect, Color(1.0, 1.0, 1.0, 0.55))

	var c := rect.get_center() + Vector2(0, -2.0)
	var s := minf(rect.size.x, rect.size.y)
	var offset := s * 0.23
	var pip_r := s * 0.092

	if value < 1 or value > 6:
		canvas.draw_circle(c, pip_r * 1.15, Color("#D8B894"))
		return

	var pip_color := Color("#3A2416")
	if value == 6:
		pip_color = Color("#C93B4B")

	var pips: Array[Vector2] = []
	match value:
		1:
			pips = [Vector2.ZERO]
		2:
			pips = [Vector2(-offset, -offset), Vector2(offset, offset)]
		3:
			pips = [Vector2(-offset, -offset), Vector2.ZERO, Vector2(offset, offset)]
		4:
			pips = [
				Vector2(-offset, -offset), Vector2(offset, -offset),
				Vector2(-offset, offset), Vector2(offset, offset),
			]
		5:
			pips = [
				Vector2(-offset, -offset), Vector2(offset, -offset),
				Vector2.ZERO,
				Vector2(-offset, offset), Vector2(offset, offset),
			]
		6:
			pips = [
				Vector2(-offset, -offset), Vector2(offset, -offset),
				Vector2(-offset, 0.0), Vector2(offset, 0.0),
				Vector2(-offset, offset), Vector2(offset, offset),
			]

	for p in pips:
		# Delikatne wgłębienie każdego oczka
		canvas.draw_circle(c + p + Vector2(0, 1.2), pip_r, Color(1.0, 1.0, 1.0, 0.55))
		canvas.draw_circle(c + p, pip_r, pip_color)
