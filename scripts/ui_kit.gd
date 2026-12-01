class_name UIKit
extends RefCounted

## Funcions compartides per crear la interfície neon dels menús.

static var font_title: Font = null
static var font_ui: Font = null

const CYAN := Color(0.18, 0.94, 1.00)
const MAGENTA := Color(1.00, 0.22, 0.70)
const DIM := Color(0.48, 0.72, 0.85, 0.75)


static func _ensure_fonts() -> void:
	if font_title == null:
		font_title = load("res://assets/fonts/Orbitron.ttf")
	if font_ui == null:
		font_ui = load("res://assets/fonts/Rajdhani-SemiBold.ttf")


static func make_label(text: String, size: int = 18, color: Color = CYAN, title: bool = false) -> Label:
	_ensure_fonts()
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font_title if title else font_ui)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_outline_color", Color(0.0, 0.01, 0.03, 0.9))
	return l


static func make_button(text: String, color: Color = CYAN) -> Button:
	_ensure_fonts()
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 52)
	b.add_theme_font_override("font", font_title)
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", color)
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1, 1, 1))

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.015, 0.045, 0.075, 0.95)
	normal.border_color = Color(color.r, color.g, color.b, 0.85)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(4)
	normal.content_margin_left = 16
	normal.content_margin_right = 16
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(color.r * 0.18, color.g * 0.18, color.b * 0.22, 0.98)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(color.r * 0.35, color.g * 0.35, color.b * 0.40, 1.0)

	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	return b


static func make_input(placeholder: String, max_chars: int = 32) -> LineEdit:
	_ensure_fonts()
	var e := LineEdit.new()
	e.placeholder_text = placeholder
	e.max_length = max_chars
	e.custom_minimum_size = Vector2(320, 44)
	e.add_theme_font_override("font", font_ui)
	e.add_theme_font_size_override("font_size", 20)
	e.add_theme_color_override("font_color", CYAN)
	e.add_theme_color_override("font_placeholder_color", Color(0.35, 0.50, 0.62, 0.8))

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.01, 0.03, 0.055, 0.95)
	sb.border_color = Color(CYAN.r, CYAN.g, CYAN.b, 0.45)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	e.add_theme_stylebox_override("normal", sb)
	return e


static func make_panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.008, 0.020, 0.038, 0.90)
	sb.border_color = Color(CYAN.r, CYAN.g, CYAN.b, 0.30)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 28
	sb.content_margin_bottom = 28
	p.add_theme_stylebox_override("panel", sb)
	return p


static func color_chip(color: Color, size: int = 14) -> ColorRect:
	var r := ColorRect.new()
	r.custom_minimum_size = Vector2(size, size)
	r.color = color
	return r
