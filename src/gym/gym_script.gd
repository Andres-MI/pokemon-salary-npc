class_name GymScript
extends RefCounted
## Cutscenes del gimnasio (estatico, puro): mostrador (registro y gestion), jornada (resumen de ayudantes, combates manuales
## del lider uno tras otro, cierre) y cartel. Igual que TrainerScript/ExamNpcScript: las genera quien ejecuta el script
## (prefijo "gym:") y se regeneran al reanudar tras un combate (saltando los combates ya hechos, GymDay.leader_done).
## Comandos de nodos (CutsceneRunner): gym_found, gym_menu, gym_open, gym_sim_summary, gym_show, gym_leave, gym_close,
## y `battle` con kind "gym" (n = indice en GymDay.leader_queue).

const PREFIX := "gym:"
const DESK := "gym:desk"
const DAY := "gym:day"
const SIGN := "gym:sign"


static func is_gym(script_name: String) -> bool:
	return script_name.begins_with(PREFIX)


static func _say(text: String, who: String = "") -> Dictionary:
	var c: Dictionary = {"cmd": "say", "text": text}
	if who != "":
		c["who"] = who
	return c


## Mostrador del despacho. Sin registro: la historia de las llaves y el registro; con gimnasio: el menu de gestion
## (que puede terminar en "abrir jornada").
static func desk(p: PlayerState) -> Array:
	if not p.gym.open:
		return [_say("dlg_gym_abrir_intro"),
			{"cmd": "gym_found", "done": "abierto", "cancel": "fin"},
			{"cmd": "label", "name": "abierto"},
			_say("dlg_gym_tipo_confirma"), _say("dlg_gym_nombre_gag"), _say("dlg_gym_abierto"),
			{"cmd": "label", "name": "fin"}]
	return [{"cmd": "gym_menu", "open": "abrir", "close": "fin"},
		{"cmd": "label", "name": "abrir"},
		{"cmd": "gym_open", "fail": "fin"},
		{"cmd": "label", "name": "fin"}]


## Cartel exterior del pueblo: "Se alquila" hasta que abres; luego el nombre del gimnasio.
static func sign_cmds(p: PlayerState) -> Array:
	if not p.gym.open:
		return [_say("dlg_cartel_almazara")]
	return [_say("dlg_gym_cartel" if not GymEconomy.evicted(p, DataDB.data) else "dlg_gym_cartel_cerrado")]


## true si hoy pasa Sanidad: gag determinista por (semilla, dia) mientras exista la penalizacion configurada.
static func inspection_today(db: GameData, p: PlayerState, day: int) -> bool:
	var ev: Dictionary = db.gym_events().get("inspection", {})
	if ev.is_empty() or not p.gym.has_penalty(db, StringName(ev.get("while_penalty", ""))):
		return false
	return McSimulation.rng_for(p.mc.rng_seed, day, &"gym_inspection").randf() < float(ev.get("chance", 0.0))


## Id de texto si existe en la tabla del mundo; si no, "".
static func _text(db: GameData, id: String) -> String:
	return id if db.world_text().has(id) else ""


## Textos de un combate manual: {pre: [ids], win: [ids], loss: [ids]}. win = el retador pierde (tu ganas).
static func lines_of(db: GameData, p: PlayerState, entry: Dictionary) -> Dictionary:
	var pre: Array[String] = []
	var win: Array[String] = []
	var loss: Array[String] = []
	if entry["kind"] == &"mc":
		var info: Dictionary = ElegidoSchedule.parse_visit_id(String(entry["visit_id"]))
		var is_elegido: bool = not info.is_empty() and ElegidoSchedule.visit_kind_at(db.elegidos_schedule(), "gym", int(info["cday"])) == "elegido"
		pre.append("dlg_gym_elegido_llega" if is_elegido else "dlg_gym_mc_llega")
		var row: Dictionary = db.mc(StringName(entry["profile"])).get("dlg", {})
		var day: int = int(entry.get("day", 0))
		var texts: Dictionary = db.world_text()
		var before: String = String(McNews.pick(texts, StringName(row.get("pre", "")), p.mc.rng_seed, day))
		if before != "" and texts.has(before):
			pre.append(before)
		for k: Array in [["win", win], ["lose", loss]]:
			var id: String = String(row.get(String(k[0]), ""))
			if id != "" and texts.has(id):
				(k[1] as Array).append(id)
		if is_elegido:
			win.append("dlg_gym_elegido_medalla8_tramite")
			loss.append("dlg_gym_elegido_medalla8")
		return {"pre": pre, "win": win, "loss": loss}
	var prof: String = String(entry["profile"])
	var a: String = _text(db, "dlg_retador_pre_" + prof)
	if a != "":
		pre.append(a)
	var b: String = _text(db, "dlg_retador_pierde_" + prof)
	if b != "":
		win.append(b)
	var c: String = _text(db, "dlg_retador_gana_" + prof)
	if c != "":
		loss.append(c)
	return {"pre": pre, "win": win, "loss": loss}


## Despues de un combate manual: el comentario segun ganes o pierdas y el retador se marcha.
static func post(db: GameData, p: PlayerState, d: GymDay, n: int) -> Array:
	var ln: Dictionary = lines_of(db, p, d.leader_queue[n])
	var out: Array = [{"cmd": "if_won", "goto": "w%d" % n}]
	for id: String in ln["loss"]:
		out.append(_say(id, "gym_ch"))
	out.append({"cmd": "goto", "goto": "e%d" % n})
	out.append({"cmd": "label", "name": "w%d" % n})
	for id: String in ln["win"]:
		out.append(_say(id, "gym_ch"))
	out.append({"cmd": "label", "name": "e%d" % n})
	out.append({"cmd": "gym_leave", "n": n})
	return out


## Resto de la jornada: [apertura si `intro`] + por cada combate pendiente (mostrar, frase, combate) + cierre.
## `after` = indice del combate recien jugado (al reanudar): sus comentarios van primero. -1 = jornada recien abierta.
static func day(db: GameData, p: PlayerState, d: GymDay, after: int = -1) -> Array:
	var out: Array = []
	if after >= 0 and after < d.leader_queue.size():
		out.append({"cmd": "gym_show", "n": after, "instant": true})  # al volver del combate el retador ya esta en la arena
		out.append_array(post(db, p, d, after))
	elif after < 0:
		out.append(_say("dlg_jornada_inicio"))
		if inspection_today(db, p, d.day):
			out.append(_say(String(db.gym_events().get("inspection", {}).get("dlg", "dlg_gym_inspeccion"))))
		for i: int in d.fled.size():  # las goteras ahuyentan a los que no pagan
			out.append({"cmd": "gym_vars", "fled": i})
			out.append(_say("dlg_gotera_huye"))
		out.append({"cmd": "gym_sim_summary"})
	for n: int in d.leader_queue.size():
		if d.leader_done[n]:
			continue
		out.append({"cmd": "gym_show", "n": n})
		if helper_of(d, d.leader_queue[n]) >= 0:  # le gano a tu ayudante: te toca a ti
			out.append(_say("dlg_ayudante_pierde"))
		for id: String in lines_of(db, p, d.leader_queue[n])["pre"]:
			out.append(_say(id, "gym_ch"))
		out.append({"cmd": "battle", "kind": "gym", "n": n})
		out.append_array(post(db, p, d, n))
	out.append({"cmd": "gym_close"})
	return out


## Indice (en gym.helpers) del ayudante que perdio contra este retador en la simulacion; -1 si no hubo combate de ayudante.
static func helper_of(d: GymDay, entry: Dictionary) -> int:
	for i: int in d.arrivals.size():
		if String(d.arrivals[i]["id"]) == String(entry.get("id", "")):
			return int(d.sim[i]["helper"])
	return -1


## Variables de dialogo del gimnasio (se mezclan en CutsceneRunner.pages).
static func vars_for(db: GameData, p: PlayerState) -> Dictionary:
	var v: Dictionary = {"gym_name": p.gym.name, "type": GymRules.type_name(db, p.gym.type) if p.gym.open else ""}
	v["amount"] = db.gym_cfg().get("type_change_cost", 0)
	return v


# ---------------------------------------------------------------- actores del mapa del gimnasio

const HELPER_ID := "gym_helper_%d"
const WAIT_ID := "gch:%s"  # retador en la sala de espera ("gch:<id del retador>")
const SHOWN_ID := "gym_ch"  # el retador que esta en la arena


static func _facing_to(from: Vector2i, target: Vector2i) -> String:
	if from.x < target.x:
		return "right"
	if from.x > target.x:
		return "left"
	return "down"


## NPC dinamicos del interior: ayudantes contratados en sus puestos y retadores en la sala de espera (jornada en curso).
## `show_all`: recien abierta la jornada, todos los que llegaron esperan; luego solo los que pasan al lider.
static func map_npcs(db: GameData, p: PlayerState, map: MapData, d: GymDay, show_all: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not p.gym.open or map.gym_spots.is_empty():
		return out
	var duel: Vector2i = map.spot("challenger")
	var posts: Array[Vector2i] = map.spots("helpers")
	for i: int in mini(posts.size(), p.gym.helpers.size()):
		var info: Dictionary = ChallengerGenerator.helper_info(db, p.gym.helpers[i])
		out.append({"id": HELPER_ID % i, "sprite": String(info["sprite"]), "at": [posts[i].x, posts[i].y],
			"facing": _facing_to(posts[i], duel), "behavior": "still", "script": "gym:helper:%d" % i})
	if d == null:
		return out
	var pending: Array[String] = []
	for n: int in d.leader_queue.size():
		if not d.leader_done[n] and d.leader_queue[n]["kind"] == &"npc":
			pending.append(String(d.leader_queue[n]["id"]))
	var seats: Array[Vector2i] = map.spots("wait")
	for i: int in mini(seats.size(), d.arrivals.size()):
		var ch: Dictionary = d.arrivals[i]
		if show_all or pending.has(String(ch["id"])):
			out.append({"id": WAIT_ID % String(ch["id"]), "sprite": String(ch["sprite"]), "at": [seats[i].x, seats[i].y],
				"facing": "up", "behavior": "still", "talk": "dlg_retador_cola_repite"})
	return out


## "gym:helper:<i>": el ayudante `i` da su gag (en huelga, la huelga).
static func helper_cmds(p: PlayerState, i: int) -> Array:
	var striking: bool = i < p.gym.helpers.size() and int(p.gym.helpers[i].get("wage_unpaid", 0)) > 0
	return [{"cmd": "gym_vars", "helper": i}, _say("dlg_ayudante_huelga" if striking else "dlg_ayudante_convenio", HELPER_ID % i)]
