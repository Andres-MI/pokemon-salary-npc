class_name UITheme
extends RefCounted
## Theme global (project setting gui/theme/custom = src/ui/theme.tres, generado con tools/make_theme.gd):
## fuentes legibles a 512x384 (S = factor respecto al 256x192 original) y botones con foco visible.

const BG := Color(0.09, 0.11, 0.18)
const PANEL := Color(0.14, 0.17, 0.27)
const BTN := Color(0.20, 0.30, 0.50)
const BTN_HOVER := Color(0.27, 0.40, 0.64)
const BTN_PRESSED := Color(0.36, 0.52, 0.80)
const BTN_DISABLED := Color(0.17, 0.19, 0.25)
const BORDER := Color(0.55, 0.65, 0.85)
const FOCUS := Color(1.0, 0.86, 0.2)
const TEXT := Color(0.96, 0.97, 1.0)
const TEXT_DIM := Color(0.60, 0.64, 0.74)
const S := 2
const FONT_SIZE := 10 * S
const FONT_SMALL := 8 * S
const FONT_TITLE := 12 * S
const FONT_BIG := 28 * S


static func _box(color: Color, border: Color, border_w: int, margin: int = 4 * S) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(2 * S)
	s.content_margin_left = margin
	s.content_margin_right = margin
	s.content_margin_top = 2 * S
	s.content_margin_bottom = 2 * S
	return s


static func build() -> Theme:
	var t := Theme.new()
	t.default_font = load("res://assets/fonts/PixelifySans.ttf") as Font
	t.default_font_size = FONT_SIZE
	t.set_font_size("font_size", "Label", FONT_SIZE)
	t.set_color("font_color", "Label", TEXT)
	t.set_font_size("font_size", "Button", FONT_SIZE)
	for c: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(c, "Button", TEXT)
	t.set_color("font_disabled_color", "Button", TEXT_DIM)
	t.set_stylebox("normal", "Button", _box(BTN, BORDER, S))
	t.set_stylebox("hover", "Button", _box(BTN_HOVER, BORDER, S))
	t.set_stylebox("pressed", "Button", _box(BTN_PRESSED, FOCUS, S))
	t.set_stylebox("hover_pressed", "Button", _box(BTN_PRESSED, FOCUS, S))
	t.set_stylebox("disabled", "Button", _box(BTN_DISABLED, BTN_DISABLED, S))
	var focus: StyleBoxFlat = _box(Color(0, 0, 0, 0), FOCUS, 2 * S)
	t.set_stylebox("focus", "Button", focus)
	t.set_constant("h_separation", "Button", 4 * S)
	t.set_stylebox("panel", "Panel", _box(PANEL, BORDER, S))
	t.set_stylebox("panel", "PanelContainer", _box(PANEL, BORDER, S))
	t.set_constant("separation", "VBoxContainer", 3 * S)
	t.set_constant("separation", "HBoxContainer", 3 * S)
	t.set_constant("h_separation", "GridContainer", 3 * S)
	t.set_constant("v_separation", "GridContainer", 3 * S)
	# Barras de scroll finas.
	var grab: StyleBoxFlat = _box(BORDER, BORDER, 0, 0)
	var track: StyleBoxFlat = _box(Color(0, 0, 0, 0.3), Color(0, 0, 0, 0), 0, 0)
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", grab)
	t.set_stylebox("grabber_pressed", "VScrollBar", grab)
	t.set_stylebox("scroll", "VScrollBar", track)
	return t
