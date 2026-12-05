extends GutTest
## Criterio 10: IA con params (cura al umbral, bolsa vacia = nunca cura, sin params = fase 1); factory.


func _eng(foe_bag: Dictionary) -> BattleEngine:
	var db: GameData = TestFixtures.db([], [], TestFixtures.calm_cfg())
	var r := TestFixtures.rng(5)
	var a: PokemonInstance = TestFixtures.mon(db, "alpha", 50, ["hit"], r)
	var b: PokemonInstance = TestFixtures.mon(db, "beta", 50, ["hit"], r)
	return TestFixtures.engine(db, [a], [b], r, false, {}, foe_bag)


func _hp_frac(eng: BattleEngine, f: float) -> void:
	var mon: PokemonInstance = eng.state.side(1).mon()
	mon.hp = maxi(1, int(float(mon.max_hp()) * f))


func _act(ai: BattleAI, eng: BattleEngine) -> BattleAction:
	return ai.choose_action(eng.state, 1, eng.db, eng.rng)


func test_trainer_ai_params_threshold_070() -> void:
	var eng: BattleEngine = _eng({"potion": 2})
	var ai: TrainerAI = TrainerAI.new()
	ai.params = {"heal_below": 0.7, "items": {"potion": 2}}
	_hp_frac(eng, 0.6)
	assert_eq(_act(ai, eng).kind, BattleAction.Kind.ITEM, "cura a 60% con umbral 70%")
	_hp_frac(eng, 0.8)
	assert_eq(_act(ai, eng).kind, BattleAction.Kind.FIGHT)


func test_empty_items_never_heals() -> void:
	var eng: BattleEngine = _eng({})
	var ai: TrainerAI = TrainerAI.new()
	ai.params = {"heal_below": 0.9, "items": {}}
	_hp_frac(eng, 0.1)
	assert_eq(_act(ai, eng).kind, BattleAction.Kind.FIGHT)


func test_zero_threshold_never_heals_even_with_bag() -> void:
	var eng: BattleEngine = _eng({"potion": 2})
	var ai: BattleAI = BattleAIFactory.make(&"mc", {"heal_below": 0.0})
	_hp_frac(eng, 0.05)
	assert_eq(_act(ai, eng).kind, BattleAction.Kind.FIGHT)


func test_no_params_is_phase1_behaviour() -> void:
	var eng: BattleEngine = _eng({"potion": 1})
	var plain: TrainerAI = TrainerAI.new()
	_hp_frac(eng, 0.4)
	assert_eq(_act(plain, eng).kind, BattleAction.Kind.ITEM, "umbral 0.5 de battle.json")
	_hp_frac(eng, 0.6)
	assert_eq(_act(plain, eng).kind, BattleAction.Kind.FIGHT)
	assert_eq(plain._heal_threshold(eng.db), 0.5)


func test_factory_registry() -> void:
	assert_true(BattleAIFactory.make(&"typical_player") is TrainerAI)
	assert_false(BattleAIFactory.make(&"typical_player") is McAI)
	assert_true(BattleAIFactory.make(&"mc", {}) is McAI)
	assert_true(BattleAIFactory.make(&"wild") is WildAI)
	assert_true(BattleAIFactory.make(&"") is WildAI)
	assert_true(BattleAIFactory.is_known(&"typical_player"))
	assert_false(BattleAIFactory.is_known(&"otra"))
	var t: TrainerAI = BattleAIFactory.make(&"typical_player", {"heal_below": 0.3}) as TrainerAI
	assert_eq(t.params["heal_below"], 0.3)


func test_trainer_rows_still_use_trainer_ai() -> void:
	var db: GameData = GameData.from_disk()
	var party: Array[PokemonInstance] = [PokemonInstance.create(db, &"pidgey", 10, TestFixtures.rng(1))]
	var eng: BattleEngine = BattleFactory.trainer(db, &"elegido_prueba", party, party, {}, TestFixtures.rng(1))
	assert_true(eng.ai is TrainerAI)


func test_trainer_without_ai_field_is_wild_ai() -> void:
	var db: GameData = GameData.from_disk()
	var party: Array[PokemonInstance] = [PokemonInstance.create(db, &"pidgey", 10, TestFixtures.rng(1))]
	var eng: BattleEngine = BattleFactory.trainer(db, &"t_ruta3_1", party, party, {}, TestFixtures.rng(1))
	assert_true(eng.ai is WildAI)
