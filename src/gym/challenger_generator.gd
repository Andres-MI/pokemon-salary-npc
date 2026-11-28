class_name ChallengerGenerator
extends RefCounted
## Retadores y equipos de ayudante del gimnasio (estatico, puro y determinista). Sin especies ni tipos en codigo:
## todo sale de data/gym/*.json y de los filtros de McTeamBuilder. RNG = McSimulation.rng_for(seed, dia, sal).


## Perfil de retador sorteado por peso entre los que admite la reputacion (siempre hay uno: el de menor min_rep).
static func _pick_profile(db: GameData, reputation: int, rng: RandomNumberGenerator) -> Dictionary:
	var rows: Array = []
	var total: float = 0.0
	for row: Variant in db.challenger_profiles():
		if int((row as Dictionary).get("min_rep", 0)) <= reputation:
			rows.append(row)
			total += maxf(0.0, float((row as Dictionary).get("weight", 0)))
	if rows.is_empty():
		return {}
	var r: float = rng.randf() * total
	for row: Variant in rows:
		r -= maxf(0.0, float((row as Dictionary).get("weight", 0)))
		if r < 0.0:
			return row
	return rows[rows.size() - 1]


## delta del nivel interpolado segun las medallas dentro del rango `badges` del perfil.
static func level_delta(profile: Dictionary, medals: int) -> int:
	var delta: Array = profile.get("delta", [0, 0])
	var badges: Array = profile.get("badges", [0, 0])
	var span: int = int(badges[1]) - int(badges[0])
	if span <= 0:
		return int(delta[0])
	var t: float = clampf(float(medals - int(badges[0])) / span, 0.0, 1.0)
	return roundi(lerpf(float(delta[0]), float(delta[1]), t))


## Nivel de los Pokemon del retador: clamp(avg + delta, 3, min(50, avg + 5)).
static func challenger_level(profile: Dictionary, medals: int, avg: int) -> int:
	return clampi(avg + level_delta(profile, medals), 3, mini(50, avg + 5))


static func _pick_from(rng: RandomNumberGenerator, list: Array, fallback: String = "") -> String:
	return String(list[rng.randi_range(0, list.size() - 1)]) if not list.is_empty() else fallback


## Cola del dia: `gym.challenger_count` retadores. Challenger = {id: "d<dia>:<i>", kind: &"npc", profile, name, sprite,
## medals, level, specs: [{species, level}], ai, items}. Mismo (seed, dia, parametros) = misma cola.
static func queue(db: GameData, gym: GymState, seed_value: int, reputation: int, avg: int, limit: int, day: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var names: Dictionary = db.dialogue(&"gym_es").get("names", {})
	for i: int in gym.challenger_count(db):
		var rng: RandomNumberGenerator = McSimulation.rng_for(seed_value, day, StringName("gym_ch:%d" % i))
		var prof: Dictionary = _pick_profile(db, reputation, rng)
		if prof.is_empty():
			break
		var badges: Array = prof.get("badges", [0, 0])
		var medals: int = rng.randi_range(int(badges[0]), int(badges[1]))
		var lvl: int = challenger_level(prof, medals, avg)
		var size_rng: Array = prof.get("size", [1, 1])
		var size: int = mini(limit, rng.randi_range(int(size_rng[0]), int(size_rng[1])))
		var specs: Array[Dictionary] = McTeamBuilder.build(db, prof.get("pool", {}), maxi(1, size), lvl, rng)
		out.append({"id": "d%d:%d" % [day, i], "day": day, "kind": &"npc", "profile": String(prof["id"]),
			"name": _pick_from(rng, names.get(String(prof.get("names_key", prof["id"])), []), String(prof["id"])),
			"sprite": _pick_from(rng, prof.get("sprites", [])), "medals": medals, "level": lvl, "specs": specs,
			"ai": (prof.get("ai", {}) as Dictionary).duplicate(true)})
	return out


## RNG con el que se instancia el bando del retador (mismo en la simulacion y en el combate manual).
static func side_rng(seed_value: int, ch: Dictionary) -> RandomNumberGenerator:
	return McSimulation.rng_for(seed_value, int(ch.get("day", 0)), StringName("gym_side:" + String(ch["id"])))


## Bando rival de un retador (lo usan la simulacion y BattleFactory.gym: lo simulado es lo jugado).
static func enemy_side(db: GameData, ch: Dictionary, rng: RandomNumberGenerator) -> BattleSide:
	var side := BattleSide.new()
	var specs: Array[Dictionary] = []
	for s: Variant in ch.get("specs", []):
		specs.append(s as Dictionary)
	side.party = McTeamBuilder.instantiate(db, specs, rng)
	side.active = 0
	var items: Dictionary = (ch.get("ai", {}) as Dictionary).get("items", {})
	for id: Variant in items:
		side.bag[String(id)] = int(items[id])
	side.trainer_name = String(ch.get("name", ""))
	return side


## IA de un retador o ayudante a partir de su `ai` ({base, heal_below, items}).
static func make_ai(ai_cfg: Dictionary) -> BattleAI:
	return BattleAIFactory.make(StringName(ai_cfg.get("base", "typical_player")), ai_cfg)


# ---------------------------------------------------------------- ayudantes

## RNG estable de un ayudante: (semilla del ayudante, uid, tipo del gimnasio).
static func helper_rng(helper: Dictionary, gym_type: StringName, salt: String) -> RandomNumberGenerator:
	return McSimulation.rng_for(int(helper["seed"]), int(helper["uid"]), StringName("gym_helper:%s:%s" % [gym_type, salt]))


## {name, sprite, profile: fila de helpers.json} del ayudante (estable por su semilla).
static func helper_info(db: GameData, helper: Dictionary) -> Dictionary:
	var prof: Dictionary = db.helper_profile(StringName(helper["profile"]))
	var rng: RandomNumberGenerator = McSimulation.rng_for(int(helper["seed"]), 0, &"gym_helper_id")
	var names: Array = db.dialogue(&"gym_es").get("names", {}).get(String(prof.get("names_key", helper["profile"])), [])
	return {"name": _pick_from(rng, names, String(helper["profile"])), "sprite": _pick_from(rng, prof.get("sprites", [])), "profile": prof}


## Tamano del equipo del ayudante: max(1, tamano de tu equipo de gimnasio - size_minus).
static func helper_size(profile: Dictionary, leader_size: int) -> int:
	return maxi(1, leader_size - int(profile.get("size_minus", 0)))


static func _distinct_pick(db: GameData, filters: Array, picked: Array[StringName], rng: RandomNumberGenerator) -> StringName:
	var attempts: Array = [filters, McTeamBuilder.without_max_bst(filters), [{}]]
	for fl: Array in attempts:
		var pool: Array[StringName] = []
		for id: StringName in McTeamBuilder.candidates(db, fl):
			if not picked.has(id):
				pool.append(id)
		if not pool.is_empty():
			return pool[rng.randi_range(0, pool.size() - 1)]
	return &""


## Especies del ayudante (estable por (seed, uid, tipo)): floor(n/2)+1 del tipo del gimnasio, el resto del pool general.
static func helper_species(db: GameData, gym_type: StringName, helper: Dictionary, leader_size: int) -> Array[StringName]:
	var prof: Dictionary = db.helper_profile(StringName(helper["profile"]))
	var n: int = helper_size(prof, leader_size)
	var typed: int = mini(n, n / 2 + 1)
	var rng: RandomNumberGenerator = helper_rng(helper, gym_type, "team")
	var max_bst: Dictionary = {"max_bst": int(prof.get("max_bst", 999))}
	var out: Array[StringName] = []
	for i: int in n:
		var flt: Dictionary = max_bst.duplicate()
		if i < typed:
			flt["types"] = [String(gym_type)]
		var id: StringName = _distinct_pick(db, [flt], out, rng)
		if id == &"":
			break
		out.append(id)
	return out


## Nivel del ayudante: clamp(avg + level_offset, 3, avg) (nunca por encima de tu nivel medio, salvo el piso 3).
static func helper_level(profile: Dictionary, avg: int) -> int:
	return clampi(avg + int(profile.get("level_offset", 0)), 3, maxi(3, avg))


## Equipo del ayudante como Pokemon nuevos (curados, sin tocar nada tuyo).
static func helper_team(db: GameData, gym_type: StringName, helper: Dictionary, avg: int, leader_size: int) -> Array[PokemonInstance]:
	var prof: Dictionary = db.helper_profile(StringName(helper["profile"]))
	var lvl: int = helper_level(prof, avg)
	var specs: Array[Dictionary] = []
	for id: StringName in helper_species(db, gym_type, helper, leader_size):
		specs.append({"species": id, "level": lvl})
	return McTeamBuilder.instantiate(db, specs, helper_rng(helper, gym_type, "mons"))
