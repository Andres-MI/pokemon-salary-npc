class_name GymRules
extends RefCounted
## Reglas de composicion del equipo de gimnasio (estatico, puro). Datos: data/gym_rules.json + data/gym/config.json.
## Roles por Pokemon: &"counts" (tiene el tipo), &"wildcard" (sin tipo, conoce un signature_move; solo el 1o cuenta),
## &"extra_wildcard" (comodin sobrante: no cuenta), &"no_count".
## Razones de fallo = claves de data/dialogue/gym_es.json: ui_gym_equipo_{mayoria,tamano_max,tamano_min,comodin_sobrante}.


## Los 18 tipos que admite el gimnasio (los que tienen lista de signature_moves).
static func types(db: GameData) -> Array[StringName]:
	var out: Array[StringName] = []
	for t: Variant in db.gym_rules().get("signature_moves", {}):
		out.append(StringName(t))
	return out


## Nombre en espanol del tipo.
static func type_name(db: GameData, type: StringName) -> String:
	return String(db.dialogue(&"ui_es").get("types", {}).get(String(type), String(type)))


## Minimo de Pokemon que deben contar para n: mayoria estricta (floor(n*ratio)+1) o no estricta (ceil).
static func needed(rules: Dictionary, n: int) -> int:
	var ratio: float = float(rules.get("type_majority_ratio", 0.5))
	if bool(rules.get("majority_strict", true)):
		return int(floorf(n * ratio)) + 1
	return int(ceilf(n * ratio))


## Clasifica una especie con sus movimientos: &"type" | &"wildcard" | &"none".
static func classify(db: GameData, gym_type: StringName, species: StringName, moves: Array[StringName]) -> StringName:
	if db.species(species).get("types", []).has(String(gym_type)):
		return &"type"
	if not signature_move(db, gym_type, moves).is_empty():
		return &"wildcard"
	return &"none"


## Primer movimiento de `moves` que es signature del tipo ("" si no hay).
static func signature_move(db: GameData, gym_type: StringName, moves: Array[StringName]) -> String:
	var sig: Array = db.gym_rules().get("signature_moves", {}).get(String(gym_type), [])
	for m: StringName in moves:
		if sig.has(String(m)):
			return String(m)
	return ""


## entries [{species, moves: Array[StringName]}] -> {ok, n, counts, wildcards, need, limit, roles: [{role, move}], reasons: [{key, vars}]}.
static func validate_entries(db: GameData, gym_type: StringName, entries: Array[Dictionary], limit: int) -> Dictionary:
	var rules: Dictionary = db.gym_rules()
	var min_size: int = int(db.gym_cfg().get("min_team_size", 2))
	var max_wild: int = int(rules.get("max_wildcards", 1))
	var n: int = entries.size()
	var counts: int = 0
	var wild_used: int = 0
	var wild_extra: int = 0
	var roles: Array[Dictionary] = []
	for e: Dictionary in entries:
		var mv: Array[StringName] = []
		for m: Variant in e.get("moves", []):
			mv.append(StringName(m))
		var kind: StringName = classify(db, gym_type, StringName(e["species"]), mv)
		if kind == &"type":
			counts += 1
			roles.append({"role": &"counts", "move": ""})
		elif kind == &"wildcard":
			if wild_used < max_wild:
				wild_used += 1
				roles.append({"role": &"wildcard", "move": signature_move(db, gym_type, mv)})
			else:
				wild_extra += 1
				roles.append({"role": &"extra_wildcard", "move": signature_move(db, gym_type, mv)})
		else:
			roles.append({"role": &"no_count", "move": ""})
	var need: int = needed(rules, n)
	var reasons: Array[Dictionary] = []
	if n > limit:
		reasons.append({"key": &"ui_gym_equipo_tamano_max", "vars": {"limit": limit}})
	if n < min_size:
		reasons.append({"key": &"ui_gym_equipo_tamano_min", "vars": {"need": min_size}})
	if n >= min_size and counts + wild_used < need:
		reasons.append({"key": &"ui_gym_equipo_mayoria", "vars": {"count": counts + wild_used, "total": n, "need": need}})
		if wild_extra > 0:
			reasons.append({"key": &"ui_gym_equipo_comodin_sobrante", "vars": {}})
	return {"ok": reasons.is_empty(), "n": n, "counts": counts, "wildcards": wild_used, "need": need, "limit": limit,
		"roles": roles, "reasons": reasons}


## Igual que validate_entries con Pokemon reales (orden del equipo = orden de los comodines).
static func validate(db: GameData, gym_type: StringName, team: Array[PokemonInstance], limit: int) -> Dictionary:
	var entries: Array[Dictionary] = []
	for mon: PokemonInstance in team:
		var mv: Array[StringName] = []
		for s: MoveSlot in mon.moves:
			mv.append(s.id)
		entries.append({"species": mon.species_id, "moves": mv})
	return validate_entries(db, gym_type, entries, limit)


## Limite de equipo de gimnasio segun reputacion (gym_rules.team_size_by_reputation).
static func team_limit(db: GameData, reputation: int) -> int:
	return db.team_size_for_reputation(reputation)


## Valida el gimnasio de un jugador (equipo por uid + limite por reputacion). Anade `missing` (uids que ya no existen).
static func validate_player(db: GameData, p: PlayerState) -> Dictionary:
	var res: Dictionary = validate(db, p.gym.type, p.gym.leader_team(p), team_limit(db, p.reputation))
	var missing: Array[int] = []
	for uid: int in p.gym.team_uids:
		if p.find_by_uid(uid) == null:
			missing.append(uid)
	res["missing"] = missing
	if not missing.is_empty():
		res["ok"] = false
		(res["reasons"] as Array).append({"key": &"ui_gym_equipo_invalido_mon", "vars": {"mon": ""}})
	return res


## Tres (o `count`) nombres "{prefijo} {Tipo} {sufijo}"; `batch` = numero de "otra tanda" (determinista por semilla).
static func name_options(db: GameData, gym_type: StringName, seed_value: int, batch: int) -> Array[String]:
	var txt: Dictionary = db.dialogue(&"gym_es")
	var prefixes: Array = txt.get("name_prefixes", [])
	var suffixes: Array = (txt.get("name_suffixes", []) as Array).duplicate()
	var typed: Variant = txt.get("name_suffixes_tipo", {}).get(String(gym_type))
	if typed != null:
		suffixes.append(typed)
	var out: Array[String] = []
	if prefixes.is_empty() or suffixes.is_empty():
		return out
	var rng: RandomNumberGenerator = McSimulation.rng_for(seed_value, batch, &"gym_name")
	var guard: int = 0
	while out.size() < int(db.gym_cfg().get("name_choices", 3)) and guard < 100:
		guard += 1
		var nm: String = "%s %s %s" % [prefixes[rng.randi_range(0, prefixes.size() - 1)], type_name(db, gym_type),
			suffixes[rng.randi_range(0, suffixes.size() - 1)]]
		if not out.has(nm):
			out.append(nm)
	return out
