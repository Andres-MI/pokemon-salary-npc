class_name GymState
extends RefCounted
## Estado del gimnasio del jugador (puro, serializable). Vive en PlayerState.gym (save: `gym`).
## Todo lo derivable (cola, ayudantes, resultados simulados) sale de (semilla de `elegidos`, dia, estos datos).

var open: bool = false  # `gym_open`: registrado en el despacho
var type: StringName = &""
var name: String = ""
var team_uids: Array[int] = []  # uid de Pokemon del equipo o de la PC
var helpers: Array[Dictionary] = []  # {uid, profile, seed, hired_day, wage_unpaid}
var upgrades: Array[StringName] = []
var jornada_done_day: int = -1
var closed_streak: int = 0  # dias seguidos abierto-sin-jornada
var medals_lost: int = 0  # medallas "entregadas" (el Elegido llego y el gimnasio estaba cerrado)
var opened_day: int = -1
var next_helper_uid: int = 1
var history: Array[Dictionary] = []  # informes de los ultimos dias (el mas nuevo al final)
var today: Dictionary = {}  # jornada en curso: {day, rep, avg, limit, size, visit, leader_done: [bool], leader_won: [bool]}; {} si no hay


func has_upgrade(id: StringName) -> bool:
	return upgrades.has(id)


func _effects(db: GameData) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: StringName in upgrades:
		out.append(db.gym_upgrade(id).get("effect", {}))
	return out


## Penalizacion activa (sin la mejora que la quita): "goteras", "palomas".
func has_penalty(db: GameData, penalty: StringName) -> bool:
	for e: Dictionary in _effects(db):
		if StringName(e.get("remove_penalty", "")) == penalty:
			return false
	return true


func fee(db: GameData) -> int:
	var f: int = int(db.gym_cfg().get("fee", 0))
	for e: Dictionary in _effects(db):
		f += int(e.get("fee_add", 0))
	return f


## Multiplicador del patrocinio: penalizacion de palomas x mejoras con `sponsor_mult`.
func sponsor_mult(db: GameData) -> float:
	var m: float = 1.0
	if has_penalty(db, &"palomas"):
		m *= float(db.gym_cfg().get("penalties", {}).get("palomas", {}).get("sponsor_mult", 1.0))
	for e: Dictionary in _effects(db):
		m *= float(e.get("sponsor_mult", 1.0))
	return m


## Probabilidad de que un retador se vaya sin pagar (goteras sin reparar).
func flee_chance(db: GameData) -> float:
	if not has_penalty(db, &"goteras"):
		return 0.0
	return float(db.gym_cfg().get("penalties", {}).get("goteras", {}).get("flee_chance", 0.0))


func helper_slots(db: GameData) -> int:
	var n: int = int(db.gym_cfg().get("helper_base_slots", 1))
	for e: Dictionary in _effects(db):
		n += int(e.get("helper_slots_add", 0))
	return n


## N de la cola: base + salas de espera.
func challenger_count(db: GameData) -> int:
	var n: int = int(db.gym_cfg().get("challengers_base", 0))
	for e: Dictionary in _effects(db):
		n += int(e.get("challengers_add", 0))
	return n


## Ayudantes que defienden: los que no estan en huelga, en orden de contratacion.
func active_helpers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for h: Dictionary in helpers:
		if int(h.get("wage_unpaid", 0)) <= 0:
			out.append(h)
	return out


func wage_debt() -> int:
	var t: int = 0
	for h: Dictionary in helpers:
		t += int(h.get("wage_unpaid", 0))
	return t


func helper_index(uid: int) -> int:
	for i: int in helpers.size():
		if int(helpers[i]["uid"]) == uid:
			return i
	return -1


## Equipo de gimnasio: resuelve los uid en equipo + PC (en el orden de team_uids); ignora los que falten.
func leader_team(p: PlayerState) -> Array[PokemonInstance]:
	var out: Array[PokemonInstance] = []
	for uid: int in team_uids:
		var mon: PokemonInstance = p.find_by_uid(uid)
		if mon != null:
			out.append(mon)
	return out


## Nivel medio (floor) del equipo de gimnasio; `fallback` si esta vacio.
func leader_avg(p: PlayerState, fallback: int = 5) -> int:
	var team: Array[PokemonInstance] = leader_team(p)
	if team.is_empty():
		return fallback
	var sum: int = 0
	for m: PokemonInstance in team:
		sum += m.level
	return sum / team.size()


## Anade un informe al historial y recorta a `max_days`.
func push_history(report: Dictionary, max_days: int) -> void:
	history.append(report.duplicate(true))
	while history.size() > maxi(1, max_days):
		history.pop_front()


func to_dict() -> Dictionary:
	var hs: Array = []
	for h: Dictionary in helpers:
		hs.append({"uid": int(h["uid"]), "profile": String(h["profile"]), "seed": int(h["seed"]),
			"hired_day": int(h.get("hired_day", 0)), "wage_unpaid": int(h.get("wage_unpaid", 0))})
	var ups: Array = []
	for u: StringName in upgrades:
		ups.append(String(u))
	return {"open": open, "type": String(type), "name": name, "team_uids": team_uids.duplicate(), "helpers": hs,
		"upgrades": ups, "jornada_done_day": jornada_done_day, "closed_streak": closed_streak,
		"wage_debt": wage_debt(), "medals_lost": medals_lost, "opened_day": opened_day,
		"next_helper_uid": next_helper_uid, "history": history.duplicate(true), "today": today.duplicate(true)}


static func from_dict(d: Dictionary) -> GymState:
	var g := GymState.new()
	g.open = bool(d.get("open", false))
	g.type = StringName(d.get("type", ""))
	g.name = String(d.get("name", ""))
	for u: Variant in d.get("team_uids", []):
		g.team_uids.append(int(u))
	for h: Variant in d.get("helpers", []):
		var hd: Dictionary = h
		g.helpers.append({"uid": int(hd.get("uid", 0)), "profile": String(hd.get("profile", "")), "seed": int(hd.get("seed", 0)),
			"hired_day": int(hd.get("hired_day", 0)), "wage_unpaid": int(hd.get("wage_unpaid", 0))})
	for u: Variant in d.get("upgrades", []):
		g.upgrades.append(StringName(u))
	g.jornada_done_day = int(d.get("jornada_done_day", -1))
	g.closed_streak = int(d.get("closed_streak", 0))
	g.medals_lost = int(d.get("medals_lost", 0))
	g.opened_day = int(d.get("opened_day", -1))
	g.next_helper_uid = maxi(1, int(d.get("next_helper_uid", 1)))
	for r: Variant in d.get("history", []):
		g.history.append((r as Dictionary).duplicate(true))
	g.today = (d.get("today", {}) as Dictionary).duplicate(true)
	if not g.today.is_empty():
		g.today = _clean_today(g.today)
	return g


## JSON devuelve floats: normaliza los enteros y booleanos de la jornada en curso.
static func _clean_today(t: Dictionary) -> Dictionary:
	var done: Array = []
	for b: Variant in t.get("leader_done", []):
		done.append(bool(b))
	var won: Array = []
	for b: Variant in t.get("leader_won", []):
		won.append(bool(b))
	return {"day": int(t.get("day", 0)), "rep": int(t.get("rep", 0)), "avg": int(t.get("avg", 5)),
		"limit": int(t.get("limit", 2)), "size": int(t.get("size", 2)), "visit": String(t.get("visit", "")),
		"leader_done": done, "leader_won": won}
