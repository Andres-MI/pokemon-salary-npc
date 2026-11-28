class_name Calendar
extends RefCounted
## Calendario por acciones (puro, serializable). Vive en PlayerState. cfg = data/balance/calendar.json.
## day_index 0 = Lunes, Primavera 1. slot = indice en cfg.slots. points = puntos de accion de la franja.

var day_index: int = 0
var slot: int = 0
var points: int = 0


static func from_cfg(cfg: Dictionary) -> Calendar:
	var c := Calendar.new()
	var st: Dictionary = cfg.get("start", {})
	c.day_index = int(st.get("day_index", 0))
	c.slot = int(st.get("slot", 0))
	return c


static func _per_slot(cfg: Dictionary) -> int:
	return maxi(1, int(cfg.get("points_per_slot", 12)))


static func _slot_count(cfg: Dictionary) -> int:
	return maxi(1, (cfg.get("slots", []) as Array).size())


## Suma los puntos de una accion (combat, warp, heal, shop; otras = 0). Si se llena la franja
## pasa a la siguiente con el sobrante. La noche llena NO avanza: ver forced_sleep_due().
## Devuelve {"slot_changed": bool}.
func advance(action: StringName, cfg: Dictionary) -> Dictionary:
	points += int(cfg.get("points", {}).get(String(action), 0))
	var changed: bool = false
	if points >= _per_slot(cfg) and slot < _slot_count(cfg) - 1:
		slot += 1
		points -= _per_slot(cfg)
		changed = true
	return {"slot_changed": changed}


## Noche llena: hay que dormir a la fuerza (si cfg.forced_sleep).
func forced_sleep_due(cfg: Dictionary) -> bool:
	return bool(cfg.get("forced_sleep", true)) and slot >= _slot_count(cfg) - 1 and points >= _per_slot(cfg)


## Turno de trabajo: consume la franja actual entera.
func consume_slot(cfg: Dictionary) -> void:
	slot = mini(slot + 1, _slot_count(cfg) - 1)
	points = 0


## Dormir: manana del dia siguiente.
func sleep() -> void:
	day_index += 1
	slot = 0
	points = 0


func weekday(cfg: Dictionary) -> int:
	return day_index % maxi(1, int(cfg.get("week_len", 7)))


func day_of_month(cfg: Dictionary) -> int:
	return day_index % (maxi(1, int(cfg.get("season_len_days", 28)))) + 1


func season(cfg: Dictionary) -> int:
	var names: Array = cfg.get("season_names_es", [])
	return (day_index / maxi(1, int(cfg.get("season_len_days", 28)))) % maxi(1, names.size())


func slot_id(cfg: Dictionary) -> StringName:
	var ids: Array = cfg.get("slots", [])
	return StringName(ids[slot]) if slot >= 0 and slot < ids.size() else &""


## "Lunes 3 de Primavera - Tarde".
func date_text(cfg: Dictionary) -> String:
	return "%s - %s" % [day_text(cfg), _name(cfg, "slot_names_es", slot)]


## "Lunes 3 de Primavera".
func day_text(cfg: Dictionary) -> String:
	return "%s %d de %s" % [_name(cfg, "weekday_names_es", weekday(cfg)), day_of_month(cfg), _name(cfg, "season_names_es", season(cfg))]


## Variables de dialogo de la fecha: weekday, day, season, period, next_weekday, next_day.
func text_vars(cfg: Dictionary) -> Dictionary:
	var nxt := Calendar.new()
	nxt.day_index = day_index + 1
	return {"weekday": _name(cfg, "weekday_names_es", weekday(cfg)), "day": day_of_month(cfg),
		"season": _name(cfg, "season_names_es", season(cfg)), "period": _name(cfg, "slot_names_es", slot),
		"next_weekday": _name(cfg, "weekday_names_es", nxt.weekday(cfg)), "next_day": nxt.day_of_month(cfg)}


## Texto corto de un dia cualquiera: "Martes 4".
static func short_day_text(cfg: Dictionary, day: int) -> String:
	var c := Calendar.new()
	c.day_index = day
	return "%s %d" % [_name(cfg, "weekday_names_es", c.weekday(cfg)), c.day_of_month(cfg)]


static func _name(cfg: Dictionary, key: String, i: int) -> String:
	var names: Array = cfg.get(key, [])
	return String(names[i]) if i >= 0 and i < names.size() else ""


## Edificio cerrado hoy (cfg.closed_weekdays[building] contiene el dia de la semana).
func is_closed(building: String, cfg: Dictionary) -> bool:
	for d: Variant in cfg.get("closed_weekdays", {}).get(building, []):
		if int(d) == weekday(cfg):
			return true
	return false


func to_dict() -> Dictionary:
	return {"day_index": day_index, "slot": slot, "points": points}


static func from_dict(d: Dictionary) -> Calendar:
	var c := Calendar.new()
	c.day_index = maxi(0, int(d.get("day_index", 0)))
	c.slot = clampi(int(d.get("slot", 0)), 0, 2)
	c.points = maxi(0, int(d.get("points", 0)))
	return c
