class_name McScript
extends RefCounted
## Cutscene de un Elegido/MC en el mapa (pura): entrada de "entrenador" dinamica, deteccion por cercania
## y lista de comandos. El quien/cuando lo decide la agenda (McSimulation); aqui solo ids de dialogo y geometria.

const PREFIX := "mc:"
const LEAVE_PATH := "UUUUUU"  # se marcha hacia el norte


## Entrada tipo `map.trainers` de una visita. `spot` = schedule.visits.ruta3.spot {cell, trigger_dist}.
static func entry(s: McState, app: Dictionary, spot: Dictionary, db: GameData) -> Dictionary:
	var row: Dictionary = db.mc(StringName(app.get("archetype", "")))
	var dlg: Dictionary = row.get("dlg", {})
	var texts: Dictionary = db.world_text()
	var day: int = int(app.get("day", 0))
	var cell: Array = spot.get("cell", [0, 0])
	return {"id": PREFIX + String(app.get("visit_id", "")), "sprite": String(app.get("sprite", "")), "at": [int(cell[0]), int(cell[1])],
		"facing": "down", "sight": 0,  # sight 0: Sight.spotter lo ignora; lo detecta spot_check por cercania
		"card": String(McNews.pick(texts, &"dlg_reto_cartel", s.rng_seed, day)),
		"before": String(McNews.pick(texts, StringName(dlg.get("pre", "")), s.rng_seed, day)),
		"defeat": String(dlg.get("win", "")), "victory": String(dlg.get("lose", "")), "after": String(dlg.get("post", "")),
		"trigger_dist": int(spot.get("trigger_dist", 3)), "app": app}


## true si el id de entrada/script es de un MC.
static func is_mc_id(id: String) -> bool:
	return id.begins_with(PREFIX)


## visit_id dentro de "mc:<visit_id>".
static func visit_of(id: String) -> String:
	return id.trim_prefix(PREFIX)


## Reto por cercania: el MC en `at` ve al jugador a <= `dist` casillas (Manhattan). Devuelve
## {steps, dir} (casillas que camina y hacia donde mira) o {} si no lo ve. Eje dominante; empate = vertical.
static func spot_check(at: Vector2i, dist: int, player: Vector2i) -> Dictionary:
	var d: Vector2i = player - at
	var man: int = absi(d.x) + absi(d.y)
	if man == 0 or man > dist:
		return {}
	var horizontal: bool = absi(d.x) > absi(d.y)
	var main: int = absi(d.x) if horizontal else absi(d.y)
	var other: int = absi(d.y) if horizontal else absi(d.x)
	var v: Vector2i = Vector2i(signi(d.x), 0) if horizontal else Vector2i(0, signi(d.y))
	return {"steps": main - (1 if other == 0 else 0), "dir": Dir.name_of(Dir.from_vec(v))}


## Casilla donde reaparece el MC al reanudar tras el combate: pegado al jugador, del lado del puesto.
static func resume_cell(spot_cell: Vector2i, player: Vector2i) -> Vector2i:
	var d: Vector2i = spot_cell - player
	if d == Vector2i.ZERO:
		return spot_cell
	var v: Vector2i = Vector2i(signi(d.x), 0) if absi(d.x) > absi(d.y) else Vector2i(0, signi(d.y))
	return player + v


## Comandos: aviso, camina, tarjeta del reto, frase, combate y despedida. Perder salta la frase de derrota suya.
static func build(entry: Dictionary, steps: int, dir: String = "down", alert: bool = true) -> Array:
	var id: String = String(entry.get("id", ""))
	var out: Array = []
	if alert:
		out.append({"cmd": "alert", "who": id})
	out.append({"cmd": "face", "who": id, "dir": dir})
	if steps > 0:
		out.append({"cmd": "approach", "who": id, "steps": steps})
	out.append({"cmd": "say", "text": String(entry.get("card", "")), "who": id})
	out.append({"cmd": "say", "text": String(entry.get("before", "")), "who": id})
	out.append({"cmd": "battle", "trainer": "", "id": id, "kind": "mc", "visit": visit_of(id)})
	out.append({"cmd": "if_lost", "goto": "perdio"})
	out.append({"cmd": "say", "text": String(entry.get("defeat", "")), "who": id})
	out.append({"cmd": "goto", "goto": "fin"})
	out.append({"cmd": "label", "name": "perdio"})
	out.append({"cmd": "say", "text": String(entry.get("victory", "")), "who": id})
	out.append({"cmd": "label", "name": "fin"})
	out.append({"cmd": "move", "who": id, "path": LEAVE_PATH})
	out.append({"cmd": "hide", "who": id})
	return out


## Variables de dialogo de una visita: {name, archetype, badges, cycle}.
static func vars_for(app: Dictionary, db: GameData) -> Dictionary:
	return {"name": String(app.get("name", "")), "archetype": String(db.mc(StringName(app.get("archetype", ""))).get("name_es", "")),
		"badges": int(app.get("medals", 0)), "cycle": int(app.get("cycle", 0)) + 1}


## Pagina (una al azar) que dice el MC al caer un Pokemon suyo, si su arquetipo la define (dlg.faint). "" si no.
static func faint_line(db: GameData, archetype: StringName, rng: RandomNumberGenerator) -> String:
	var id: String = String(db.mc(archetype).get("dlg", {}).get("faint", ""))
	if id == "":
		return ""
	var pages: PackedStringArray = DialogueText.pages(db.world_text(), id)
	return pages[rng.randi_range(0, pages.size() - 1)] if not pages.is_empty() else ""
