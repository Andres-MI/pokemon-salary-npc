extends GutTest
## Criterios 24, 26 y 28: encuentros, equipo del Elegido y seleccion de 2.

var real: GameData = GameData.from_disk()


func _party(levels: Array) -> Array[PokemonInstance]:
	var out: Array[PokemonInstance] = []
	var r := TestFixtures.rng(1)
	for lv: int in levels:
		out.append(PokemonInstance.create(real, &"pidgey", lv, r))
	return out


func test_encounter_table_is_valid() -> void:
	var t: Dictionary = real.encounters(&"ruta3_prueba")
	var total: int = 0
	for e: Dictionary in t["entries"]:
		total += int(e["weight"])
		assert_between(int(e["min"]), 2, 6)
		assert_between(int(e["max"]), 2, 6)
		assert_lte(int(e["min"]), int(e["max"]))
		assert_false(real.species(StringName(e["species"])).is_empty(), e["species"])
		assert_gt(real.species(StringName(e["species"]))["learnset_level"].size(), 0)
	assert_eq(total, 100)


func test_wild_sampling_respects_weights_and_levels() -> void:
	var t: Dictionary = real.encounters(&"ruta3_prueba")
	var r := TestFixtures.rng(77)
	var n: int = 5000
	var counts: Dictionary = {}
	for i: int in n:
		var p: PokemonInstance = BattleFactory.roll_wild(real, &"ruta3_prueba", r)
		counts[String(p.species_id)] = int(counts.get(String(p.species_id), 0)) + 1
		for e: Dictionary in t["entries"]:
			if e["species"] == String(p.species_id):
				assert_between(p.level, int(e["min"]), int(e["max"]))
	for e: Dictionary in t["entries"]:
		var share: float = int(counts.get(e["species"], 0)) / float(n)
		assert_between(share, float(e["weight"]) / 100.0 - 0.03, float(e["weight"]) / 100.0 + 0.03, e["species"])


func test_wild_battle_uses_full_party() -> void:
	var party: Array[PokemonInstance] = _party([5, 5, 5, 5, 5, 5])
	var eng: BattleEngine = BattleFactory.wild(real, &"ruta3_prueba", party, {}, TestFixtures.rng(2))
	eng.start()
	assert_eq(eng.state.side(0).party.size(), 6)
	assert_true(eng.state.is_wild)
	assert_true(eng.ai is WildAI)


func test_wild_battle_starts_with_first_alive() -> void:
	var party: Array[PokemonInstance] = _party([5, 5])
	party[0].hp = 0
	var eng: BattleEngine = BattleFactory.wild(real, &"ruta3_prueba", party, {}, TestFixtures.rng(2))
	assert_eq(eng.state.side(0).active, 1)


func test_team_size_by_reputation_from_gym_rules() -> void:
	assert_eq(real.team_size_for_reputation(0), 2)
	assert_eq(real.team_size_for_reputation(19), 2)
	assert_eq(real.team_size_for_reputation(20), 3)
	assert_eq(real.team_size_for_reputation(80), 6)
	assert_eq(real.team_size_for_reputation(500), 6)


func test_pick_team_limit_and_validity() -> void:
	var party: Array[PokemonInstance] = _party([5, 6, 7])
	var limit: int = real.team_size_for_reputation(0)
	assert_eq(BattleFactory.pick_team(party, [0, 1, 2] as Array[int], limit).size(), 0)  # mas del limite
	assert_eq(BattleFactory.pick_team(party, [] as Array[int], limit).size(), 0)
	assert_eq(BattleFactory.pick_team(party, [1, 1] as Array[int], limit).size(), 0)
	var ok: Array[PokemonInstance] = BattleFactory.pick_team(party, [2, 0] as Array[int], limit)
	assert_eq(ok.size(), 2)
	assert_eq(ok[0], party[2])  # el orden elegido = orden de salida
	party[1].hp = 0
	assert_eq(BattleFactory.pick_team(party, [1] as Array[int], limit).size(), 0)  # caido
	assert_eq(BattleFactory.eligible_indices(party), [0, 2] as Array[int])


func test_only_picked_pokemon_fight_and_get_exp() -> void:
	var party: Array[PokemonInstance] = _party([10, 10, 10])
	var picked: Array[PokemonInstance] = BattleFactory.pick_team(party, [0, 1] as Array[int], 2)
	var eng: BattleEngine = BattleFactory.trainer(real, &"elegido_prueba", party, picked, {}, TestFixtures.rng(3))
	eng.start()
	assert_eq(eng.state.side(0).party.size(), 2)
	assert_false(eng.state.side(0).party.has(party[2]))
	var exp_idle: int = party[2].exp
	var foe: BattleSide = eng.state.side(1)
	for p: PokemonInstance in foe.party:
		p.hp = 1
	eng.state.side(0).mon().stats["spe"] = 9999
	for i: int in 6:
		if eng.is_over():
			break
		eng.resolve_turn(BattleAction.fight(0), BattleAction.fight(_first_move(eng)))
	assert_eq(party[2].exp, exp_idle)


func _first_move(eng: BattleEngine) -> int:
	return 0 if eng.state.side(1).mon().moves.size() > 0 else -1


func test_trainer_team_level_and_pool() -> void:
	var party: Array[PokemonInstance] = _party([5, 6, 8])  # media 6 -> nivel 8
	var picked: Array[PokemonInstance] = [party[0]]
	var row: Dictionary = real.trainer(&"elegido_prueba")
	var species_seen: Dictionary = {}
	for seed_value: int in range(1, 40):
		var eng: BattleEngine = BattleFactory.trainer(real, &"elegido_prueba", party, picked, {}, TestFixtures.rng(seed_value))
		var foes: Array[PokemonInstance] = eng.state.side(1).party
		assert_eq(foes.size(), 2)
		assert_ne(foes[0].species_id, foes[1].species_id)
		for f: PokemonInstance in foes:
			assert_eq(f.level, 8)
			assert_true(row["pool"].has(String(f.species_id)))
			species_seen[String(f.species_id)] = true
		assert_eq(eng.state.prize_money, 50 * 8)
		assert_eq(eng.state.fine_pct, 25)
		assert_true(eng.ai is TrainerAI)
		assert_eq(eng.state.side(1).bag["hyper_potion"], 1)
	assert_gt(species_seen.size(), 2)  # el azar varia el equipo


func test_trainer_team_is_reproducible_with_seed() -> void:
	var party: Array[PokemonInstance] = _party([5])
	var a: BattleEngine = BattleFactory.trainer(real, &"elegido_prueba", party, party, {}, TestFixtures.rng(9))
	var b: BattleEngine = BattleFactory.trainer(real, &"elegido_prueba", party, party, {}, TestFixtures.rng(9))
	assert_eq(a.state.side(1).party[0].species_id, b.state.side(1).party[0].species_id)
	assert_eq(a.state.side(1).party[1].species_id, b.state.side(1).party[1].species_id)


func test_trainer_level_is_clamped() -> void:
	assert_eq(BattleFactory.trainer_level(real, &"elegido_prueba", _party([100])), 100)
	assert_eq(BattleFactory.trainer_level(real, &"elegido_prueba", _party([1])), 3)
