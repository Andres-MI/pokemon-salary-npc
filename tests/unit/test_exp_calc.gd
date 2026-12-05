extends GutTest
## Criterios 20 y 21: curvas y ganancia de exp.

var cfg: Dictionary = GameData.read_json("res://data/balance/battle.json")


func test_curves_match_reference_table() -> void:
	var ref: Dictionary = GameData.read_json("res://data/balance/exp_curves.json")["reference"]
	assert_eq(ref.size(), 6)
	for growth: String in ref:
		for n: String in ref[growth]:
			assert_eq(ExpCalc.exp_for_level(StringName(growth), int(n)), int(ref[growth][n]), "%s n=%s" % [growth, n])


func test_every_species_growth_rate_has_a_curve() -> void:
	var db := GameData.from_disk()
	var ref: Dictionary = GameData.read_json("res://data/balance/exp_curves.json")["reference"]
	for id: String in db.species_ids():
		assert_true(ref.has(db.species(StringName(id))["growth_rate"]), id)


func test_total_is_never_negative() -> void:
	assert_eq(ExpCalc.exp_for_level(&"medium_slow", 1), 0)


func test_level_for_exp() -> void:
	assert_eq(ExpCalc.level_for_exp(&"medium", 125000), 50)
	assert_eq(ExpCalc.level_for_exp(&"medium", 124999), 49)
	assert_eq(ExpCalc.level_for_exp(&"medium", 99999999), 100)


func test_exp_gain_formula() -> void:
	assert_eq(ExpCalc.exp_gain(50, 5, false, cfg), 35)  # floor(250/7)
	assert_eq(ExpCalc.exp_gain(50, 5, true, cfg), 52)  # floor(35*1.5)


func test_share_floor_min_one() -> void:
	assert_eq(ExpCalc.share(35, 2), 17)
	assert_eq(ExpCalc.share(1, 3), 1)
	assert_eq(ExpCalc.share(10, 0), 0)
