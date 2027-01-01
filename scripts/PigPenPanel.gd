# HogDrop - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name PigPenPanel
extends PanelContainer

## Mała drewniana zagroda z płotkiem i słomką na dnie dla złotych paczek ×5.


func _ready() -> void:
	var empty_sb := StyleBoxEmpty.new()
	add_theme_stylebox_override("panel", empty_sb)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if r.size.x <= 12.0 or r.size.y <= 12.0:
		return

	# Ciepła wyściółka ze słomy w zagrodzie
	var floor_sb := StyleBoxFlat.new()
	floor_sb.bg_color = Color("#F5E7C6")
	floor_sb.set_corner_radius_all(12)
	draw_style_box(floor_sb, Rect2(r.position + Vector2(4, 4), r.size - Vector2(8, 8)))

	# Delikatne źdźbła siana w tle zagrody
	var straw_col := Color("#D6B162", 0.45)
	var straw_count := maxi(5, int(r.size.x / 46.0))
	for i in range(straw_count):
		var sx := 14.0 + float(i) * (r.size.x - 28.0) / float(maxi(1, straw_count - 1))
		var sy := r.size.y * (0.28 if i % 2 == 0 else 0.72)
		draw_line(Vector2(sx - 10.0, sy - 3.0), Vector2(sx + 10.0, sy + 4.0), straw_col, 2.2, true)

	# Drewniane żerdzie płotka (góra, dół, boki)
	var rail_dark := Color("#7D4D26")
	var rail_light := Color("#B8804E")
	# Górna i dolna belka
	draw_rect(Rect2(6, 2, r.size.x - 12, 6), rail_dark)
	draw_rect(Rect2(6, 2, r.size.x - 12, 2.5), rail_light)
	draw_rect(Rect2(6, r.size.y - 8, r.size.x - 12, 6), rail_dark)
	draw_rect(Rect2(6, r.size.y - 8, r.size.x - 12, 2.5), rail_light)
	# Lewa i prawa belka
	draw_rect(Rect2(2, 6, 6, r.size.y - 12), rail_dark)
	draw_rect(Rect2(2, 6, 2.5, r.size.y - 12), rail_light)
	draw_rect(Rect2(r.size.x - 8, 6, 6, r.size.y - 12), rail_dark)
	draw_rect(Rect2(r.size.x - 8, 6, 2.5, r.size.y - 12), rail_light)

	# 4 drewniane słupki narożne zagrody
	var post_size := Vector2(11, 11)
	var posts := [
		Vector2(0, 0),
		Vector2(r.size.x - post_size.x, 0),
		Vector2(0, r.size.y - post_size.y),
		Vector2(r.size.x - post_size.x, r.size.y - post_size.y),
	]
	for p in posts:
		draw_rect(Rect2(p + Vector2(1, 1.5), post_size), Color(0.18, 0.09, 0.03, 0.30))
		draw_rect(Rect2(p, post_size), Color("#6B3E1D"))
		draw_rect(Rect2(p + Vector2(1.5, 1.5), post_size - Vector2(4, 4)), Color("#A97142"))
