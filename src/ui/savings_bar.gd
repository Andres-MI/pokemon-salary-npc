class_name SavingsBar
extends VBoxContainer
## Barra de ahorro del menu de pausa: meta activa ("Almazara: 1200 / 3000") o, tras firmar, proximo
## alquiler y deuda. La logica es `describe` (pura); el nodo solo la pinta.

var label: Label
var bar: ProgressBar
var extra: Label


## {text, ratio 0..1, extra} del estado actual. goal = Economy.active_goal; sin meta ni contrato: text vacio.
static func describe(p: PlayerState, goal: Dictionary, cfg_cal: Dictionary) -> Dictionary:
	if not goal.is_empty():
		var target: int = maxi(1, int(goal["target"]))
		return {"text": UIKit.text("ui_meta_" + String(goal["id"]), {"money": int(goal["current"]), "price": int(goal["target"])}),
			"ratio": clampf(float(goal["current"]) / float(target), 0.0, 1.0), "extra": ""}
	if p.rent != null:
		var days: int = p.rent.days_until_due(p.calendar.day_index)
		var extra: String = UIKit.text("ui_deuda", {"debt": p.rent.debt}) if p.rent.debt > 0 else ""
		return {"text": UIKit.text("ui_proximo_alquiler", {"n": days, "amount": p.rent.weekly}),
			"ratio": clampf(1.0 - float(days) / float(maxi(1, p.rent.period_days)), 0.0, 1.0), "extra": extra}
	return {"text": UIKit.text("ui_sin_meta"), "ratio": 0.0, "extra": ""}


func _init() -> void:
	label = UIKit.label("", UITheme.FONT_SMALL, UITheme.TEXT, true)
	add_child(label)
	bar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 8 * UITheme.S)
	bar.min_value = 0.0
	bar.max_value = 1.0
	bar.step = 0.001
	bar.show_percentage = false
	add_child(bar)
	extra = UIKit.label("", UITheme.FONT_SMALL, Color(1.0, 0.45, 0.4), true)
	add_child(extra)


func refresh() -> void:
	var d: Dictionary = describe(GameState.player, GameState.active_goal(), GameState.calendar_cfg())
	label.text = String(d["text"])
	bar.value = float(d["ratio"])
	extra.text = String(d["extra"])
	extra.visible = String(d["extra"]) != ""
