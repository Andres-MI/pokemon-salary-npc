class_name BattleFactory
extends RefCounted
## Construye combates: salvaje desde data/encounters, entrenador desde data/trainers.


static func roll_wild(db: GameData, zone: StringName, rng: RandomNumberGenerator) -> PokemonInstance:
	var entries: Array = db.encounters(zone).get("entries", [])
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
static func wild(db: GameData, zone: StringName, party: Array[PokemonInstance], bag: Dictionary, rng: RandomNumberGenerator) -> BattleEngine:
	var state := BattleState.new()
	state.is_wild = true
	state.fine_pct = int(db.battle_cfg().get("wild_fine_pct", 10))
	_player_side(state, party, bag)
	var foe: PokemonInstance = roll_wild(db, zone, rng)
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
	var ai: BattleAI = TrainerAI.new() if String(row.get("ai", "")) == "typical_player" else WildAI.new()
	return _engine(db, state, rng, ai)
