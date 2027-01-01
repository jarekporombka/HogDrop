# HogDrop - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name FarmBackground
extends Control

## Klasyczne, ciepłe tło zagrody i drewnianego stołu (bez płaskich jednolitych kolorów).
## Tryb "menu": łagodne wzgórza pastwiska + drewniany płotek zagrody.
## Tryb "game": ciepły drewniany blat + przytulne obrzeże zagrody z subtelną fakturą.

const GAME_BG_PATH: String = "res://pictures/background_game.jpg"
const MENU_BG_PATH: String = "res://pictures/background_menu.jpg"

@export var style_mode: String = "game":
	set(v):
		style_mode = v
		queue_redraw()

var _game_bg_tex: Texture2D = null
var _menu_bg_tex: Texture2D = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(GAME_BG_PATH):
		_game_bg_tex = load(GAME_BG_PATH)
	if ResourceLoader.exists(MENU_BG_PATH):
		_menu_bg_tex = load(MENU_BG_PATH)


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 10.0 or h <= 10.0:
		return

	if style_mode == "menu":
		_draw_menu_farmyard(w, h)
	else:
		_draw_game_tabletop(w, h)


func _draw_menu_farmyard(w: float, h: float) -> void:
	if _menu_bg_tex != null:
		var tw := float(_menu_bg_tex.get_width())
		var th := float(_menu_bg_tex.get_height())
		var scale_f := maxf(w / tw, h / th)
		var draw_size := Vector2(tw * scale_f, th * scale_f)
		var draw_pos := (Vector2(w, h) - draw_size) * 0.5
		draw_texture_rect(_menu_bg_tex, Rect2(draw_pos, draw_size), false)
		return

	draw_rect(Rect2(0, 0, w, h), Color("#EADBC4"))


func _draw_game_tabletop(w: float, h: float) -> void:
	if _game_bg_tex != null:
		# Aspect-cover (bez rozciągania zarówno w pionie, jak i w poziomie!)
		var tw := float(_game_bg_tex.get_width())
		var th := float(_game_bg_tex.get_height())
		var scale_f := maxf(w / tw, h / th)
		var draw_size := Vector2(tw * scale_f, th * scale_f)
		var draw_pos := (Vector2(w, h) - draw_size) * 0.5
		draw_texture_rect(_game_bg_tex, Rect2(draw_pos, draw_size), false)
	else:
		draw_rect(Rect2(0, 0, w, h), Color("#DECBB0"))

	# Miękka winieta przy brzegach ekranu
	var edge := 40.0
	draw_rect(Rect2(0, 0, edge, h), Color(0.22, 0.12, 0.05, 0.06))
	draw_rect(Rect2(w - edge, 0, edge, h), Color(0.22, 0.12, 0.05, 0.06))
	draw_rect(Rect2(0, h - edge, w, edge), Color(0.22, 0.12, 0.05, 0.08))
