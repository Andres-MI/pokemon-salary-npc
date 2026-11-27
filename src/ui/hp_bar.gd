class_name HpBar
extends Control
## Barra de PS animada: verde > 50%, amarillo > 20%, rojo.

signal value_changed(hp: int)

var max_hp: int = 1
var shown: float = 1.0:
	set(v):
		shown = v
		queue_redraw()
		value_changed.emit(roundi(v))


func _init() -> void:
	custom_minimum_size = Vector2(0, 6 * UITheme.S)


func set_instant(hp: int, max_value: int) -> void:
	max_hp = maxi(1, max_value)
	shown = float(hp)


## Anima de hp_before a hp_after. duration <= 0: sin animacion. Usar con await.
func animate(hp_before: int, hp_after: int, max_value: int, duration: float) -> void:
	max_hp = maxi(1, max_value)
	shown = float(hp_before)
	if duration <= 0.0 or not is_inside_tree() or hp_before == hp_after:
		shown = float(hp_after)
		return
	var tw: Tween = create_tween()
	tw.tween_property(self, "shown", float(hp_after), duration)
	await tw.finished


static func color_for(ratio: float) -> Color:
	if ratio > 0.5:
		return Color(0.25, 0.8, 0.3)
	if ratio > 0.2:
		return Color(0.95, 0.8, 0.15)
	return Color(0.9, 0.2, 0.2)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.05, 0.08))
	var ratio: float = clampf(shown / float(max_hp), 0.0, 1.0)
	var m: float = float(UITheme.S)
	var w: float = floorf((size.x - 2.0 * m) * ratio)
	if shown > 0.0:
		w = maxf(w, m)
	draw_rect(Rect2(m, m, w, size.y - 2.0 * m), color_for(ratio))
