# HogDrop - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name RuleIconView
extends Control

## Mini-ilustracja do kart instrukcji (styl ilustrowanych kafelków jak w przewodniku gry).
## Obsługiwane tryby: "pigs", "zones", "six", "rounds", "bust".

const PIG_SINGLE_PATH: String = "res://pictures/pig_token.png"
const PIG_X5_PATH: String = "res://pictures/pig_crate_x5.png"
const PIG_X10_PATH: String = "res://pictures/pig_big_x10.png"

static var _tex_single: Texture2D = null
static var _tex_x5: Texture2D = null
static var _tex_x10: Texture2D = null
static var _loaded: bool = false

@export var icon_mode: String = "pigs":
	set(v):
		icon_mode = v
		queue_redraw()


static func _ensure_textures() -> void:
	if _loaded:
		return
	_loaded = true
	if ResourceLoader.exists(PIG_SINGLE_PATH):
		_tex_single = load(PIG_SINGLE_PATH)
	if ResourceLoader.exists(PIG_X5_PATH):
		_tex_x5 = load(PIG_X5_PATH)
	if ResourceLoader.exists(PIG_X10_PATH):
		_tex_x10 = load(PIG_X10_PATH)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	_ensure_textures()
	var w := size.x
	var h := size.y
	if w < 16.0 or h < 16.0:
		return

	# Ciepłe, zaokrąglone tło płytki (jak na referencyjnym ekranie Anleitung)
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color("#F3E7D3")
	bg_sb.border_color = Color("#DEC8A8")
	bg_sb.set_border_width_all(2)
	bg_sb.set_corner_radius_all(18)
	draw_style_box(bg_sb, Rect2(Vector2.ZERO, size))

	match icon_mode:
		"pigs":
			_draw_pigs_icon(w, h)
		"zones":
			_draw_zones_icon(w, h)
		"zones_strip":
			_draw_zones_strip(w, h)
		"six":
			_draw_six_icon(w, h)
		"rounds":
			_draw_rounds_icon(w, h)
		"bust":
			_draw_bust_icon(w, h)


func _draw_pigs_icon(w: float, h: float) -> void:
	# Big Pig ×10 u góry po lewej, Skrzynka ×5 u góry po prawej, mała świnka na dole
	if _tex_x10 != null:
		draw_texture_rect(_tex_x10, Rect2(w * 0.06, h * 0.06, w * 0.48, h * 0.48), false)
	if _tex_x5 != null:
		draw_texture_rect(_tex_x5, Rect2(w * 0.48, h * 0.10, w * 0.46, h * 0.46), false)
	if _tex_single != null:
		draw_texture_rect(_tex_single, Rect2(w * 0.30, h * 0.54, w * 0.40, h * 0.40), false)


func _draw_zones_icon(w: float, h: float) -> void:
	# 5 kolorowych dołków odpowiadających oczkom 1-5 + mini kostka 3
	var colors := [
		Color("#FAF6EE"),
		Color("#2E9A5B"),
		Color("#F2BE36"),
		Color("#2E78C9"),
		Color("#D9423E"),
	]
	var r := w * 0.105
	var top_y := h * 0.28
	var bot_y := h * 0.68
	var pts := [
		Vector2(w * 0.22, top_y),
		Vector2(w * 0.50, top_y),
		Vector2(w * 0.78, top_y),
		Vector2(w * 0.34, bot_y),
		Vector2(w * 0.66, bot_y),
	]
	for i in range(5):
		draw_circle(pts[i] + Vector2(1.5, 2.5), r, Color(0.18, 0.10, 0.04, 0.25))
		draw_circle(pts[i], r, colors[i])
		draw_arc(pts[i], r, 0.0, TAU, 24, Color("#6D4424"), 2.0, true)
		var font := ThemeDB.fallback_font
		var num := str(i + 1)
		var fsize := int(r * 1.15)
		var ts := font.get_string_size(num, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		var tcol := UIStyle.WOOD_DARK if (i == 0 or i == 2) else Color.WHITE
		draw_string(font, pts[i] + Vector2(-ts.x * 0.5, ts.y * 0.32), num, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, tcol)


func _draw_six_icon(w: float, h: float) -> void:
	# Kostka z 6 po lewej u góry + ciemny otwór chlewika ze słomą + świnka wpadająca
	_draw_mini_die(Rect2(w * 0.10, h * 0.12, w * 0.38, h * 0.38), 6)
	var hole_c := Vector2(w * 0.66, h * 0.64)
	var hole_r := w * 0.24
	draw_circle(hole_c, hole_r + 3.0, Color("#7A4E28"))
	draw_circle(hole_c, hole_r, Color("#4A2B14"))
	# Źdźbła słomy
	var straw := Color("#E2BC64")
	draw_line(hole_c + Vector2(-hole_r * 0.6, hole_r * 0.2), hole_c + Vector2(hole_r * 0.5, -hole_r * 0.3), straw, 2.5, true)
	draw_line(hole_c + Vector2(-hole_r * 0.4, -hole_r * 0.4), hole_c + Vector2(hole_r * 0.6, hole_r * 0.3), straw, 2.5, true)
	if _tex_single != null:
		draw_texture_rect(_tex_single, Rect2(hole_c - Vector2(hole_r * 0.62, hole_r * 0.85), Vector2(hole_r * 1.24, hole_r * 1.24)), false)


func _draw_rounds_icon(w: float, h: float) -> void:
	# Dwie mini kostki u góry (2 rzuty w 1. rundzie) + zielona plakietka "PAS" na dole
	_draw_mini_die(Rect2(w * 0.12, h * 0.12, w * 0.34, h * 0.34), 2)
	_draw_mini_die(Rect2(w * 0.54, h * 0.12, w * 0.34, h * 0.34), 5)

	var pass_rect := Rect2(w * 0.16, h * 0.58, w * 0.68, h * 0.28)
	var sb := StyleBoxFlat.new()
	sb.bg_color = UIStyle.ACCENT_GREEN
	sb.set_corner_radius_all(10)
	draw_style_box(sb, pass_rect)
	var font := ThemeDB.fallback_font
	var fsize := int(h * 0.15)
	var txt := I18n.t("btn_pass")
	var ts := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
	draw_string(font, pass_rect.get_center() + Vector2(-ts.x * 0.5, ts.y * 0.30), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color.WHITE)


func _draw_bust_icon(w: float, h: float) -> void:
	# Czerwony pulsujący pierścień ostrzegawczy + świnka + duży czerwony wykrzyknik
	var c := Vector2(w * 0.50, h * 0.50)
	var r := w * 0.36
	draw_circle(c, r, Color(1.0, 0.22, 0.22, 0.24))
	draw_arc(c, r, 0.0, TAU, 32, Color("#D9383A"), 4.5, true)
	if _tex_single != null:
		draw_texture_rect(_tex_single, Rect2(c - Vector2(r * 0.68, r * 0.68), Vector2(r * 1.36, r * 1.36)), false)
	# Czerwona plakietka "!" w prawym górnym rogu
	var bc := Vector2(w * 0.78, h * 0.24)
	var br := w * 0.14
	draw_circle(bc, br, Color("#D9383A"))
	var font := ThemeDB.fallback_font
	var fsize := int(br * 1.45)
	var ts := font.get_string_size("!", HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
	draw_string(font, bc + Vector2(-ts.x * 0.5, ts.y * 0.32), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color.WHITE)


func _draw_zones_strip(w: float, h: float) -> void:
	# Czytelny pasek wizualny: [kostka 1] -> 1 biały | [kostka 2] -> 2 zielone ... [kostka 5] -> 5 czerwonych
	var zone_colors := [
		Color("#FAF6EE"),
		Color("#2E9A5B"),
		Color("#F2BE36"),
		Color("#2E78C9"),
		Color("#D9423E"),
	]
	var col_w := (w - 16.0) / 5.0
	var die_s := clampf(minf(col_w * 0.34, h * 0.56), 24.0, 44.0)
	var cy := h * 0.5
	var dot_r := clampf(die_s * 0.21, 5.5, 9.0)

	for i in range(5):
		var val := i + 1
		var cell_x := 8.0 + float(i) * col_w

		# Delikatna pionowa kreska rozdzielająca między 1..5
		if i > 0:
			draw_line(Vector2(cell_x, h * 0.18), Vector2(cell_x, h * 0.82), Color("#DEC8A8"), 1.5)

		# Mini kostka 1..5
		var die_x := cell_x + col_w * 0.10
		_draw_mini_die(Rect2(die_x, cy - die_s * 0.5, die_s, die_s), val)

		# Krótka strzałka ->
		var ax1 := die_x + die_s + 5.0
		var ax2 := ax1 + clampf(col_w * 0.10, 8.0, 14.0)
		draw_line(Vector2(ax1, cy), Vector2(ax2, cy), UIStyle.WOOD_MED, 2.2, true)
		draw_line(Vector2(ax2 - 4.0, cy - 3.5), Vector2(ax2, cy), UIStyle.WOOD_MED, 2.2, true)
		draw_line(Vector2(ax2 - 4.0, cy + 3.5), Vector2(ax2, cy), UIStyle.WOOD_MED, 2.2, true)

		# Kolorowe dołki odpowiadające liczbie (1..5 w układzie jak na planszy!)
		var cx := (ax2 + cell_x + col_w - 6.0) * 0.5
		var sp := dot_r * 2.35
		var pts: Array[Vector2] = []
		match val:
			1:
				pts = [Vector2(cx, cy)]
			2:
				pts = [Vector2(cx - sp * 0.45, cy - sp * 0.35), Vector2(cx + sp * 0.45, cy + sp * 0.35)]
			3:
				pts = [Vector2(cx - sp * 0.72, cy + sp * 0.48), Vector2(cx, cy), Vector2(cx + sp * 0.72, cy - sp * 0.48)]
			4:
				pts = [
					Vector2(cx - sp * 0.48, cy - sp * 0.48), Vector2(cx + sp * 0.48, cy - sp * 0.48),
					Vector2(cx - sp * 0.48, cy + sp * 0.48), Vector2(cx + sp * 0.48, cy + sp * 0.48),
				]
			5:
				pts = [
					Vector2(cx - sp * 0.62, cy - sp * 0.55), Vector2(cx + sp * 0.62, cy - sp * 0.55),
					Vector2(cx, cy),
					Vector2(cx - sp * 0.62, cy + sp * 0.55), Vector2(cx + sp * 0.62, cy + sp * 0.55),
				]
		for pt in pts:
			draw_circle(pt + Vector2(1.0, 1.5), dot_r, Color(0.18, 0.10, 0.04, 0.22))
			draw_circle(pt, dot_r, zone_colors[i])
			draw_arc(pt, dot_r, 0.0, TAU, 18, Color("#6D4424"), 1.6, true)


func _draw_mini_die(rect: Rect2, value: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#FFF9EE")
	sb.border_color = Color("#B58E63")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	draw_style_box(sb, rect)

	var r := rect.size.x * 0.095
	var c := rect.get_center()
	var o := rect.size.x * 0.24
	var pips: Array[Vector2] = []
	match value:
		1:
			pips = [c]
		2:
			pips = [c + Vector2(-o, -o), c + Vector2(o, o)]
		3:
			pips = [c + Vector2(-o, -o), c, c + Vector2(o, o)]
		4:
			pips = [c + Vector2(-o, -o), c + Vector2(o, -o), c + Vector2(-o, o), c + Vector2(o, o)]
		5:
			pips = [c, c + Vector2(-o, -o), c + Vector2(o, -o), c + Vector2(-o, o), c + Vector2(o, o)]
		6:
			pips = [
				c + Vector2(-o, -o), c + Vector2(o, -o),
				c + Vector2(-o, 0), c + Vector2(o, 0),
				c + Vector2(-o, o), c + Vector2(o, o),
			]
	for p in pips:
		draw_circle(p, r, Color("#B9353C") if value == 6 else UIStyle.WOOD_DARK)
