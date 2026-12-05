class_name DayTint
extends CanvasModulate
## Tinte por franja del dia (solo canvas 0: el dialogo y los menus, en CanvasLayer, no se tiñen).
## Exteriores a fuerza completa; interiores a `indoor_tint_strength` (data/balance/calendar.json).

var _tween: Tween = null


## Color multiplicativo de la franja `slot_id` (pura). Sin dato: blanco.
static func color_for(cfg_cal: Dictionary, slot_id: StringName, outdoor: bool) -> Color:
	var t: Array = cfg_cal.get("tint", {}).get(String(slot_id), [1, 1, 1])
	var c := Color(float(t[0]), float(t[1]), float(t[2]))
	if outdoor:
		return c
	return Color.WHITE.lerp(c, float(cfg_cal.get("indoor_tint_strength", 0.25)))


## Aplica el tinte. instant = al cargar un mapa; si no, tween de `tint_tween_s`.
func apply(cfg_cal: Dictionary, slot_id: StringName, outdoor: bool, instant: bool) -> void:
	var target: Color = color_for(cfg_cal, slot_id, outdoor)
	if _tween != null:
		_tween.kill()
		_tween = null
	var secs: float = float(cfg_cal.get("tint_tween_s", 1.0))
	if instant or secs <= 0.0 or not is_inside_tree():
		color = target
		return
	_tween = create_tween()
	_tween.tween_property(self, "color", target, secs)
