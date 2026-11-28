class_name FrlgHpBar
extends HpBar
## Barra de PS al estilo Rojo Fuego: etiqueta "HP" oficial + marco + relleno de 48 px (verde/amarillo/rojo).
## Colores de healthbar.pal de pret/pokefirered. Dibujo en px de origen (x UITheme.S).

const LABEL := preload("res://assets/ripped/frlg/battle/hpbar_label.png")
const BAR_PX := 48
const LABEL_W := 16
const H := 7
const W := LABEL_W + 1 + BAR_PX + 1
const BORDER := Color8(82, 106, 90)
const LINE := Color8(255, 255, 255)
const EMPTY_TOP := Color8(74, 65, 90)
const EMPTY := Color8(82, 106, 90)
const GREEN := [Color8(90, 213, 131), Color8(115, 255, 172)]  # [fila superior, filas inferiores]
const YELLOW := [Color8(205, 172, 8), Color8(255, 230, 57)]
const RED := [Color8(172, 65, 74), Color8(255, 90, 57)]

var show_label: bool = true:
	set(v):
		show_label = v
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(W, H) * UITheme.S
	size = custom_minimum_size


## Relleno en px de origen (0..48): floor, y al menos 1 si queda algo de PS (como el juego).
static func fill_px(hp: float, max_value: int) -> int:
	if hp <= 0.0:
		return 0
	var px: int = floori(BAR_PX * clampf(hp / float(maxi(1, max_value)), 0.0, 1.0))
	return maxi(px, 1)


static func fill_colors(ratio: float) -> Array:
	if ratio > 0.5:
		return GREEN
	if ratio > 0.2:
		return YELLOW
	return RED


func _draw() -> void:
	var z: float = float(UITheme.S)
	if show_label:
		draw_texture_rect(LABEL, Rect2(0, 0, LABEL_W * z, H * z), false)
	var x0: float = LABEL_W * z
	draw_rect(Rect2(x0, 0, (BAR_PX + 2) * z, z), BORDER)
	draw_rect(Rect2(x0, (H - 1) * z, (BAR_PX + 2) * z, z), BORDER)
	draw_rect(Rect2(x0, z, (BAR_PX + 2) * z, z), LINE)
	draw_rect(Rect2(x0, (H - 2) * z, (BAR_PX + 2) * z, z), LINE)
	draw_rect(Rect2(x0 + z, 2 * z, BAR_PX * z, z), EMPTY_TOP)
	draw_rect(Rect2(x0 + z, 3 * z, BAR_PX * z, 2 * z), EMPTY)
	var ratio: float = clampf(shown / float(max_hp), 0.0, 1.0)
	var w: float = float(fill_px(shown, max_hp))
	if w > 0.0:
		var c: Array = fill_colors(ratio)
		draw_rect(Rect2(x0 + z, 2 * z, w * z, z), c[0])
		draw_rect(Rect2(x0 + z, 3 * z, w * z, 2 * z), c[1])
