class_name GymReport
extends Overlay
## Pantallas de la jornada del gimnasio: "Resumen de ayudantes" (una linea por combate simulado, al abrir) e "Informe del dia"
## (retadores, ingresos, resultados, reputacion, medallas, visita del Elegido). Textos de gym_es.json (ui_gym_*).

signal finished()

const BAD := Color(1.0, 0.45, 0.4)
const GOOD := Color(0.55, 0.95, 0.55)


## Lineas [{text, color}] del informe de GymDay.report (puro respecto a los nodos).
static func report_lines(report: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var arrived: int = int(report.get("arrived", 0))
	var reached: int = arrived - int(report.get("helper_wins", 0))
	out.append({"text": UIKit.text("ui_gym_informe_retadores", {"count": arrived, "reached": reached}), "color": UITheme.TEXT})
	if int(report.get("fled", 0)) > 0:
		out.append({"text": UIKit.text("ui_gym_informe_goteras", {"count": int(report["fled"])}), "color": BAD})
	out.append({"text": UIKit.text("ui_gym_informe_resultados", {"helper_wins": int(report.get("helper_wins", 0)),
		"leader_wins": int(report.get("leader_wins", 0))}), "color": UITheme.TEXT})
	out.append({"text": UIKit.text("ui_gym_informe_ingresos", {"fees": int(report.get("fees", 0)), "sponsor": int(report.get("sponsor", 0)),
		"total": int(report.get("income", 0))}), "color": GOOD})
	var rep: int = int(report.get("rep", 0))
	out.append({"text": UIKit.text("ui_gym_informe_rep", {"rep": "%+d" % rep}), "color": GOOD if rep >= 0 else BAD})
	if int(report.get("badges", 0)) > 0:
		out.append({"text": UIKit.text("ui_gym_informe_medallas", {"count": int(report["badges"])}), "color": BAD})
	for mc_row: Dictionary in report.get("mc", []):
		var won: bool = bool(mc_row.get("won", false))
		out.append({"text": UIKit.text("ui_gym_informe_elegido", {"result": UIKit.text("ui_gym_informe_resultado_gana" if won else "ui_gym_informe_resultado_pierde")}),
			"color": UITheme.FOCUS})
	return out


## Una linea del historial de 14 dias.
static func history_line(report: Dictionary) -> String:
	return UIKit.text("ui_gym_informe_historial_dia", {"day": int(report.get("day", 0)) + 1, "income": int(report.get("income", 0)),
		"rep": "%+d" % int(report.get("rep", 0)), "arrived": int(report.get("arrived", 0))})


func _frame(title: String) -> VBoxContainer:
	cancelable = true
	cancelled.connect(func() -> void: finished.emit())
	var t: Label = UIKit.label(title, UITheme.FONT_TITLE, UITheme.FOCUS)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var sl: Array = UIKit.scroll_list()
	box.add_child(sl[0])
	return sl[1]


func _focus() -> void:
	if is_inside_tree():
		UIKit.focus_first(root)


func _close_button(text: String) -> void:
	box.add_child(UIKit.button(text, func() -> void: finished.emit()))
	_focus.call_deferred()


## Resumen de ayudantes: lo simulado al abrir la jornada.
func show_summary(d: GymDay) -> void:
	var list: VBoxContainer = _frame(UIKit.text("ui_gym_resumen_titulo"))
	var lines: Array[Dictionary] = d.sim_lines(DataDB.data, GameState.player.gym)
	if lines.is_empty():
		list.add_child(UIKit.label(UIKit.text("ui_gym_resumen_vacio"), UITheme.FONT_SIZE, UITheme.TEXT_DIM, true))
	for ln: Dictionary in lines:
		var key: String = String(ln["key"])
		var col: Color = GOOD if key == "ui_gym_resumen_defendio" else (BAD if key == "ui_gym_resumen_paso" else UITheme.FOCUS)
		list.add_child(UIKit.label(UIKit.text(key, ln["vars"]), UITheme.FONT_SIZE, col, true))
	_close_button(UIKit.text("ui_gym_resumen_continuar"))


## Informe del dia (el de GymDay.report / gym.history).
func show_report(report: Dictionary) -> void:
	var list: VBoxContainer = _frame(UIKit.text("ui_gym_informe_titulo", {"day": int(report.get("day", 0)) + 1}))
	for ln: Dictionary in report_lines(report):
		list.add_child(UIKit.label(String(ln["text"]), UITheme.FONT_SIZE, ln["color"], true))
	var p: PlayerState = GameState.player
	list.add_child(UIKit.label(UIKit.text("ui_gym_informe_gastos", {"expense": GymEconomy.weekly_expense(p, DataDB.data)}), UITheme.FONT_SMALL, UITheme.TEXT_DIM, true))
	_close_button(UIKit.text("ui_gym_informe_cerrar"))
