class_name McBoard
extends Overlay
## Tablon Pokenews: pestanas Actual (Elegido de hoy, proxima visita, ultima noticia) e Historial (por ciclo).
## Se abre desde el Centro (objeto del mapa) y desde la pausa. Los textos son de data/dialogue (ui_mc_*, ui_pokenews_*).

signal closed()

var _body: Label
var _tab_buttons: Array[Button] = []
var _tab: int = 0


# ---------------------------------------------------------------- textos (puros respecto a los nodos)

static func _db() -> GameData:
	return DataDB.data


static func _vars() -> Dictionary:
	return McNews.vars_for(GameState.mc_info(), _db())


## "Elegido: 3 medallas - dia 7/21" o la variante de campeon.
static func status_line() -> String:
	var info: Dictionary = GameState.mc_info()
	var id: String = "ui_pausa_campeon" if info["phase"] == &"crowned" else "ui_pausa_elegido"
	return UIKit.text(id, McNews.vars_for(info, _db()))


static func place_name(place: String) -> String:
	return UIKit.text("ui_mc_lugar_" + place)


static func actual_text() -> String:
	var db: GameData = _db()
	var s: McState = GameState.player.mc
	var day: int = GameState.player.calendar.day_index
	var lines: PackedStringArray = [UIKit.text("ui_pokenews_actual", _vars())]
	var nv: Dictionary = McNews.next_visit(s, db, day, GameState.player.calendar.slot_id(GameState.calendar_cfg()))
	if nv.is_empty():
		lines.append(UIKit.text("ui_mc_proxima_ninguna"))
	else:
		lines.append(UIKit.text("ui_mc_proxima", {"place": place_name(String(nv["place"])), "day": int(nv["cday"]) + 1, "name": nv["name"]}))
	var heads: Array[Dictionary] = McNews.headlines(s, db, day, db.world_text(), 1)
	if heads.is_empty():
		lines.append(UIKit.text("ui_pokenews_sin_datos"))
	else:
		lines.append(UIKit.text("ui_mc_ultima"))
		lines.append(McNews.capitalize(UIKit.text(String(heads[0]["id"]), heads[0]["vars"])))
	return "\n".join(lines)


static func result_text(result: String) -> String:
	return UIKit.text("ui_mc_res_" + result)


## Una fila de historial -> texto de varias lineas.
static func row_text(row: Dictionary, sched: Dictionary) -> String:
	var template: PackedStringArray = UIKit.text("ui_pokenews_historial").split("\n")
	var arch: String = String(_db().mc(StringName(row["archetype"])).get("name_es", row["archetype"]))
	var lines: PackedStringArray = [template[template.size() - 1].replace("{cycle}", str(int(row["cycle"]) + 1)).replace("{name}", String(row["name"]))
		.replace("{archetype}", arch).replace("{badges}", str(int(row["medals"])))]
	if bool(row.get("crowned", false)):
		lines.append(UIKit.text("ui_mc_coronado", {"day": int(sched.get("crown_day", 20)) + 1}))
	for r: Dictionary in row["results"]:
		var info: Dictionary = ElegidoSchedule.parse_visit_id(String(r["id"]))
		lines.append(UIKit.text("ui_mc_visita", {"place": place_name(String(info.get("place", ""))), "day": int(info.get("cday", 0)) + 1,
			"result": result_text(String(r["result"]))}))
	lines.append(UIKit.text("ui_mc_victorias", {"wins": int(row["wins"])}))
	return "\n".join(lines)


static func history_text() -> String:
	var db: GameData = _db()
	var s: McState = GameState.player.mc
	var rows: Array[Dictionary] = McNews.history_rows(s)
	rows.append(McNews.current_row(s, db, GameState.player.calendar.day_index))
	rows.reverse()  # el ciclo en curso arriba
	var parts: PackedStringArray = [UIKit.text("ui_pokenews_historial").split("\n")[0]]
	for r: Dictionary in rows:
		parts.append(row_text(r, db.elegidos_schedule()))
	if rows.size() == 1 and (rows[0]["results"] as Array).is_empty() and s.history.is_empty():
		parts.append(UIKit.text("ui_pokenews_sin_datos"))
	return "\n\n".join(parts)


func text_of_tab(tab: int) -> String:
	return actual_text() if tab == 0 else history_text()


# ---------------------------------------------------------------- nodos

func open(host: Node) -> void:
	var t: Label = UIKit.label("Pokénews", UITheme.FONT_TITLE, UITheme.FOCUS)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var tabs := HBoxContainer.new()
	box.add_child(tabs)
	for i: int in 2:
		var b: Button = UIKit.button(UIKit.text("ui_mc_tab_actual" if i == 0 else "ui_mc_tab_historial"), _select.bind(i))
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
		_tab_buttons.append(b)
	var sl: Array = UIKit.scroll_list()
	box.add_child(sl[0])
	_body = UIKit.label("", UITheme.FONT_SMALL, UITheme.TEXT, true)
	(sl[1] as VBoxContainer).add_child(_body)
	box.add_child(UIKit.button(UIKit.text("ui_mc_volver"), close))
	cancelled.connect(close)
	_select(0)
	super.open(host)


func _select(i: int) -> void:
	_tab = i
	_body.text = text_of_tab(i)
	for k: int in _tab_buttons.size():
		_tab_buttons[k].set_pressed_no_signal(k == i)


func close() -> void:
	closed.emit()
	queue_free()
