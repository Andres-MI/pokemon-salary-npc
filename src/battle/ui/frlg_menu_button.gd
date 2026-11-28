class_name FrlgMenuButton
extends Button
## Opción de menú de combate (estilo Rojo Fuego): sin marco, texto oscuro y triángulo de selección con foco o ratón encima.

const INK := Color8(56, 56, 56)
const INK_OFF := Color8(160, 160, 160)
const HOVER_ARROW_W := 10.0

signal highlighted


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	alignment = HORIZONTAL_ALIGNMENT_LEFT
	clip_text = true
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 26.0
	empty.content_margin_right = 4.0
	for n: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(n, empty)
	for n: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		add_theme_color_override(n, INK)
	add_theme_color_override("font_disabled_color", INK_OFF)
	focus_entered.connect(_on_hl)
	focus_exited.connect(queue_redraw)
	mouse_entered.connect(_on_hl)
	mouse_exited.connect(queue_redraw)


func _on_hl() -> void:
	queue_redraw()
	highlighted.emit()


func _draw() -> void:
	if disabled or not (has_focus() or is_hovered()):
		return
	var cy: float = size.y * 0.5
	var h: float = 12.0
	draw_colored_polygon(PackedVector2Array([Vector2(10, cy - h * 0.5), Vector2(10 + HOVER_ARROW_W, cy), Vector2(10, cy + h * 0.5)]), INK)
