class_name DaySummary
extends Control
## Resumen del dia al dormir: ingresos y gastos del Ledger por concepto, balance y alquiler.
## `await show_summary(summary)` con el resumen de GameState.sleep(). En auto_mode (tests) no espera.

signal closed()


## Lineas [{label, amount}] del libro: ingresos (>0) primero, gastos (<0) despues; orden estable por concepto.
static func lines(totals: Dictionary, reasons: Dictionary) -> Dictionary:
	var income: Array[Dictionary] = []
	var expense: Array[Dictionary] = []
	var keys: Array = totals.keys()
	keys.sort()
	for k: Variant in keys:
		var amount: int = int(totals[k])
		var row: Dictionary = {"label": String(reasons.get(String(k), String(k))), "amount": amount}
		if amount > 0:
			income.append(row)
		elif amount < 0:
			expense.append(row)
	return {"income": income, "expense": expense}


## Noticias del dia del resumen al dormir: titular del Elegido si hoy hay novedad (nuevo ciclo, medalla,
## Hesperia, Liga, coronacion) y aviso de visita perdida. Textos de data/dialogue. [] si no hay nada.
static func news_lines(summary: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var db: GameData = UIKit.db()
	var to_day: int = int(summary.get("to_day", 0))
	var s: McState = GameState.player.mc
	var heads: Array[Dictionary] = McNews.headlines(s, db, to_day, db.world_text(), 1)
	if not heads.is_empty() and int(heads[0]["day"]) == to_day:
		out.append(McNews.capitalize(UIKit.text(String(heads[0]["id"]), heads[0]["vars"])))
	for ev: Dictionary in summary.get("mc", []):
		if ev.get("kind", &"") == &"missed":
			var info: Dictionary = ElegidoSchedule.parse_visit_id(String(ev.get("visit_id", "")))
			if not info.is_empty():
				var kind: String = ElegidoSchedule.visit_kind_at(db.elegidos_schedule(), String(info["place"]), int(info["cday"]))
				var w: Dictionary = McSimulation.who(s, db, int(info["cycle"]), kind)
				out.append(UIKit.text("ui_mc_resumen_perdida", {"name": String(w.get("name", ""))}))
	return out


func show_summary(summary: Dictionary) -> void:
	if Dialogs.auto_mode:
		return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = UITheme.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6 * UITheme.S)
	add_child(box)
	var t: Label = UIKit.label(UIKit.text("ui_resumen_titulo"), UITheme.FONT_SIZE, UITheme.FOCUS)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var d: Label = UIKit.label("%s -> %s" % [summary.get("from_text", ""), summary.get("to_text", "")], UITheme.FONT_SIZE, UITheme.TEXT)
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(d)
	var ledger: Dictionary = summary.get("ledger", {})
	var sl: Array = UIKit.scroll_list()
	box.add_child(sl[0])
	var list: VBoxContainer = sl[1]
	var parts: Dictionary = lines(ledger.get("totals", {}), UIKit.db().dialogue(&"ui_es").get("ledger_reasons", {}))
	if (parts["income"] as Array).is_empty() and (parts["expense"] as Array).is_empty():
		list.add_child(UIKit.label(UIKit.text("ui_sin_movimientos"), UITheme.FONT_SIZE, UITheme.TEXT_DIM, true))
	for sec: Array in [["ui_ingresos", "income"], ["ui_gastos", "expense"]]:
		var rows: Array = parts[sec[1]]
		if rows.is_empty():
			continue
		list.add_child(UIKit.label(UIKit.text(String(sec[0])), UITheme.FONT_SMALL, UITheme.FOCUS))
		for r: Dictionary in rows:
			list.add_child(_row(String(r["label"]), int(r["amount"])))
	for e: Dictionary in summary.get("rent", []):
		if not bool(e.get("paid", true)):
			var debt: int = GameState.player.rent.debt if GameState.player.rent != null else int(e.get("amount", 0))
			list.add_child(UIKit.label(UIKit.text("ui_alquiler_impagado", {"debt": debt}), UITheme.FONT_SMALL, Color(1.0, 0.45, 0.4), true))
	var news: Array[String] = news_lines(summary)
	if not news.is_empty():
		list.add_child(UIKit.label(UIKit.text("ui_mc_resumen_titulo"), UITheme.FONT_SMALL, UITheme.FOCUS))
		for ln: String in news:
			list.add_child(UIKit.label(ln, UITheme.FONT_SMALL, UITheme.TEXT, true))
	box.add_child(HSeparator.new())
	box.add_child(_row(UIKit.text("ui_balance"), int(ledger.get("net", 0)), true))
	box.add_child(UIKit.button(UIKit.text("ui_continuar"), func() -> void: closed.emit(), Vector2(0, 28 * UITheme.S)))
	UIKit.focus_first.call_deferred(box)
	await closed
	queue_free()


func _row(label: String, amount: int, big: bool = false) -> HBoxContainer:
	var h := HBoxContainer.new()
	var size: int = UITheme.FONT_TITLE if big else UITheme.FONT_SMALL
	var l: Label = UIKit.label(label, size, UITheme.TEXT)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	h.add_child(UIKit.label("%+d ₽" % amount, size, Color(1.0, 0.45, 0.4) if amount < 0 else Color(0.55, 0.95, 0.55)))
	return h
