class_name McSimulation
extends RefCounted
## Elegidos/MC por ciclos (puro y determinista). Todo sale de (rng_seed, dia): mismo seed y dia -> mismo
## arquetipo, nombre y equipo. El RNG usa mezcla entera propia (no hash() del motor).


# ---------------------------------------------------------------- RNG determinista

static func _lsr(x: int, n: int) -> int:
	return (x >> n) & ((1 << (64 - n)) - 1)


## splitmix64.
static func mix(x: int) -> int:
	var z: int = x + (-7046029254386353131)
	z = (z ^ _lsr(z, 30)) * (-4658895280553007687)
	z = (z ^ _lsr(z, 27)) * (-7723592293110705685)
	return z ^ _lsr(z, 31)


## FNV-1a de 64 bits sobre UTF-8.
static func text_hash(s: String) -> int:
	var h: int = -3750763034362895579
	for b: int in s.to_utf8_buffer():
		h = (h ^ b) * 0x100000001b3
	return h


static func derive_seed(base: int, label: String) -> int:
	return mix(base ^ text_hash(label))


static func rng_for(seed_value: int, day: int, salt: StringName) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = mix(seed_value ^ mix(day ^ mix(text_hash(String(salt)))))
	return r


# ---------------------------------------------------------------- quien es quien en cada ciclo

static func _weighted(ids: Array, db: GameData, rng: RandomNumberGenerator) -> StringName:
	var total: float = 0.0
	for id: Variant in ids:
		total += maxf(0.0, float(db.mc(StringName(id)).get("weight", 0)))
	if ids.is_empty() or total <= 0.0:
		return &""
	var r: float = rng.randf() * total
	for id: Variant in ids:
		r -= maxf(0.0, float(db.mc(StringName(id)).get("weight", 0)))
		if r < 0.0:
			return StringName(id)
	return StringName(ids[ids.size() - 1])


## Arquetipo del Elegido del ciclo: ciclo 0 = first_cycle_archetype; luego sorteo por peso sin repetir el anterior.
static func archetype_for(s: McState, db: GameData, cycle: int) -> StringName:
	var sched: Dictionary = db.elegidos_schedule()
	for c: int in range(0, cycle + 1):
		if s._arch_cache.has(c):
			continue
		var pick: StringName = &""
		if c == 0:
			pick = StringName(sched.get("first_cycle_archetype", ""))
			if db.mc(pick).is_empty():
				pick = &""
		if pick == &"":
			var prev: StringName = s._arch_cache.get(c - 1, &"") as StringName
			var ids: Array = []
			for id: String in db.mc_ids():
				if StringName(id) != prev and float(db.mc(StringName(id)).get("weight", 0)) > 0.0:
					ids.append(id)
			pick = _weighted(ids, db, rng_for(s.rng_seed, c, &"arch"))
			if pick == &"":
				pick = prev
		s._arch_cache[c] = pick
	return s._arch_cache[cycle]


## Arquetipo del MC secundario: no clasico y distinto del Elegido; "" si no hay.
static func mc_archetype_for(s: McState, db: GameData, cycle: int) -> StringName:
	var elegido: StringName = archetype_for(s, db, cycle)
	var ids: Array = []
	for id: String in db.mc_ids():
		var row: Dictionary = db.mc(StringName(id))
		if StringName(id) != elegido and not bool(row.get("classic", false)) and float(row.get("weight", 0)) > 0.0:
			ids.append(id)
	return _weighted(ids, db, rng_for(s.rng_seed, cycle, &"mc"))


## {archetype, name, sprite, exam_skill} de un rol ("elegido" | "mc") en un ciclo.
static func who(s: McState, db: GameData, cycle: int, role: String) -> Dictionary:
	var arch: StringName = archetype_for(s, db, cycle) if role == "elegido" else mc_archetype_for(s, db, cycle)
	if arch == &"":
		return {}
	var row: Dictionary = db.mc(arch)
	var rng: RandomNumberGenerator = rng_for(s.rng_seed, cycle, StringName("who_" + role))
	var names: Array = db.dialogue(&"elegidos_es").get("names", {}).get(String(row.get("names_key", arch)), [])
	var sprites: Array = row.get("sprites", [])
	var nm: String = String(names[rng.randi_range(0, names.size() - 1)]) if not names.is_empty() else String(row.get("name_es", arch))
	var sp: String = String(sprites[rng.randi_range(0, sprites.size() - 1)]) if not sprites.is_empty() else ""
	return {"archetype": arch, "name": nm, "sprite": sp, "exam_skill": float(row.get("exam_skill", 0.5))}


## Estado derivado de un dia: {cycle, cday, phase, medals, m, elegido: who, mc: who}.
static func cycle_info(s: McState, db: GameData, day: int) -> Dictionary:
	var sched: Dictionary = db.elegidos_schedule()
	var cycle: int = ElegidoSchedule.cycle_of(sched, day)
	var cday: int = ElegidoSchedule.cday_of(sched, day)
	var med: int = ElegidoSchedule.medals(sched, cday)
	return {"cycle": cycle, "cday": cday, "phase": ElegidoSchedule.phase(sched, cday), "medals": med,
		"m": DifficultyModel.band(med), "elegido": who(s, db, cycle, "elegido"), "mc": who(s, db, cycle, "mc")}


# ---------------------------------------------------------------- visitas

static func _app(s: McState, db: GameData, cycle: int, cday: int, place: String, kind: String) -> Dictionary:
	var sched: Dictionary = db.elegidos_schedule()
	var w: Dictionary = who(s, db, cycle, kind)
	if w.is_empty():
		return {}
	var med: int = ElegidoSchedule.medals(sched, cday)
	var id: String = ElegidoSchedule.visit_id(cycle, place, cday)
	var out: Dictionary = w.duplicate()
	out.merge({"visit_id": id, "kind": kind, "place": place, "cycle": cycle, "cday": cday,
		"day": ElegidoSchedule.day_of(sched, cycle, cday), "medals": med, "m": DifficultyModel.band(med), "done": s.is_done(id)})
	return out


static func _ayto_done(s: McState, cycle: int) -> bool:
	for id: String in s.visits_done:
		if id.begins_with("c%d:ayto:" % cycle):
			return true
	return false


## Ya se resolvio la visita del gimnasio de ese tipo en el ciclo (o, para el Elegido, la tomaste en el Ayuntamiento).
static func _gym_done(s: McState, sched: Dictionary, cycle: int, kind: String) -> bool:
	if kind == "elegido" and _ayto_done(s, cycle):
		return true
	for id: String in s.visits_done:
		var info: Dictionary = ElegidoSchedule.parse_visit_id(id)
		if not info.is_empty() and int(info["cycle"]) == cycle and info["place"] == "gym" \
				and ElegidoSchedule.visit_kind_at(sched, "gym", int(info["cday"])) == kind:
			return true
	return false


## Visita presente ahora: place "ruta3" (manana/tarde), "ayuntamiento" (al empezar tu turno) o "gimnasio" (tu jornada). {} si no hay.
## La visita resuelta sale con done=true (quien llame decide ignorarla).
static func appearance_at(s: McState, db: GameData, day: int, slot: StringName, place: StringName) -> Dictionary:
	var sched: Dictionary = db.elegidos_schedule()
	var cycle: int = ElegidoSchedule.cycle_of(sched, day)
	var cday: int = ElegidoSchedule.cday_of(sched, day)
	if place == &"ruta3":
		var slots: Array = sched.get("visits", {}).get("ruta3", {}).get("slots", [])
		if not slots.has(String(slot)):
			return {}
		var kind: String = ElegidoSchedule.visit_kind_at(sched, "ruta3", cday)
		return {} if kind == "" else _app(s, db, cycle, cday, "ruta3", kind)
	if place == &"gimnasio":
		var gslots: Array = sched.get("visits", {}).get("gimnasio", {}).get("slots", [])
		if not gslots.has(String(slot)):
			return {}
		var gkind: String = ElegidoSchedule.visit_kind_at(sched, "gym", cday)
		if gkind == "":
			return {}
		var gapp: Dictionary = _app(s, db, cycle, cday, "gym", gkind)
		if not gapp.is_empty() and _gym_done(s, sched, cycle, gkind):
			gapp["done"] = true
		return gapp
	if place == &"ayuntamiento":
		if ElegidoSchedule.visit_kind_at(sched, "ayto", cday) != "elegido":
			return {}
		var app: Dictionary = _app(s, db, cycle, cday, "ayto", "elegido")
		if not app.is_empty() and _ayto_done(s, cycle):
			app["done"] = true
		return app
	return {}


## Visita a partir de su id ("c3:ruta3:6"), aunque ya este resuelta (reanudar la cutscene tras el combate). {} si no es valida.
static func app_from_id(s: McState, db: GameData, visit_id: String) -> Dictionary:
	var info: Dictionary = ElegidoSchedule.parse_visit_id(visit_id)
	if info.is_empty():
		return {}
	var kind: String = ElegidoSchedule.visit_kind_at(db.elegidos_schedule(), String(info["place"]), int(info["cday"]))
	return {} if kind == "" else _app(s, db, int(info["cycle"]), int(info["cday"]), String(info["place"]), kind)


## Contexto del turno de examen para ExamShift.start: {app: visita del Elegido o {}, skin: aspirante MC o {}, skin_chance}.
static func exam_context(s: McState, db: GameData, day: int) -> Dictionary:
	var sched: Dictionary = db.elegidos_schedule()
	var cycle: int = ElegidoSchedule.cycle_of(sched, day)
	var app: Dictionary = appearance_at(s, db, day, &"manana", &"ayuntamiento")
	if not app.is_empty() and not bool(app["done"]):
		return {"app": app, "skin": {}, "skin_chance": 0.0}
	var skin: Dictionary = who(s, db, cycle, "mc")
	var sid: String = "c%d:ayto_mc" % cycle
	if skin.is_empty() or s.is_done(sid):
		return {"app": {}, "skin": {}, "skin_chance": 0.0}
	skin["visit_id"] = sid
	return {"app": {}, "skin": skin, "skin_chance": float(sched.get("visits", {}).get("ayuntamiento", {}).get("mc_chance", 0.0))}


## RNG del equipo de una visita: reintentar (o recargar) da el mismo equipo.
static func team_rng(s: McState, app: Dictionary) -> RandomNumberGenerator:
	return rng_for(s.rng_seed, int(app.get("day", 0)), StringName("team:" + String(app.get("visit_id", ""))))


## Resuelve una visita: la marca, actualiza racha (solo ruta3), resultados y reputacion.
## Devuelve {rep, first, kind, place, duplicate}. El premio en dinero lo paga BattleOutcome (prize_money).
static func record_visit(s: McState, db: GameData, visit_id: String, won: bool) -> Dictionary:
	var info: Dictionary = ElegidoSchedule.parse_visit_id(visit_id)
	var out: Dictionary = {"rep": 0, "first": false, "kind": "", "place": "", "duplicate": false}
	if info.is_empty():
		return out
	if s.is_done(visit_id):
		out["duplicate"] = true
		return out
	var sched: Dictionary = db.elegidos_schedule()
	var cfg: Dictionary = db.elegidos_cfg()
	var rep: Dictionary = cfg.get("reputation", {})
	var cycle: int = int(info["cycle"])
	var place: String = String(info["place"])
	var kind: String = ElegidoSchedule.visit_kind_at(sched, place, int(info["cday"]))
	out["kind"] = kind
	out["place"] = place
	s.visits_done.append(visit_id)
	s.results[visit_id] = "win" if won else "loss"
	if place != "ruta3" and place != "gym":
		return out
	s.losses_streak = DifficultyModel.next_streak(s.losses_streak, won)
	if int(s.rep_cycle["cycle"]) != cycle:
		s.rep_cycle = {"cycle": cycle, "gained": 0}
	if not won:
		out["rep"] = int(rep.get("loss", 1))  # "aguantar": una vez por visita, fuera del tope
		return out
	var gain: int = int(rep.get("win_mc", 2))
	if kind == "elegido":
		out["first"] = not _had_elegido_win(s, sched, cycle, visit_id)
		gain = int(rep.get("win_first_of_cycle", 8)) if out["first"] else int(rep.get("win", 4))
	gain = clampi(int(rep.get("cycle_cap", 16)) - int(s.rep_cycle["gained"]), 0, gain)
	s.rep_cycle["gained"] = int(s.rep_cycle["gained"]) + gain
	out["rep"] = gain
	return out


static func _had_elegido_win(s: McState, sched: Dictionary, cycle: int, except_id: String) -> bool:
	for id: Variant in s.results:
		if String(id) == except_id or String(s.results[id]) != "win":
			continue
		var info: Dictionary = ElegidoSchedule.parse_visit_id(String(id))
		if not info.is_empty() and int(info["cycle"]) == cycle and (info["place"] == "ruta3" or info["place"] == "gym") \
				and ElegidoSchedule.visit_kind_at(sched, String(info["place"]), int(info["cday"])) == "elegido":
			return true
	return false


# ---------------------------------------------------------------- avance diario

## Llamar una vez por dia que amanece (`day` = el nuevo dia; `gym_open` = tu gimnasio esta abierto). Eventos:
## {kind: &"missed", visit_id} {kind: &"badge", n, cycle} {kind: &"crowned", cycle} {kind: &"cycle_end", cycle, archetype, name} {kind: &"new_mc", cycle, archetype, name}
static func on_new_day(s: McState, db: GameData, day: int, gym_open: bool = false) -> Array[Dictionary]:
	var events: Array[Dictionary] = []
	var sched: Dictionary = db.elegidos_schedule()
	var cycle: int = ElegidoSchedule.cycle_of(sched, day)
	var cday: int = ElegidoSchedule.cday_of(sched, day)
	if day > 0:  # el dia que acaba de terminar
		var py: int = day - 1
		var pc: int = ElegidoSchedule.cycle_of(sched, py)
		var pd: int = ElegidoSchedule.cday_of(sched, py)
		var vid: String = ""
		if ElegidoSchedule.visit_kind_at(sched, "ruta3", pd) != "":
			vid = ElegidoSchedule.visit_id(pc, "ruta3", pd)
		elif gym_open:  # con gimnasio abierto las visitas son tuyas (ver appearance_at "gimnasio")
			var gk: String = ElegidoSchedule.visit_kind_at(sched, "gym", pd)
			var glast: Array = sched.get("visits", {}).get("gimnasio", {}).get(gk, [])
			if gk != "" and pd == int(glast.back()) and not _gym_done(s, sched, pc, gk):
				vid = ElegidoSchedule.visit_id(pc, "gym", pd)
		elif pd == int((sched.get("visits", {}).get("ayuntamiento", {}).get("elegido", [0, 0]) as Array).back()) \
				and not _ayto_done(s, pc):
			vid = ElegidoSchedule.visit_id(pc, "ayto", pd)
		if vid != "" and not s.is_done(vid) and not s.results.has(vid):
			s.results[vid] = "missed"
			events.append({"kind": &"missed", "visit_id": vid})
	if ElegidoSchedule.has_day(sched.get("medal_day", []), cday):
		events.append({"kind": &"badge", "n": ElegidoSchedule.medals(sched, cday), "cycle": cycle})
	elif cday == int((sched.get("hesperia_days", [14]) as Array)[0]):
		events.append({"kind": &"badge", "n": 8, "cycle": cycle})
	if cday == int(sched.get("crown_day", 20)):
		events.append({"kind": &"crowned", "cycle": cycle})
	var closed: int = _close_cycles(s, db, cycle, events)
	if closed > 0:
		var w: Dictionary = who(s, db, cycle, "elegido")
		events.append({"kind": &"new_mc", "cycle": cycle, "archetype": w.get("archetype", &""), "name": w.get("name", "")})
	return events


## Mueve al historial los ciclos anteriores a `current` que aun no estan. Devuelve cuantos cerro.
static func _close_cycles(s: McState, db: GameData, current: int, events: Array[Dictionary]) -> int:
	var sched: Dictionary = db.elegidos_schedule()
	var have: Dictionary = {}
	for h: Dictionary in s.history:
		have[int(h["cycle"])] = true
	var first: int = 0
	if not s.history.is_empty():
		first = int(s.history.back()["cycle"]) + 1
	var n: int = 0
	for c: int in range(first, current):
		if have.has(c):
			continue
		var w: Dictionary = who(s, db, c, "elegido")
		var res: Dictionary = {}
		var prefix: String = "c%d:" % c
		for k: Variant in s.results.keys():
			if String(k).begins_with(prefix):
				res[String(k)] = s.results[k]
				s.results.erase(k)
		for i: int in range(s.visits_done.size() - 1, -1, -1):
			if s.visits_done[i].begins_with(prefix):
				s.visits_done.remove_at(i)
		s.history.append({"cycle": c, "archetype": String(w.get("archetype", "")), "name": String(w.get("name", "")),
			"medals": ElegidoSchedule.medals(sched, ElegidoSchedule.cycle_days(sched) - 1), "crowned": true, "results": res})
		events.append({"kind": &"cycle_end", "cycle": c, "archetype": w.get("archetype", &""), "name": w.get("name", "")})
		n += 1
	return n


## Marca el aspirante MC (solo piel) del ciclo como ya usado.
static func mark_exam_skin(s: McState, visit_id: String) -> void:
	if not s.is_done(visit_id):
		s.visits_done.append(visit_id)
