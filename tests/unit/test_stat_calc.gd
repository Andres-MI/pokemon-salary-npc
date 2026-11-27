extends GutTest
## Criterios 1 y 2: stats y etapas.

var real: GameData = GameData.from_disk()


func test_pidgey_level5_stats() -> void:
	var s: Dictionary = StatCalc.compute(real.species(&"pidgey")["base_stats"], 5, real.battle_cfg())
	assert_eq(s["hp"], 19)
	assert_eq(s["atk"], 10)


func test_pokemon_create_uses_formula() -> void:
	var p: PokemonInstance = PokemonInstance.create(real, &"pidgey", 5, TestFixtures.rng())
	assert_eq(p.max_hp(), 19)
	assert_eq(p.hp, 19)
	assert_eq(p.stats["atk"], 10)


func test_stage_multipliers() -> void:
	assert_eq(StatCalc.stage_multiplier(2), 2.0)
	assert_eq(StatCalc.stage_multiplier(-2), 0.5)
	assert_eq(StatCalc.stage_multiplier(0), 1.0)


func test_stage_clamp() -> void:
	assert_eq(StatCalc.stage_multiplier(9), StatCalc.stage_multiplier(6))
	assert_eq(StatCalc.stage_multiplier(-9), StatCalc.stage_multiplier(-6))
	assert_eq(StatCalc.stage_multiplier(6), 4.0)


func test_accuracy_uses_three_based_formula() -> void:
	assert_almost_eq(StatCalc.accuracy_multiplier(1, 0), 4.0 / 3.0, 0.0001)
	assert_almost_eq(StatCalc.accuracy_multiplier(0, 1), 3.0 / 4.0, 0.0001)
	assert_almost_eq(StatCalc.accuracy_multiplier(2, -2), 7.0 / 3.0, 0.0001)  # n=4 -> 7/3
	assert_almost_eq(StatCalc.accuracy_multiplier(6, -6), 3.0, 0.0001)  # clamp a +6
