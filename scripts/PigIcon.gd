# HogDrop - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name PigIcon
extends Control

## Kontrolka rysująca świnkę: pojedynczą (×1), skrzynkę (×5) lub Big Pig (×10).

const SINGLE_TEX_PATH: String = "res://pictures/pig_token.png"
const PACK_TEX_PATH: String = "res://pictures/pig_crate_x5.png"
const BIG_TEX_PATH: String = "res://pictures/pig_big_x10.png"

static var _single_tex: Texture2D = null
static var _pack_tex: Texture2D = null
static var _big_tex: Texture2D = null
static var _textures_loaded: bool = false

@export var pig_alpha: float = 1.0:
	set(value):
		pig_alpha = value
		queue_redraw()

@export var badge_text: String = "":
	set(value):
		badge_text = value
		queue_redraw()


static func _ensure_textures() -> void:
	if _textures_loaded:
		return
	_textures_loaded = true
	if ResourceLoader.exists(SINGLE_TEX_PATH):
		_single_tex = load(SINGLE_TEX_PATH)
	if ResourceLoader.exists(PACK_TEX_PATH):
		_pack_tex = load(PACK_TEX_PATH)
	if ResourceLoader.exists(BIG_TEX_PATH):
		_big_tex = load(BIG_TEX_PATH)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	_ensure_textures()
	var tex: Texture2D = _single_tex
	if badge_text == "×10":
		tex = _big_tex
	elif not badge_text.is_empty():
		tex = _pack_tex

	var s := minf(size.x, size.y)
	if s <= 2.0:
		return

	if tex != null:
		var draw_size := Vector2(s, s)
		var pos := (size - draw_size) * 0.5
		draw_texture_rect(tex, Rect2(pos, draw_size), false, Color(1.0, 1.0, 1.0, pig_alpha))
	else:
		# Awaryjny fallback proceduralny
		var c := size * 0.5
		PigDrawer.draw_pig(self, c, s * 0.42, pig_alpha, false)
