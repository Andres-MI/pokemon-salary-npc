extends GutTest
## Criterios 24 y 25: IA del Elegido y del salvaje.


func _setup(my_moves: Array, foe_moves: Array, moves: Array = [], foe_species: String = "beta", foe_bag: Dictionary = {}) -> BattleEngine:
	var db: GameData = TestFixtures.db(moves, [], TestFixtures.calm_cfg())
	var r := TestFixtures.rng(5)
	var a: PokemonInstance = TestFixtures.mon(db, "alpha", 50, my_moves, r)
	var b: PokemonInstance = TestFixtures.mon(db, foe_species, 50, foe_moves, r)
	return TestFixtures.engine(db, [a], [b], r, false, {}, foe_bag)


func _choose(eng: BattleEngine) -> BattleAction:
	return TrainerAI.new().choose_action(eng.state, 1, eng.db, eng.rng)


func test_picks_highest_expected_damage() -> void:
	var eng: BattleEngine = _setup(["hit"], ["w", "s", "st"], [
		TestFixtures.move("w", {"power": 20}), TestFixtures.move("s", {"power": 90}),
		TestFixtures.move("st", {"category": "status", "power": null})])
	for i: int in 20:
		assert_eq(_choose(eng).move_index, 1)


func test_accounts_for_type_and_accuracy() -> void:
	var eng: BattleEngine = _setup(["hit"], ["nrm", "fir"], [
		TestFixtures.move("nrm", {"power": 60}),
		TestFixtures.move("fir", {"power": 60, "type": "fire"})], "fire_mon")
	# el defensor (alpha) es normal: neutro; fire_mon gana por STAB
	assert_eq(_choose(eng).move_index, 1)
	var eng2: BattleEngine = _setup(["hit"], ["risky", "safe"], [
		TestFixtures.move("risky", {"power": 100, "accuracy": 40}), TestFixtures.move("safe", {"power": 60})])
	assert_eq(_choose(eng2).move_index, 1)


func test_prefers_super_effective() -> void:
	var db: GameData = TestFixtures.db([TestFixtures.move("neutral", {"power": 60}),
		TestFixtures.move("fire_hit", {"power": 60, "type": "fire"})], [TestFixtures.species("leafy", ["grass"])], TestFixtures.calm_cfg())
	var r := TestFixtures.rng(5)
	var a: PokemonInstance = TestFixtures.mon(db, "leafy", 50, ["hit"], r)
	var b: PokemonInstance = TestFixtures.mon(db, "beta", 50, ["neutral", "fire_hit"], r)
	var eng: BattleEngine = TestFixtures.engine(db, [a], [b], r, false)
	assert_eq(_choose(eng).move_index, 1)


func test_all_status_moves_random_among_pp() -> void:
	var eng: BattleEngine = _setup(["hit"], ["s1", "s2"], [
		TestFixtures.move("s1", {"category": "status", "power": null}), TestFixtures.move("s2", {"category": "status", "power": null})])
	var seen: Dictionary = {}
	for i: int in 60:
		seen[_choose(eng).move_index] = true
	assert_eq(seen.size(), 2)


func test_uses_hyper_potion_once_below_half_and_never_switches() -> void:
	var eng: BattleEngine = _setup(["hit"], ["hit"], [], "beta", {"hyper_potion": 1})
	var foe: PokemonInstance = eng.state.side(1).mon()
	assert_eq(_choose(eng).kind, BattleAction.Kind.FIGHT)  # PS llenos
	foe.hp = foe.max_hp() / 2 - 1
	var act: BattleAction = _choose(eng)
	assert_eq(act.kind, BattleAction.Kind.ITEM)
	assert_eq(act.item_id, &"hyper_potion")
	# pierde el turno curando
	var ev: Array[BattleEvent] = eng.resolve_turn(BattleAction.fight(0), act)
	var foe_moves_used: int = 0
	for e: BattleEvent in ev:
		if e.type == BattleEvent.Type.MOVE_USED and int(e.data["side"]) == 1:
			foe_moves_used += 1
	assert_eq(foe_moves_used, 0)
	assert_eq(eng.state.side(1).bag["hyper_potion"], 0)
	foe.hp = 5
	for i: int in 30:
		assert_eq(_choose(eng).kind, BattleAction.Kind.FIGHT)  # ya no le quedan


func test_at_or_above_half_hp_does_not_heal() -> void:
	var eng: BattleEngine = _setup(["hit"], ["hit"], [], "beta", {"hyper_potion": 1})
	var foe: PokemonInstance = eng.state.side(1).mon()
	foe.hp = (foe.max_hp() + 1) / 2  # >= 50%
	assert_eq(_choose(eng).kind, BattleAction.Kind.FIGHT)


func test_wild_only_chooses_moves_with_pp() -> void:
	var eng: BattleEngine = _setup(["hit"], ["hit", "hit", "hit"])
	var foe: PokemonInstance = eng.state.side(1).mon()
	foe.moves[0].pp = 0
	foe.moves[2].pp = 0
	var wild := WildAI.new()
	for i: int in 50:
		assert_eq(wild.choose_action(eng.state, 1, eng.db, eng.rng).move_index, 1)
	foe.moves[1].pp = 0
	assert_eq(wild.choose_action(eng.state, 1, eng.db, eng.rng).move_index, -1)
