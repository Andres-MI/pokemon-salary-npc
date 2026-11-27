class_name SaveCodec
extends RefCounted
## Formato del guardado (puro): version, migraciones y validacion. Sin E/S.

const VERSION := 2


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
		v += 1
		out["version"] = v
	return out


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
	for k: String in ["class_id", "gender", "money", "bag", "party", "box", "reputation", "world", "calendar", "ledger", "rent"]:
		if not pd.has(k):
			errs.append("player sin %s" % k)
	if not errs.is_empty():
		return errs
	if not (pd["party"] is Array) or (pd["party"] as Array).is_empty():
		errs.append("equipo vacio")
	if not (pd["box"] is Array) or not (pd["bag"] is Dictionary):
		errs.append("box/bag con tipo invalido")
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
