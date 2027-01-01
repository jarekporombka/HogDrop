# HogDrop - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name UIStyle
extends RefCounted

## Wspólna paleta kolorów i fabryka stylów (StyleBoxFlat) dla HogDrop.

const BG_WARM := Color("#F6EDE0")
const CARD_BG := Color("#FFFBF4")
const CARD_BORDER := Color("#DEC8AC")
const WOOD_DARK := Color("#4A2B18")
const WOOD_MED := Color("#7A4929")
const TEXT_MAIN := Color("#3B2416")
const TEXT_MUTED := Color("#7C5F4B")
const PIG_PINK := Color("#E86A8C")
const PIG_PINK_HOVER := Color("#F07C9B")
const PIG_PINK_PRESSED := Color("#CC5274")
const ACCENT_GREEN := Color("#2D8A56")
const ACCENT_GREEN_HOVER := Color("#36A065")
const ACCENT_RED := Color("#C93B43")
const ACCENT_RED_HOVER := Color("#DE4B53")
const BTN_NEUTRAL := Color("#EFE2D0")
const BTN_NEUTRAL_HOVER := Color("#E6D4BC")
const BTN_NEUTRAL_BORDER := Color("#CDB394")


static func make_panel(bg: Color, border: Color = Color.TRANSPARENT, radius: int = 24, border_w: int = 0, shadow: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	if shadow > 0:
		sb.shadow_color = Color(0.20, 0.11, 0.05, 0.14)
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0, 4)
	return sb


static func style_button(btn: Button, bg: Color, hover: Color, pressed: Color, text_col: Color, radius: int = 20, border_col: Color = Color.TRANSPARENT, border_w: int = 0, font_size: int = 34) -> void:
	var normal_sb := make_panel(bg, border_col, radius, border_w, 3)
	normal_sb.content_margin_left = 20
	normal_sb.content_margin_right = 20
	normal_sb.content_margin_top = 14
	normal_sb.content_margin_bottom = 14

	var hover_sb := make_panel(hover, border_col, radius, border_w, 4)
	hover_sb.content_margin_left = 20
	hover_sb.content_margin_right = 20
	hover_sb.content_margin_top = 14
	hover_sb.content_margin_bottom = 14

	var pressed_sb := make_panel(pressed, border_col, radius, border_w, 1)
	pressed_sb.content_margin_left = 20
	pressed_sb.content_margin_right = 20
	pressed_sb.content_margin_top = 16
	pressed_sb.content_margin_bottom = 12

	var disabled_sb := make_panel(Color("#E8DFD3"), Color("#D6C7B5"), radius, 2, 0)
	disabled_sb.content_margin_left = 20
	disabled_sb.content_margin_right = 20
	disabled_sb.content_margin_top = 14
	disabled_sb.content_margin_bottom = 14

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("disabled", disabled_sb)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_disabled_color", Color("#A89583"))
	btn.add_theme_font_size_override("font_size", font_size)


## Dotykowy przycisk z głębią 3D (wyraźna dolna krawędź i efekt wciśnięcia).
static func style_tactile_button(btn: Button, bg: Color, hover: Color, pressed: Color, text_col: Color, radius: int = 24, font_size: int = 36) -> void:
	var dark_edge := bg.darkened(0.28)
	var light_edge := bg.lightened(0.18)

	var normal_sb := StyleBoxFlat.new()
	normal_sb.bg_color = bg
	normal_sb.border_color = dark_edge
	normal_sb.border_width_left = 3
	normal_sb.border_width_right = 3
	normal_sb.border_width_top = 2
	normal_sb.border_width_bottom = 10
	normal_sb.set_corner_radius_all(radius)
	normal_sb.shadow_color = Color(0.18, 0.09, 0.04, 0.24)
	normal_sb.shadow_size = 7
	normal_sb.shadow_offset = Vector2(0, 5)
	normal_sb.content_margin_left = 20
	normal_sb.content_margin_right = 20
	normal_sb.content_margin_top = 14
	normal_sb.content_margin_bottom = 18

	var hover_sb := normal_sb.duplicate()
	hover_sb.bg_color = hover
	hover_sb.border_color = dark_edge

	var pressed_sb := StyleBoxFlat.new()
	pressed_sb.bg_color = pressed
	pressed_sb.border_color = dark_edge
	pressed_sb.border_width_left = 3
	pressed_sb.border_width_right = 3
	pressed_sb.border_width_top = 4
	pressed_sb.border_width_bottom = 3
	pressed_sb.set_corner_radius_all(radius)
	pressed_sb.shadow_color = Color(0.18, 0.09, 0.04, 0.14)
	pressed_sb.shadow_size = 2
	pressed_sb.shadow_offset = Vector2(0, 2)
	pressed_sb.content_margin_left = 20
	pressed_sb.content_margin_right = 20
	pressed_sb.content_margin_top = 20
	pressed_sb.content_margin_bottom = 12

	var disabled_sb := StyleBoxFlat.new()
	disabled_sb.bg_color = Color("#E5DACE")
	disabled_sb.border_color = Color("#C8B7A4")
	disabled_sb.border_width_left = 2
	disabled_sb.border_width_right = 2
	disabled_sb.border_width_top = 2
	disabled_sb.border_width_bottom = 6
	disabled_sb.set_corner_radius_all(radius)
	disabled_sb.content_margin_left = 20
	disabled_sb.content_margin_right = 20
	disabled_sb.content_margin_top = 14
	disabled_sb.content_margin_bottom = 16

	# Lekki jasny akcent używany tylko gdybyśmy chcieli obwódkę; zachowujemy spójny styl
	var _unused := light_edge

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("disabled", disabled_sb)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_disabled_color", Color("#9E8D7C"))
	btn.add_theme_font_size_override("font_size", font_size)


static func apply_safe_margins(margin_container: MarginContainer, base_top: int = 72, base_bottom: int = 56, base_sides: int = 36) -> void:
	var top_pad := base_top
	var bottom_pad := base_bottom
	var left_pad := base_sides
	var right_pad := base_sides

	# Na urządzeniach mobilnych uwzględnij wycięcie aparatu (notch) i pasek gestów
	if OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		var win_size := DisplayServer.window_get_size()
		if win_size.y > 0 and safe.size.y > 0:
			var scale_y := 1920.0 / float(win_size.y)
			var safe_top := int(round(float(safe.position.y) * scale_y))
			var safe_bottom := int(round(float(win_size.y - (safe.position.y + safe.size.y)) * scale_y))
			top_pad = maxi(base_top, safe_top + 24)
			bottom_pad = maxi(base_bottom, safe_bottom + 24)

	margin_container.add_theme_constant_override("margin_top", top_pad)
	margin_container.add_theme_constant_override("margin_bottom", bottom_pad)
	margin_container.add_theme_constant_override("margin_left", left_pad)
	margin_container.add_theme_constant_override("margin_right", right_pad)
