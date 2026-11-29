class_name GymDay
extends RefCounted
## Una jornada del gimnasio (pura, transitoria). Todo se deriva de (semilla de `elegidos`, dia, parametros guardados en
## gym.today): recargar a mitad de jornada reconstruye la misma cola y los mismos resultados simulados.
## Flujo: open() -> (resumen de `sim_lines`) -> por cada next_leader(): combate manual + record_leader() -> finish().

var day: int = 0
var rep: int = 0  # reputacion al abrir (fija el patrocinio y los perfiles)
var avg: int = 5  # nivel medio del equipo de gimnasio al abrir
var limit: int = 2  # limite de equipo por reputacion al abrir
var size: int = 2  # tamano del equipo de gimnasio al abrir
var visit: String = ""  # visit_id del Elegido/MC de hoy ("" si no hay)
var queue: Array[Dictionary] = []  # todos los retadores sorteados
var fled: Array[Dictionary] = []  # se fueron por las goteras (sin pagar)
var arrivals: Array[Dictionary] = []  # los que llegan y pagan, en orden
var sim: Array[Dictionary] = []  # GymDaySim.resolve por llegada
var leader_queue: Array[Dictionary] = []  # combates manuales: retadores que pasan al ayudante o sin ayudante, y al final Elegido/MC
var leader_done: Array[bool] = []
var leader_won: Array[bool] = []


## Prepara una jornada nueva y la guarda en p.gym.today. `slot` = franja actual (para la visita del Elegido/MC).
static func open(db: GameData, p: PlayerState, slot: StringName) -> GymDay:
	var g: GymState = p.gym
	var team: Array[PokemonInstance] = g.leader_team(p)
	var params: Dictionary = {"day": p.calendar.day_index, "rep": p.reputation, "avg": g.leader_avg(p), "limit": GymRules.team_limit(db, p.reputation),
		"size": team.size(), "visit": ""}
	var app: Dictionary = McSimulation.appearance_at(p.mc, db, p.calendar.day_index, slot, &"gimnasio")
	if not app.is_empty() and not bool(app.get("done", false)):
		params["visit"] = String(app["visit_id"])
	var d: GymDay = build(db, p, params)
	g.today = {"day": d.day, "rep": d.rep, "avg": d.avg, "limit": d.limit, "size": d.size, "visit": d.visit,
		"leader_done": d.leader_done.duplicate(), "leader_won": d.leader_won.duplicate()}
	return d


## Reconstruye la jornada guardada (tras cargar la partida); null si no hay.
static func rebuild(db: GameData, p: PlayerState) -> GymDay:
	var t: Dictionary = p.gym.today
	if t.is_empty():
		return null
	var d: GymDay = build(db, p, t)
	for i: int in mini(d.leader_queue.size(), (t.get("leader_done", []) as Array).size()):
		d.leader_done[i] = bool(t["leader_done"][i])
	for i: int in mini(d.leader_queue.size(), (t.get("leader_won", []) as Array).size()):
		d.leader_won[i] = bool(t["leader_won"][i])
	return d


## Construccion determinista a partir de parametros {day, rep, avg, limit, size, visit}.
static func build(db: GameData, p: PlayerState, params: Dictionary) -> GymDay:
	var g: GymState = p.gym
	var seed_value: int = p.mc.rng_seed
	var d := GymDay.new()
	d.day = int(params["day"])
	d.rep = int(params["rep"])
	d.avg = int(params["avg"])
	d.limit = int(params["limit"])
	d.size = int(params.get("size", d.limit))
	d.visit = String(params.get("visit", ""))
	d.queue = ChallengerGenerator.queue(db, g, seed_value, d.rep, d.avg, d.limit, d.day)
	var flee: float = g.flee_chance(db)
	for i: int in d.queue.size():
		var ch: Dictionary = d.queue[i]
		if flee > 0.0 and McSimulation.rng_for(seed_value, d.day, StringName("gym_flee:%d" % i)).randf() < flee:
			d.fled.append(ch)
		else:
			d.arrivals.append(ch)
	d.sim = GymDaySim.resolve(db, g, seed_value, d.arrivals, d.avg, d.size)
	for i: int in d.arrivals.size():
		if d.sim[i]["outcome"] != &"helper_won":
			d.leader_queue.append(d.arrivals[i])
	if d.visit != "":
		var app: Dictionary = McSimulation.app_from_id(p.mc, db, d.visit)
		if not app.is_empty():
			d.leader_queue.append({"id": "mc:" + d.visit, "day": d.day, "kind": &"mc", "visit_id": d.visit, "profile": String(app["archetype"]),
				"name": String(app.get("name", "")), "sprite": String(app.get("sprite", "")), "medals": int(app["medals"]), "m": int(app["m"]),
				"archetype": String(app["archetype"])})
	d.leader_done.resize(d.leader_queue.size())
	d.leader_won.resize(d.leader_queue.size())
	d.leader_done.fill(false)
	d.leader_won.fill(false)
	return d


## Siguiente combate manual pendiente (indice en leader_queue) o -1.
func next_leader() -> int:
	for i: int in leader_queue.size():
		if not leader_done[i]:
			return i
	return -1


func pending_count() -> int:
	var n: int = 0
	for b: bool in leader_done:
		if not b:
			n += 1
	return n


## Anota el resultado de un combate manual (y lo persiste en gym.today). Repetir el mismo no cambia nada.
func record_leader(p: PlayerState, n: int, won: bool) -> void:
	if n < 0 or n >= leader_queue.size() or leader_done[n]:
		return
	leader_done[n] = true
	leader_won[n] = won
	if not p.gym.today.is_empty():
		p.gym.today["leader_done"] = leader_done.duplicate()
		p.gym.today["leader_won"] = leader_won.duplicate()


## Lineas del "Resumen de ayudantes": una por combate simulado [{key, vars}] (claves de gym_es.json).
func sim_lines(db: GameData, gym: GymState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in sim.size():
		var ch: Dictionary = arrivals[i]
		var row: Dictionary = sim[i]
		var vars: Dictionary = {"challenger": ch["name"], "m": ch["medals"], "helper": ""}
		if int(row["helper"]) < 0:
			out.append({"key": &"ui_gym_resumen_sin_ayudante", "vars": vars})
			continue
		vars["helper"] = String(ChallengerGenerator.helper_info(db, gym.helpers[int(row["helper"])])["name"])
		out.append({"key": &"ui_gym_resumen_defendio" if row["outcome"] == &"helper_won" else &"ui_gym_resumen_paso", "vars": vars})
	return out


## Informe del dia con lo ya jugado. Sin efectos: GymEconomy.apply_day los aplica.
## {day, queue, fled, arrived, fee, fees, sponsor, income, helper_wins, helper_losses, leader_wins, leader_losses, pending,
##  badges, rep_gain, rep_loss, rep, mc: [{visit_id, kind, won}]}
func report(db: GameData, gym: GymState) -> Dictionary:
	var cfg: Dictionary = db.gym_cfg()
	var rep_cfg: Dictionary = cfg.get("rep", {})
	var hw: int = 0
	var hl: int = 0
	for row: Dictionary in sim:
		if int(row["helper"]) < 0:
			continue
		if row["outcome"] == &"helper_won":
			hw += 1
		else:
			hl += 1
	var lw: int = 0
	var ll: int = 0
	var mc_rows: Array[Dictionary] = []
	for i: int in leader_queue.size():
		if not leader_done[i]:
			continue
		if leader_queue[i]["kind"] == &"mc":
			mc_rows.append({"visit_id": String(leader_queue[i]["visit_id"]), "won": leader_won[i]})
		elif leader_won[i]:
			lw += 1
		else:
			ll += 1
	var gain: int = hw * int(rep_cfg.get("helper_defends", 1)) + lw * int(rep_cfg.get("player_win", 2))
	gain = mini(gain, int(rep_cfg.get("day_gain_cap", 8)))
	var loss: int = ll * int(rep_cfg.get("player_loss", -1))
	var fee: int = gym.fee(db)
	var sponsor: int = GymEconomy.sponsor(db, gym, rep)
	return {"day": day, "queue": queue.size(), "fled": fled.size(), "arrived": arrivals.size(), "fee": fee,
		"fees": fee * arrivals.size(), "sponsor": sponsor, "income": fee * arrivals.size() + sponsor,
		"helper_wins": hw, "helper_losses": hl, "leader_wins": lw, "leader_losses": ll, "pending": pending_count(),
		"badges": ll, "rep_gain": gain, "rep_loss": loss, "rep": gain + loss, "mc": mc_rows}
