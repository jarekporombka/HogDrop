# HogDrop - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name GearIcon
extends Control

## Proceduralnie rysowana ikona koła zębatego (ustawienia).

@export var icon_color: Color = Color("#4A2B18"):
	set(v):
		icon_color = v
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.36
	if r <= 2.0:
		return

	# 8 ząbków koła zębatego
	var teeth := 8
	var tooth_len := r * 0.38
	var tooth_w := r * 0.32
	for i in range(teeth):
		var a := TAU * float(i) / float(teeth)
		var dir := Vector2(cos(a), sin(a))
		var perp := Vector2(-dir.y, dir.x)
		var p1 := c + dir * (r * 0.72) - perp * (tooth_w * 0.5)
		var p2 := c + dir * (r + tooth_len) - perp * (tooth_w * 0.38)
		var p3 := c + dir * (r + tooth_len) + perp * (tooth_w * 0.38)
		var p4 := c + dir * (r * 0.72) + perp * (tooth_w * 0.5)
		draw_colored_polygon(PackedVector2Array([p1, p2, p3, p4]), icon_color)

	# Pierścień główny i otwór w środku
	draw_arc(c, r * 0.68, 0.0, TAU, 32, icon_color, r * 0.44, true)
