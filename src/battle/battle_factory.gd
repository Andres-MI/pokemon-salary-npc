class_name BattleFactory
extends RefCounted
## Construye combates: salvaje desde data/encounters, entrenador desde data/trainers.


## Entradas de la tabla para una franja: si existe `slots[slot_id]` la usa (mode "replace" = sola;
## "add" = base + suya); si no, `entries`.
static func entries_for(db: GameData, zone: StringName, slot_id: StringName = &"") -> Array:
	var table: Dictionary = db.encounters(zone)
	var base: Array = table.get("entries", [])
	var ov: Dictionary = table.get("slots", {}).get(String(slot_id), {})
	if slot_id == &"" or ov.is_empty():
		return base
	if String(ov.get("mode", "replace")) == "add":
		return base + (ov.get("entries", []) as Array)
	return ov.get("entries", [])


static func roll_wild(db: GameData, zone: StringName, rng: RandomNumberGenerator, slot_id: StringName = &"") -> PokemonInstance:
	var entries: Array = entries_for(db, zone, slot_id)
	var total: int = 0
	for e: Dictionary in entries:
		total += int(e["weight"])
	var r: int = rng.randi_range(1, maxi(1, total))
	for e: Dictionary in entries:
		r -= int(e["weight"])
		if r <= 0:
			return PokemonInstance.create(db, StringName(e["species"]), rng.randi_range(int(e["min"]), int(e["max"])), rng)
	return null


static func _engine(db: GameData, state: BattleState, rng: RandomNumberGenerator, ai: BattleAI) -> BattleEngine:
	var eng := BattleEngine.new(db, state, rng)
	eng.ai = ai
	return eng


static func _player_side(state: BattleState, party: Array[PokemonInstance], bag: Dictionary) -> void:
	var sd: BattleSide = state.side(BattleState.PLAYER)
	sd.party = party.duplicate()
	sd.bag = bag
	sd.active = maxi(0, sd.first_alive())


## Combate contra un salvaje (equipo completo del jugador).
static func wild(db: GameData, zone: StringName, party: Array[PokemonInstance], bag: Dictionary, rng: RandomNumberGenerator,
		slot_id: StringName = &"") -> BattleEngine:
	var state := BattleState.new()
	state.is_wild = true
	state.fine_pct = int(db.battle_cfg().get("wild_fine_pct", 10))
	_player_side(state, party, bag)
	var foe: PokemonInstance = roll_wild(db, zone, rng, slot_id)
	state.side(BattleState.ENEMY).party = [foe]
	return _engine(db, state, rng, WildAI.new())


## Indices del equipo con PS > 0.
static func eligible_indices(party: Array[PokemonInstance]) -> Array[int]:
	var out: Array[int] = []
	for i: int in party.size():
		if not party[i].is_fainted():
			out.append(i)
	return out


## Valida la seleccion para un combate de entrenador. Devuelve el equipo en el orden
## elegido, o [] si es invalida (vacia, repetida, con caidos o por encima del limite).
static func pick_team(party: Array[PokemonInstance], indices: Array[int], limit: int) -> Array[PokemonInstance]:
	var out: Array[PokemonInstance] = []
	if indices.is_empty() or indices.size() > limit:
		return out
	var seen: Dictionary = {}
	for i: int in indices:
		if i < 0 or i >= party.size() or seen.has(i) or party[i].is_fainted():
			return [] as Array[PokemonInstance]
		seen[i] = true
		out.append(party[i])
	return out


## floor(media de niveles de TODO el equipo) + offset, entre 2 y max_level.
static func trainer_level(db: GameData, trainer_id: StringName, full_party: Array[PokemonInstance]) -> int:
	var sum: int = 0
	for p: PokemonInstance in full_party:
		sum += p.level
	var avg: int = sum / maxi(1, full_party.size())
	var offset: int = int(db.trainer(trainer_id).get("level_offset", 0))
	return clampi(avg + offset, 2, int(db.battle_cfg().get("max_level", 100)))


## Combate contra un entrenador. `picked` = equipo ya elegido (ver pick_team); `full_party`
## = equipo completo (para el nivel del rival).
static func trainer(db: GameData, trainer_id: StringName, full_party: Array[PokemonInstance],
		picked: Array[PokemonInstance], bag: Dictionary, rng: RandomNumberGenerator) -> BattleEngine:
	var row: Dictionary = db.trainer(trainer_id)
	var state := BattleState.new()
	state.is_wild = false
	state.trainer_id = trainer_id
	state.fine_pct = int(row.get("fine_pct", 25))
	_player_side(state, picked, bag)
	var level: int = trainer_level(db, trainer_id, full_party)
	var pool: Array = row.get("pool", []).duplicate()
	for i: int in range(pool.size() - 1, 0, -1):  # Fisher-Yates con el RNG inyectado
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var enemy: BattleSide = state.side(BattleState.ENEMY)
	var count: int = mini(int(row.get("team_size", 2)), pool.size())
	# "levels": [min, max] = nivel fijo del entrenador (no escala con el jugador); si no, el de arriba.
	var range_lv: Array = row.get("levels", [])
	var level_sum: int = 0
	for i: int in count:
		var lv: int = level if range_lv.size() < 2 else rng.randi_range(int(range_lv[0]), int(range_lv[1]))
		level_sum += lv
		enemy.party.append(PokemonInstance.create(db, StringName(pool[i]), lv, rng))
	enemy.bag = row.get("items", {}).duplicate()
	enemy.trainer_name = String(row.get("name_es", ""))
	var prize_level: int = level if range_lv.size() < 2 else level_sum / maxi(1, count)
	state.prize_money = int(row.get("prize_per_level", 0)) * prize_level
	return _engine(db, state, rng, BattleAIFactory.make(StringName(row.get("ai", ""))))


## Nivel del equipo de alquiler: clamp(round(nivel medio del equipo), min, max); equipo vacio -> min.
static func rental_level(rental_row: Dictionary, party: Array[PokemonInstance]) -> int:
	var lo: int = int(rental_row.get("min_level", 5))
	if party.is_empty():
		return lo
	var sum: int = 0
	for p: PokemonInstance in party:
		sum += p.level
	return clampi(roundi(float(sum) / party.size()), lo, int(rental_row.get("max_level", 100)))


## Combate de alquiler del turno de funcionario. Tu equipo = el de data/rental (nuevo, curado, sin
## tocar el tuyo); rival = aspirante {elegido, name?} con equipo del pool de cfg_exam. Sin bolsa,
## sin dinero, sin exp (BattleState.rental).
static func rental(db: GameData, cfg_exam: Dictionary, aspirant: Dictionary, player_party: Array[PokemonInstance],
		rng: RandomNumberGenerator) -> BattleEngine:
	var row: Dictionary = db.rental(StringName(cfg_exam.get("rental", "")))
	var level: int = rental_level(row, player_party)
	var state := BattleState.new()
	state.is_wild = false
	state.rental = true
	var mine: Array[PokemonInstance] = []
	for id: Variant in row.get("team", []):
		mine.append(PokemonInstance.create(db, StringName(id), level, rng))
	_player_side(state, mine, {})
	var mc_app: Dictionary = aspirant.get("mc_app", {})
	if not mc_app.is_empty():  # Elegido del calendario: nivel L + level_delta del examen, equipo del arquetipo
		var ecfg: Dictionary = cfg_exam.get("elegido", {})
		var enemy_mc: BattleSide = mc_enemy_side(db, db.mc(StringName(mc_app["archetype"])), {"m": int(mc_app.get("m", 1)),
			"base_level": level + int(ecfg.get("level_delta", 2)), "avg": level, "limit": int(ecfg.get("team_size", 3)),
			"name": String(aspirant.get("name", mc_app.get("name", "")))}, rng)
		state.sides[BattleState.ENEMY] = enemy_mc
		state.mc_app = StringName(mc_app.get("visit_id", ""))
		return _engine(db, state, rng, mc_ai(db, StringName(mc_app["archetype"])))
	var elegido: bool = bool(aspirant.get("elegido", false))
	var acfg: Dictionary = cfg_exam.get("elegido" if elegido else "aspirant", {})
	var delta: Array = [int(acfg["level_delta"]), int(acfg["level_delta"])] if acfg.get("level_delta") is float or acfg.get("level_delta") is int \
		else acfg.get("level_delta", [0, 0])
	var pool: Array = (cfg_exam.get("aspirant", {}).get("pool", []) as Array).duplicate()
	for i: int in range(pool.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: Variant = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	var enemy: BattleSide = state.side(BattleState.ENEMY)
	for i: int in mini(int(acfg.get("team_size", 2)), pool.size()):
		var lv: int = clampi(level + rng.randi_range(int(delta[0]), int(delta[1])), 1, int(db.battle_cfg().get("max_level", 100)))
		enemy.party.append(PokemonInstance.create(db, StringName(pool[i]), lv, rng))
	enemy.trainer_name = String(aspirant.get("name", ""))
	return _engine(db, state, rng, WildAI.new())


## IA del arquetipo (data/mc ai: base + params).
static func mc_ai(db: GameData, archetype: StringName) -> BattleAI:
	var ai_cfg: Dictionary = db.mc(archetype).get("ai", {})
	return BattleAIFactory.make(StringName(ai_cfg.get("base", "typical_player")), ai_cfg)


## Bando rival de un Elegido/MC (compartido por el juego, el alquiler y el simulador de balance).
## p = {m: medallas, base_level: B, avg: media del jugador, limit: limite de equipo, name}.
static func mc_enemy_side(db: GameData, arch: Dictionary, p: Dictionary, rng: RandomNumberGenerator) -> BattleSide:
	var cfg: Dictionary = db.elegidos_cfg()
	var team_rule: Dictionary = arch.get("team", {})
	var size: int = DifficultyModel.team_size(team_rule, int(p["limit"]), int(p["m"]))
	var lv: int = DifficultyModel.mon_level(cfg, int(p["base_level"]), int(team_rule.get("level_mod", 0)), int(p["avg"]))
	var side := BattleSide.new()
	side.party = McTeamBuilder.instantiate(db, McTeamBuilder.build(db, arch.get("pool", {}), size, lv, rng), rng)
	side.active = 0
	for item_id: Variant in arch.get("ai", {}).get("items", {}):
		side.bag[String(item_id)] = int(arch["ai"]["items"][item_id])
	side.trainer_name = String(p.get("name", ""))
	return side


## Nivel medio del bando (para el premio).
static func side_avg_level(side: BattleSide) -> int:
	var sum: int = 0
	for m: PokemonInstance in side.party:
		sum += m.level
	return sum / maxi(1, side.party.size())


## Combate contra un Elegido/MC en el mapa. `app` = visita (McSimulation.appearance_at). El equipo sale de
## McSimulation.team_rng (reintentar = mismo equipo); `rng` solo para el motor.
static func mc(db: GameData, s: McState, app: Dictionary, full_party: Array[PokemonInstance], picked: Array[PokemonInstance],
		bag: Dictionary, team_limit: int, rng: RandomNumberGenerator) -> BattleEngine:
	var arch_id := StringName(app["archetype"])
	var arch: Dictionary = db.mc(arch_id)
	var cfg: Dictionary = db.elegidos_cfg()
	var avg: int = DifficultyModel.average_level(DifficultyModel.able_levels(full_party), team_limit)
	var base: int = DifficultyModel.base_level(cfg, avg, int(app["m"]), s.losses_streak)
	var state := BattleState.new()
	state.is_wild = false
	state.trainer_id = &"mc"
	state.mc_app = StringName(app["visit_id"])
	state.fine_pct = int(cfg.get("fine_pct", 25))
	_player_side(state, picked, bag)
	var side: BattleSide = mc_enemy_side(db, arch, {"m": int(app["m"]), "base_level": base, "avg": avg, "limit": team_limit,
		"name": String(app.get("name", ""))}, McSimulation.team_rng(s, app))
	state.sides[BattleState.ENEMY] = side
	state.prize_money = DifficultyModel.prize(cfg, side_avg_level(side), float(arch.get("prize_mult", 1.0)))
	return _engine(db, state, rng, mc_ai(db, arch_id))


## Combate manual de la jornada del gimnasio: `n` = indice en day.leader_queue. Tu equipo = el de gimnasio (curado gratis
## antes, Pokemon tuyos por uid), con tu mochila. Retador NPC = ChallengerGenerator.enemy_side (igual que la simulacion);
## Elegido/MC = como en la Ruta 3 pero con el nivel medio del equipo de gimnasio. Sin premio ni multa (BattleState.gym_n).
static func gym(db: GameData, p: PlayerState, day: GymDay, n: int, rng: RandomNumberGenerator) -> BattleEngine:
	var entry: Dictionary = day.leader_queue[n]
	var state := BattleState.new()
	state.is_wild = false
	state.trainer_id = &"gym"
	state.gym_n = n
	var picked: Array[PokemonInstance] = p.gym.leader_team(p)
	for mon: PokemonInstance in picked:
		mon.heal_full()
	_player_side(state, picked, p.bag)
	if entry["kind"] == &"mc":
		var app: Dictionary = McSimulation.app_from_id(p.mc, db, String(entry["visit_id"]))
		var arch_id := StringName(app["archetype"])
		var cfg: Dictionary = db.elegidos_cfg()
		var base: int = DifficultyModel.base_level(cfg, day.avg, int(app["m"]), p.mc.losses_streak)
		state.mc_app = StringName(app["visit_id"])
		state.sides[BattleState.ENEMY] = mc_enemy_side(db, db.mc(arch_id), {"m": int(app["m"]), "base_level": base, "avg": day.avg,
			"limit": day.limit, "name": String(app.get("name", ""))}, McSimulation.team_rng(p.mc, app))
		return _engine(db, state, rng, mc_ai(db, arch_id))
	state.sides[BattleState.ENEMY] = ChallengerGenerator.enemy_side(db, entry, ChallengerGenerator.side_rng(p.mc.rng_seed, entry))
	return _engine(db, state, rng, ChallengerGenerator.make_ai(entry.get("ai", {})))
