class_name ElegidoSchedule
extends RefCounted
## Calendario del Elegido (puro): ciclo de 21 dias, medallas, fases, visitas. sched = data/elegidos/schedule.json.

const PHASES: Array[StringName] = [&"arriving", &"touring", &"hesperia", &"liga", &"crowned"]


## Array.has con enteros del JSON (floats): compara por valor.
static func has_day(days: Array, d: int) -> bool:
	for x: Variant in days:
		if int(x) == d:
			return true
	return false


static func cycle_days(sched: Dictionary) -> int:
	return int(sched.get("cycle_days", 21))


static func cycle_of(sched: Dictionary, day_index: int) -> int:
	return maxi(0, day_index) / cycle_days(sched)


static func cday_of(sched: Dictionary, day_index: int) -> int:
	return maxi(0, day_index) % cycle_days(sched)


static func day_of(sched: Dictionary, cycle: int, cday: int) -> int:
	return cycle * cycle_days(sched) + cday


static func medals(sched: Dictionary, cday: int) -> int:
	var hes: Array = sched.get("hesperia_days", [14, 15])
	if cday >= int(hes[0]):
		return 8
	var n: int = 0
	for d: Variant in sched.get("medal_day", []):
		if int(d) <= cday:
			n += 1
	return mini(n, 7)


static func phase(sched: Dictionary, cday: int) -> StringName:
	if cday >= int(sched.get("crown_day", 20)):
		return &"crowned"
	if cday >= int(sched.get("liga_from", 16)):
		return &"liga"
	if cday >= int((sched.get("hesperia_days", [14, 15]) as Array)[0]):
		return &"hesperia"
	if cday == 0:
		return &"arriving"
	return &"touring"


## Tipo de visita de un lugar ("ruta3" | "ayto" | "gym") en un dia de ciclo: "elegido" | "mc" | "" (maximo 1 por dia).
static func visit_kind_at(sched: Dictionary, place: String, cday: int) -> String:
	var v: Dictionary = sched.get("visits", {})
	var key: String = {"ayto": "ayuntamiento", "gym": "gimnasio"}.get(place, place)
	var row: Dictionary = v.get(key, {})
	if has_day(row.get("elegido", []), cday):
		return "elegido"
	if has_day(row.get("mc", []), cday):
		return "mc"
	return ""


static func visit_id(cycle: int, place: String, cday: int) -> String:
	return "c%d:%s:%d" % [cycle, place, cday]


## "c3:ruta3:6" -> {cycle, place, cday}; {} si no es valido.
static func parse_visit_id(id: String) -> Dictionary:
	var p: PackedStringArray = id.split(":")
	if p.size() != 3 or not p[0].begins_with("c") or not p[0].substr(1).is_valid_int() or not p[2].is_valid_int():
		return {}
	return {"cycle": p[0].substr(1).to_int(), "place": p[1], "cday": p[2].to_int()}
