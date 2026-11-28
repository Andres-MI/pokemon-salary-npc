class_name McNews
extends RefCounted
## Noticias y rumores del Elegido (puro): elige el id de dialogo segun fase y medallas, con variantes
## (id, id_b, id_c) por semilla y dia. Los textos viven en data/dialogue/elegidos_es.json; aqui solo ids y variables.


static func news_key(phase: StringName, medals: int) -> StringName:
	match phase:
		&"arriving":
			return &"dlg_news_llegada"
		&"hesperia":
			return &"dlg_news_hesperia"
		&"liga":
			return &"dlg_news_liga"
		&"crowned":
			return &"dlg_news_coronado"
	return &"dlg_news_medalla_1_3" if medals <= 3 else &"dlg_news_medalla_4_7"


## Cubo del rumor de los NPC: 0, 1_3, 4_7, 8, liga, campeon.
static func rumor_key(phase: StringName, medals: int) -> StringName:
	match phase:
		&"crowned":
			return &"dlg_rumor_campeon"
		&"liga":
			return &"dlg_rumor_liga"
		&"hesperia":
			return &"dlg_rumor_8"
	if medals <= 0:
		return &"dlg_rumor_0"
	return &"dlg_rumor_1_3" if medals <= 3 else &"dlg_rumor_4_7"


## Base + variantes (_b, _c) que existan en la tabla.
static func variants(texts: Dictionary, key: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for suffix: String in ["", "_b", "_c"]:
		var id := StringName(String(key) + suffix)
		if texts.has(String(id)):
			out.append(id)
	return out


## Variante elegida de forma estable por (seed, dia, clave). Sin variantes en la tabla: la propia clave.
static func pick(texts: Dictionary, key: StringName, rng_seed: int, day: int) -> StringName:
	var v: Array[StringName] = variants(texts, key)
	if v.is_empty():
		return key
	return v[McSimulation.rng_for(rng_seed, day, key).randi_range(0, v.size() - 1)]


## Variables de los textos: {name} {archetype} {badges} {day} {cycle}.
static func vars_for(info: Dictionary, db: GameData) -> Dictionary:
	var w: Dictionary = info.get("elegido", {})
	var arch: Dictionary = db.mc(StringName(w.get("archetype", "")))
	return {"name": String(w.get("name", "")), "archetype": String(arch.get("name_es", "")), "badges": int(info.get("medals", 0)),
		"day": int(info.get("cday", 0)) + 1, "cycle": int(info.get("cycle", 0)) + 1}


## Estado para la pausa/tablon (McSimulation.cycle_info) -> {badges, day, cycles_day, phase, crowned}.
static func status(info: Dictionary) -> Dictionary:
	return {"badges": int(info["medals"]), "day": int(info["cday"]) + 1, "phase": info["phase"], "crowned": info["phase"] == &"crowned"}


## Titulares recientes (mas nuevo primero): [{day, id, vars}]. Un titular por dia con novedad
## (nuevo ciclo, medalla, Hesperia, Liga, coronacion), mirando atras hasta `limit` titulares o un ciclo.
static func headlines(s: McState, db: GameData, day: int, texts: Dictionary, limit: int) -> Array[Dictionary]:
	var sched: Dictionary = db.elegidos_schedule()
	var out: Array[Dictionary] = []
	var d: int = day
	while d >= 0 and out.size() < limit and d > day - 2 * ElegidoSchedule.cycle_days(sched):
		var cday: int = ElegidoSchedule.cday_of(sched, d)
		var key: StringName = &""
		if cday == 0:
			key = &"dlg_news_llegada" if ElegidoSchedule.cycle_of(sched, d) == 0 else &"dlg_news_nuevo"
		elif ElegidoSchedule.has_day(sched.get("medal_day", []), cday) or cday == int((sched.get("hesperia_days", [14]) as Array)[0]) \
				or cday == int(sched.get("liga_from", 16)) or cday == int(sched.get("crown_day", 20)):
			key = news_key(ElegidoSchedule.phase(sched, cday), ElegidoSchedule.medals(sched, cday))
		if key != &"":
			var info: Dictionary = McSimulation.cycle_info(s, db, d)
			out.append({"day": d, "id": pick(texts, key, s.rng_seed, d), "vars": vars_for(info, db)})
		d -= 1
	return out


## Filas del historial para el tablon: [{cycle, archetype, name, medals, crowned, wins, results: [{id, result}]}].
static func history_rows(s: McState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for h: Dictionary in s.history:
		var rows: Array[Dictionary] = []
		var wins: int = 0
		var ids: Array = (h.get("results", {}) as Dictionary).keys()
		ids.sort_custom(func(a: Variant, b: Variant) -> bool:  # por dia de ciclo, no alfabetico
			return int(ElegidoSchedule.parse_visit_id(String(a)).get("cday", 0)) < int(ElegidoSchedule.parse_visit_id(String(b)).get("cday", 0)))
		for id: Variant in ids:
			var r: String = String(h["results"][id])
			wins += int(r == "win")
			rows.append({"id": String(id), "result": r})
		out.append({"cycle": int(h["cycle"]), "archetype": String(h.get("archetype", "")), "name": String(h.get("name", "")),
			"medals": int(h.get("medals", 0)), "crowned": bool(h.get("crowned", false)), "wins": wins, "results": rows})
	return out


## Proxima visita conocida desde `day` (franja `slot`; hoy cuenta si aun no ha pasado y sigue abierta):
## {place: "ruta3"|"ayto", day, cday, kind, name} o {}. Mira hasta el final del ciclo siguiente.
static func next_visit(s: McState, db: GameData, day: int, slot: StringName) -> Dictionary:
	var sched: Dictionary = db.elegidos_schedule()
	var slots: Array = sched.get("visits", {}).get("ruta3", {}).get("slots", [])
	for d: int in range(day, day + ElegidoSchedule.cycle_days(sched) + 1):
		var cycle: int = ElegidoSchedule.cycle_of(sched, d)
		var cday: int = ElegidoSchedule.cday_of(sched, d)
		for place: String in ["ruta3", "ayto"]:
			var kind: String = ElegidoSchedule.visit_kind_at(sched, place, cday)
			if kind == "":
				continue
			var vid: String = ElegidoSchedule.visit_id(cycle, place, cday)
			if place == "ayto" and not McSimulation.appearance_at(s, db, d, &"manana", &"ayuntamiento").is_empty() \
					and bool(McSimulation.appearance_at(s, db, d, &"manana", &"ayuntamiento").get("done", false)):
				continue
			if s.is_done(vid) or (d == day and place == "ruta3" and not slots.has(String(slot))):
				continue
			return {"place": place, "day": d, "cday": cday, "kind": kind, "name": String(McSimulation.who(s, db, cycle, kind).get("name", ""))}
	return {}


## Fila del ciclo en curso con el mismo formato que history_rows (sin coronar): resultados de lo ya resuelto.
static func current_row(s: McState, db: GameData, day: int) -> Dictionary:
	var info: Dictionary = McSimulation.cycle_info(s, db, day)
	var w: Dictionary = info.get("elegido", {})
	var rows: Array[Dictionary] = []
	var wins: int = 0
	var prefix: String = "c%d:" % int(info["cycle"])
	var ids: Array = []
	for k: Variant in s.results.keys():
		if String(k).begins_with(prefix):
			ids.append(String(k))
	ids.sort_custom(func(a: String, b: String) -> bool:
		return int(ElegidoSchedule.parse_visit_id(a).get("cday", 0)) < int(ElegidoSchedule.parse_visit_id(b).get("cday", 0)))
	for id: String in ids:
		var r: String = String(s.results[id])
		wins += int(r == "win")
		rows.append({"id": id, "result": r})
	return {"cycle": int(info["cycle"]), "archetype": String(w.get("archetype", "")), "name": String(w.get("name", "")),
		"medals": int(info["medals"]), "crowned": false, "wins": wins, "results": rows, "current": true}


## Primera letra en mayuscula (los nombres como "el de la gorra" abren frase en titulares y rumores).
static func capitalize(text: String) -> String:
	return text.substr(0, 1).to_upper() + text.substr(1) if text != "" else text
