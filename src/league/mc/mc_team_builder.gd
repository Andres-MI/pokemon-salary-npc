class_name McTeamBuilder
extends RefCounted
## Equipos de Elegidos/MC (puro): filtros sobre el roster de data/species, sin nombrar especies.
## Un filtro es AND de: types (alguno), min_spe, min_bst, max_bst, final_only, base_game (por defecto true).
## pool.filters es una lista (OR). Con pool.slot_per_filter el hueco i usa el filtro i % n.


static func matches(sp: Dictionary, flt: Dictionary) -> bool:
	if bool(flt.get("base_game", true)) and not bool(sp.get("in_base_game", false)):
		return false
	var bst: int = int(sp.get("bst", 0))
	if flt.has("min_bst") and bst < int(flt["min_bst"]):
		return false
	if flt.has("max_bst") and bst > int(flt["max_bst"]):
		return false
	if flt.has("min_spe") and int(sp.get("base_stats", {}).get("spe", 0)) < int(flt["min_spe"]):
		return false
	if bool(flt.get("final_only", false)) and not (sp.get("evolutions", []) as Array).is_empty():
		return false
	var types: Array = flt.get("types", [])
	if not types.is_empty():
		var ok: bool = false
		for t: Variant in sp.get("types", []):
			if types.has(t):
				ok = true
		if not ok:
			return false
	return true


## Especies (orden estable) que cumplen UNO de los filtros.
static func candidates(db: GameData, filters: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: String in db.species_ids():
		var sp: Dictionary = db.species(StringName(id))
		for f: Variant in filters:
			if matches(sp, f as Dictionary):
				out.append(StringName(id))
				break
	return out


## Roster completo del juego base (ultimo recurso).
static func base_roster(db: GameData) -> Array[StringName]:
	return candidates(db, [{}])


static func _without_max_bst(filters: Array) -> Array:
	var out: Array = []
	for f: Variant in filters:
		var c: Dictionary = (f as Dictionary).duplicate()
		c.erase("max_bst")
		out.append(c)
	return out


static func _share_type(db: GameData, id: StringName, used: Array) -> bool:
	for t: Variant in db.species(id).get("types", []):
		if used.has(t):
			return true
	return false


static func _pick_slot(db: GameData, pool_cfg: Dictionary, slot: int, picked: Array[StringName], used_types: Array,
		rng: RandomNumberGenerator) -> StringName:
	var filters: Array = pool_cfg.get("filters", [])
	var active: Array = filters
	if bool(pool_cfg.get("slot_per_filter", false)) and not filters.is_empty():
		active = [filters[slot % filters.size()]]
	var distinct: bool = bool(pool_cfg.get("distinct_types", false))
	var attempts: Array = [active, _without_max_bst(active), [{}]]
	for fl: Array in attempts:
		var pool: Array[StringName] = []
		for id: StringName in candidates(db, fl):
			if not picked.has(id) and not (distinct and _share_type(db, id, used_types)):
				pool.append(id)
		if pool.is_empty() and distinct:
			for id: StringName in candidates(db, fl):
				if not picked.has(id):
					pool.append(id)
		if pool.is_empty():
			continue
		var prefer: Array = pool_cfg.get("prefer", [])
		if not prefer.is_empty() and rng.randf() < float(pool_cfg.get("prefer_chance", 0.5)):
			var pref: Array[StringName] = []
			for id: StringName in pool:
				if prefer.has(String(id)):
					pref.append(id)
			if not pref.is_empty():
				pool = pref
		return pool[rng.randi_range(0, pool.size() - 1)]
	return &""


## Equipo [{species, level}] de `size` huecos sin repetidos. Si el roster se agota devuelve los que haya.
## `level` ya incluye level_mod (ver DifficultyModel.mon_level).
static func build(db: GameData, pool_cfg: Dictionary, size: int, level: int, rng: RandomNumberGenerator) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var picked: Array[StringName] = []
	var used_types: Array = []
	for slot: int in size:
		var id: StringName = _pick_slot(db, pool_cfg, slot, picked, used_types, rng)
		if id == &"":
			break
		picked.append(id)
		for t: Variant in db.species(id).get("types", []):
			used_types.append(t)
		out.append({"species": id, "level": level})
	return out


static func instantiate(db: GameData, specs: Array[Dictionary], rng: RandomNumberGenerator) -> Array[PokemonInstance]:
	var out: Array[PokemonInstance] = []
	for sp: Dictionary in specs:
		out.append(PokemonInstance.create(db, StringName(sp["species"]), int(sp["level"]), rng))
	return out


## Problemas de datos de un arquetipo: filtros con menos de `min_pool` especies. Vacio = valido.
static func validate(db: GameData, arch: Dictionary, min_pool: int = 8) -> PackedStringArray:
	var errs: PackedStringArray = []
	var filters: Array = arch.get("pool", {}).get("filters", [])
	if filters.is_empty():
		errs.append("%s: sin filtros" % arch.get("id", "?"))
	for i: int in filters.size():
		var n: int = candidates(db, [filters[i]]).size()
		if n < min_pool:
			errs.append("%s: filtro %d devuelve %d (< %d)" % [arch.get("id", "?"), i, n, min_pool])
	return errs
