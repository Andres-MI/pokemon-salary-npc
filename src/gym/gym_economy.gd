class_name GymEconomy
extends RefCounted
## Economia y gestion del gimnasio (estatico, puro). Todo el dinero pasa por PlayerState.add_money (Ledger):
## razones &"gym_fee" &"gym_sponsor" &"gym_wage" &"gym_upgrade" &"gym_type" &"rent". Nunca deja el dinero < 0.
## Alquiler: lo cobra Economy (RentContract, semanal); aqui se ordena (deuda, alquiler, sueldos) y se anade desalojo.


# ---------------------------------------------------------------- ingresos

## Patrocinio por jornada: round(sponsor_per_rep * reputacion * sponsor_mult).
static func sponsor(db: GameData, gym: GymState, reputation: int) -> int:
	return roundi(float(db.gym_cfg().get("sponsor_per_rep", 0)) * reputation * gym.sponsor_mult(db))


static func _add_rep(p: PlayerState, delta: int) -> void:
	p.reputation = maxi(0, p.reputation + delta)


## Aplica un informe de GymDay.report: cobra tarifas y patrocinio, mueve reputacion, guarda el historial y cierra la jornada.
static func apply_day(p: PlayerState, db: GameData, report: Dictionary) -> void:
	p.add_money(int(report["fees"]), &"gym_fee", p.gym.name)
	p.add_money(int(report["sponsor"]), &"gym_sponsor", p.gym.name)
	_add_rep(p, int(report["rep"]))
	p.gym.jornada_done_day = int(report["day"])
	p.gym.closed_streak = 0
	p.gym.push_history(report, int(db.gym_cfg().get("history_days", 14)))
	p.gym.today = {}


# ---------------------------------------------------------------- disponibilidad

static func league_active(p: PlayerState) -> bool:
	return p.world.has_flag("league_active")


## 3 alquileres impagados seguidos con deuda pendiente: local cerrado hasta saldar `rent.debt` (las mejoras se conservan).
static func evicted(p: PlayerState, db: GameData) -> bool:
	return p.rent != null and p.rent.debt > 0 and p.rent.missed >= int(db.gym_cfg().get("eviction_missed", 3))


## {open: bool, reason: "" | "not_open" | "league" | "evicted" | "night" | "done" | "team", text: id de dialogo, check: validacion del equipo}.
static func availability(p: PlayerState, db: GameData, cal_cfg: Dictionary) -> Dictionary:
	var reason: String = ""
	var check: Dictionary = {}
	if not p.gym.open:
		reason = "not_open"
	elif league_active(p):
		reason = "league"
	elif evicted(p, db):
		reason = "evicted"
	elif not (db.gym_cfg().get("jornada", {}).get("slots", []) as Array).has(String(p.calendar.slot_id(cal_cfg))):
		reason = "night"
	elif p.gym.jornada_done_day == p.calendar.day_index:
		reason = "done"
	else:
		check = GymRules.validate_player(db, p)
		if not bool(check["ok"]):
			reason = "team"
	var texts: Dictionary = {"league": "dlg_gym_cerrado_liga", "evicted": "dlg_gym_cerrado_desalojo", "night": "dlg_gym_cerrado_noche",
		"done": "dlg_gym_cerrado_hecho", "team": "dlg_gym_cerrado_equipo"}
	return {"open": reason == "", "reason": reason, "text": String(texts.get(reason, "")), "check": check}


## Abre la jornada de hoy: consume la franja y fija jornada_done_day. null si no esta disponible.
static func start_day(p: PlayerState, db: GameData, cal_cfg: Dictionary) -> GymDay:
	if not bool(availability(p, db, cal_cfg)["open"]):
		return null
	var d: GymDay = GymDay.open(db, p, p.calendar.slot_id(cal_cfg))
	p.calendar.consume_slot(cal_cfg)
	p.gym.jornada_done_day = p.calendar.day_index
	p.gym.closed_streak = 0
	return d


## Cierra la jornada: aplica el informe. Devuelve el informe.
static func finish_day(p: PlayerState, db: GameData, day: GymDay) -> Dictionary:
	var r: Dictionary = day.report(db, p.gym)
	apply_day(p, db, r)
	return r


# ---------------------------------------------------------------- registro, tipo y equipo

## Registro del gimnasio (despacho): tipo, nombre y equipo. Necesita el alquiler firmado. Devuelve {ok, reason, check}.
static func open_gym(p: PlayerState, db: GameData, type: StringName, name: String, uids: Array[int]) -> Dictionary:
	if p.gym.open:
		return {"ok": false, "reason": "already_open", "check": {}}
	if p.rent == null:
		return {"ok": false, "reason": "no_rent", "check": {}}
	if not GymRules.types(db).has(type) or name.strip_edges() == "":
		return {"ok": false, "reason": "bad_input", "check": {}}
	var check: Dictionary = _check_uids(p, db, type, uids)
	if not bool(check["ok"]):
		return {"ok": false, "reason": "team", "check": check}
	p.gym.open = true
	p.gym.type = type
	p.gym.name = name.strip_edges()
	p.gym.team_uids = uids.duplicate()
	p.gym.opened_day = p.calendar.day_index
	p.gym.jornada_done_day = -1
	p.gym.closed_streak = 0
	p.world.set_flag("gym_open")
	return {"ok": true, "reason": "", "check": check}


static func _check_uids(p: PlayerState, db: GameData, type: StringName, uids: Array[int]) -> Dictionary:
	var team: Array[PokemonInstance] = []
	for uid: int in uids:
		var m: PokemonInstance = p.find_by_uid(uid)
		if m != null and not team.has(m):
			team.append(m)
	var check: Dictionary = GymRules.validate(db, type, team, GymRules.team_limit(db, p.reputation))
	if team.size() != uids.size():  # uid repetido o inexistente
		check["ok"] = false
		(check["reasons"] as Array).append({"key": &"ui_gym_equipo_invalido_mon", "vars": {"mon": ""}})
	return check


## Fija el equipo de gimnasio si es valido (si no, no cambia nada). Devuelve la validacion.
static func set_team(p: PlayerState, db: GameData, uids: Array[int]) -> Dictionary:
	var check: Dictionary = _check_uids(p, db, p.gym.type, uids)
	if bool(check["ok"]) and p.gym.open:
		p.gym.team_uids = uids.duplicate()
	return check


## Cambia el tipo: cuesta type_change_cost, vacia el equipo de gimnasio; los ayudantes se regeneran solos (dependen del tipo).
static func change_type(p: PlayerState, db: GameData, type: StringName) -> bool:
	if not p.gym.open or type == p.gym.type or not GymRules.types(db).has(type):
		return false
	if not p.add_money(-int(db.gym_cfg().get("type_change_cost", 0)), &"gym_type", String(type)):
		return false
	p.gym.type = type
	p.gym.team_uids.clear()
	return true


# ---------------------------------------------------------------- mejoras

## Estado de una mejora para la UI: &"owned" | &"locked" (faltan requisitos) | &"unaffordable" | &"available".
static func upgrade_state(p: PlayerState, db: GameData, id: StringName) -> StringName:
	var row: Dictionary = db.gym_upgrade(id)
	if row.is_empty():
		return &"locked"
	if p.gym.has_upgrade(id):
		return &"owned"
	for r: Variant in row.get("requires", []):
		if not p.gym.has_upgrade(StringName(r)):
			return &"locked"
	return &"available" if p.money >= int(row.get("cost", 0)) else &"unaffordable"


static func buy_upgrade(p: PlayerState, db: GameData, id: StringName) -> bool:
	if not p.gym.open or upgrade_state(p, db, id) != &"available":
		return false
	if not p.add_money(-int(db.gym_upgrade(id)["cost"]), &"gym_upgrade", String(id)):
		return false
	p.gym.upgrades.append(id)
	return true


# ---------------------------------------------------------------- ayudantes

## Tablon de la semana (day / 7): `hire_candidates` perfiles sin repetir, sorteados por peso con la semilla de `elegidos`.
## [{profile, seed, name, sprite, wage, style, level_offset}] (el nivel depende de tu equipo: ChallengerGenerator.helper_level).
static func hire_candidates(db: GameData, seed_value: int, day: int) -> Array[Dictionary]:
	var week: int = day / 7
	var rng: RandomNumberGenerator = McSimulation.rng_for(seed_value, week, &"gym_hire")
	var pool: Array = db.helper_profiles().duplicate()
	var out: Array[Dictionary] = []
	while out.size() < int(db.gym_cfg().get("hire_candidates", 3)) and not pool.is_empty():
		var total: float = 0.0
		for row: Variant in pool:
			total += maxf(0.0, float((row as Dictionary).get("weight", 0)))
		var r: float = rng.randf() * total
		var pick: int = pool.size() - 1
		for i: int in pool.size():
			r -= maxf(0.0, float((pool[i] as Dictionary).get("weight", 0)))
			if r < 0.0:
				pick = i
				break
		var prof: Dictionary = pool.pop_at(pick)
		var h: Dictionary = {"uid": 0, "profile": String(prof["id"]), "seed": McSimulation.derive_seed(seed_value, "helper:%d:%s" % [week, prof["id"]])}
		var info: Dictionary = ChallengerGenerator.helper_info(db, h)
		out.append({"profile": String(prof["id"]), "seed": int(h["seed"]), "name": info["name"], "sprite": info["sprite"],
			"wage": int(prof.get("wage", 0)), "style": String(prof.get("style", "")), "level_offset": int(prof.get("level_offset", 0))})
	return out


## Contrata a un candidato del tablon de hoy: necesita cupo y dinero; paga la primera semana por adelantado.
static func hire(p: PlayerState, db: GameData, candidate: Dictionary) -> bool:
	if not p.gym.open or p.gym.helpers.size() >= p.gym.helper_slots(db):
		return false
	var listed: bool = false
	for c: Dictionary in hire_candidates(db, p.mc.rng_seed, p.calendar.day_index):
		if c["profile"] == String(candidate.get("profile", "")) and int(c["seed"]) == int(candidate.get("seed", -1)):
			listed = true
	if not listed:
		return false
	var wage: int = int(db.helper_profile(StringName(candidate["profile"])).get("wage", 0))
	if not p.add_money(-wage, &"gym_wage", String(candidate["profile"])):
		return false
	p.gym.helpers.append({"uid": p.gym.next_helper_uid, "profile": String(candidate["profile"]), "seed": int(candidate["seed"]),
		"hired_day": p.calendar.day_index, "wage_unpaid": 0})
	p.gym.next_helper_uid += 1
	return true


## Despide (gratis) al ayudante `i` de la plantilla.
static func fire(p: PlayerState, i: int) -> bool:
	if i < 0 or i >= p.gym.helpers.size():
		return false
	p.gym.helpers.remove_at(i)
	return true


## Sueldo semanal total de la plantilla.
static func weekly_wages(p: PlayerState, db: GameData) -> int:
	var t: int = 0
	for h: Dictionary in p.gym.helpers:
		t += int(db.helper_profile(StringName(h["profile"])).get("wage", 0))
	return t


## Gasto semanal fijo (alquiler + sueldos) e ingreso de los ultimos 7 dias segun el historial (linea de la pausa).
static func weekly_expense(p: PlayerState, db: GameData) -> int:
	return (p.rent.weekly if p.rent != null else 0) + weekly_wages(p, db)


static func weekly_income(p: PlayerState) -> int:
	var t: int = 0
	for r: Dictionary in p.gym.history:
		if int(r["day"]) > p.calendar.day_index - 7:
			t += int(r["income"])
	return t


# ---------------------------------------------------------------- paso de dias

## Llamar una vez por dia que amanece (`day` = nuevo dia). Sin gimnasio abierto = solo el alquiler de Economy.
## Orden: deuda de alquiler, alquiler, sueldos atrasados, sueldos de la semana; luego penalizacion por cerrado.
## Eventos [{kind, ...}]: rent {paid, amount} | rent_debt_paid {amount} | wage {uid, amount, paid} | wage_arrears_paid {uid, amount} |
## eviction {} | closed_penalty {rep} | strike {uid}.
static func on_new_day(p: PlayerState, db: GameData, day: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var g: GymState = p.gym
	var cfg: Dictionary = db.gym_cfg()
	var was_evicted: bool = evicted(p, db)
	if g.open and not was_evicted and not league_active(p):  # el dia que acaba de terminar sin jornada
		var prev: int = day - 1
		if g.jornada_done_day == prev:
			g.closed_streak = 0
		elif prev >= g.opened_day:
			g.closed_streak += 1
			var rep_cfg: Dictionary = cfg.get("rep", {})
			if g.closed_streak > int(rep_cfg.get("closed_grace_days", 3)):
				_add_rep(p, int(rep_cfg.get("closed_penalty", -1)))
				out.append({"kind": &"closed_penalty", "rep": int(rep_cfg.get("closed_penalty", -1))})
	var r: RentContract = p.rent
	if r != null and r.debt > 0 and p.add_money(-r.debt, &"rent", "debt:" + String(r.building)):
		out.append({"kind": &"rent_debt_paid", "amount": r.debt})
		r.debt = 0
		r.missed = 0
	var dues: Array[int] = []
	if r != null:
		var nd: int = r.next_due
		while nd <= day:
			dues.append(nd)
			nd += r.period_days
	out.append_array(Economy.on_new_day(p, day))
	if r != null and not was_evicted and evicted(p, db):
		out.append({"kind": &"eviction"})
	if g.open:
		_pay_wages(p, db, dues, out)
	return out


static func _wage_of(db: GameData, h: Dictionary) -> int:
	return int(db.helper_profile(StringName(h["profile"])).get("wage", 0))


static func _pay_wages(p: PlayerState, db: GameData, dues: Array[int], out: Array[Dictionary]) -> void:
	var period: int = p.rent.period_days if p.rent != null else 7
	for h: Dictionary in p.gym.helpers:  # atrasados primero
		var owed: int = int(h.get("wage_unpaid", 0))
		if owed > 0 and p.add_money(-owed, &"gym_wage", "arrears:" + String(h["profile"])):
			h["wage_unpaid"] = 0
			out.append({"kind": &"wage_arrears_paid", "uid": int(h["uid"]), "amount": owed})
	for due: int in dues:
		for h: Dictionary in p.gym.helpers:
			if int(h.get("hired_day", 0)) > due - period:  # primera semana ya pagada al contratar
				continue
			var w: int = _wage_of(db, h)
			if p.add_money(-w, &"gym_wage", String(h["profile"])):
				out.append({"kind": &"wage", "uid": int(h["uid"]), "amount": w, "paid": true})
			else:
				h["wage_unpaid"] = int(h.get("wage_unpaid", 0)) + w
				out.append({"kind": &"wage", "uid": int(h["uid"]), "amount": w, "paid": false})
				out.append({"kind": &"strike", "uid": int(h["uid"])})


## Eventos de McSimulation.on_new_day: medalla "entregada" (Elegido no recibido en tu gimnasio): reputacion y contador.
static func on_mc_events(p: PlayerState, db: GameData, events: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in events:
		if e["kind"] != &"missed":
			continue
		var info: Dictionary = ElegidoSchedule.parse_visit_id(String(e["visit_id"]))
		if info.is_empty() or info["place"] != "gym":
			continue
		if ElegidoSchedule.visit_kind_at(db.elegidos_schedule(), "gym", int(info["cday"])) != "elegido":
			continue
		var delta: int = int(db.gym_cfg().get("rep", {}).get("given_medal", 0))
		_add_rep(p, delta)
		p.gym.medals_lost += 1
		out.append({"kind": &"medal_given", "visit_id": e["visit_id"], "rep": delta})
	return out
