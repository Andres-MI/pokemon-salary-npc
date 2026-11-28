class_name SaveCodec
extends RefCounted
## Formato del guardado (puro): version, migraciones y validacion. Sin E/S.

const VERSION := 4


static func encode(player: PlayerState, saved_at: int = 0) -> Dictionary:
	return {"version": VERSION, "saved_at": saved_at, "player": player.to_dict()}


## Sube el diccionario de version en version hasta VERSION. Las versiones futuras o ausentes no se tocan.
static func migrate(d: Dictionary, cfg_calendar: Dictionary = {}) -> Dictionary:
	var out: Dictionary = d.duplicate(true)
	var v: int = int(out.get("version", 0)) if out.get("version") is int or out.get("version") is float else 0
	while v >= 1 and v < VERSION:
		match v:
			1:  # v1 -> v2: calendario inicial, libro vacio, sin alquiler
				var pl: Variant = out.get("player")
				if pl is Dictionary:
					var st: Dictionary = cfg_calendar.get("start", {})
					var day: int = int(st.get("day_index", 0))
					pl["calendar"] = {"day_index": day, "slot": int(st.get("slot", 0)), "points": 0}
					pl["ledger"] = {"day": day, "entries": []}
					pl["rent"] = {}
					pl["counters"] = {}
			2:  # v2 -> v3: Elegidos por ciclos; un elegido_beaten previo cuenta como victoria del ciclo 0 (sin repetir el +8)
				var pl2: Variant = out.get("player")
				if pl2 is Dictionary:
					pl2["elegidos"] = _elegidos_from_v2(pl2, int(out.get("saved_at", 0)))
			3:  # v3 -> v4: gimnasio cerrado y uid secuencial a cada Pokemon (equipo y luego PC)
				var pl3: Variant = out.get("player")
				if pl3 is Dictionary:
					pl3["gym"] = GymState.new().to_dict()
					pl3["next_uid"] = _assign_uids(pl3)
		v += 1
		out["version"] = v
	return out


## uid 1..n a party y box (conserva los ya puestos). Devuelve el siguiente libre.
static func _assign_uids(pl: Dictionary) -> int:
	var next: int = 1
	for key: String in ["party", "box"]:
		for m: Variant in pl.get(key, []):
			if m is Dictionary and int((m as Dictionary).get("uid", 0)) >= next:
				next = int(m["uid"]) + 1
	for key: String in ["party", "box"]:
		for m: Variant in pl.get(key, []):
			if m is Dictionary and int((m as Dictionary).get("uid", 0)) <= 0:
				(m as Dictionary)["uid"] = next
				next += 1
	return next


## Estado inicial de `elegidos` al migrar: seed derivado de saved_at y class_id.
static func _elegidos_from_v2(pl: Dictionary, saved_at: int) -> Dictionary:
	var e: Dictionary = {"seed": McSimulation.derive_seed(saved_at, String(pl.get("class_id", ""))), "losses_streak": 0,
		"visits_done": [], "results": {}, "history": [], "rep_cycle": {"cycle": 0, "gained": 0}}
	var flags: Variant = (pl.get("world", {}) as Dictionary).get("flags", {})
	if flags is Dictionary and (flags as Dictionary).has("elegido_beaten"):
		e["visits_done"] = ["c0:ruta3:2"]
		e["results"] = {"c0:ruta3:2": "win"}
		e["rep_cycle"] = {"cycle": 0, "gained": 8}
	return e


## Lista de problemas; vacia = valido.
static func validate(d: Dictionary) -> PackedStringArray:
	var errs: PackedStringArray = []
	if not (d.get("version") is int or d.get("version") is float):
		errs.append("falta version")
		return errs
	var v: int = int(d["version"])
	if v != VERSION:
		errs.append("version no soportada: %d" % v)
		return errs
	var p: Variant = d.get("player")
	if not (p is Dictionary):
		errs.append("falta player")
		return errs
	var pd: Dictionary = p
	for k: String in ["class_id", "gender", "money", "bag", "party", "box", "reputation", "world", "calendar", "ledger", "rent", "elegidos", "gym"]:
		if not pd.has(k):
			errs.append("player sin %s" % k)
	if not errs.is_empty():
		return errs
	if not (pd["party"] is Array) or (pd["party"] as Array).is_empty():
		errs.append("equipo vacio")
	if not (pd["box"] is Array) or not (pd["bag"] is Dictionary):
		errs.append("box/bag con tipo invalido")
	if not (pd["elegidos"] is Dictionary):
		errs.append("elegidos invalido")
	if not (pd["gym"] is Dictionary):
		errs.append("gym invalido")
	if not (pd["world"] is Dictionary):
		errs.append("world invalido")
	else:
		var w: Dictionary = pd["world"]
		if String(w.get("map_id", "")) == "" or not (w.get("cell") is Array) or (w["cell"] as Array).size() != 2:
			errs.append("world sin mapa/casilla")
	return errs


## Diccionario validado -> PlayerState.
static func decode(d: Dictionary, db: GameData) -> PlayerState:
	return PlayerState.from_dict(d["player"], db)
