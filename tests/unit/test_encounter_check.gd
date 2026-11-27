extends GutTest
## EncounterCheck: probabilidad 10% (10000 tiradas +-1%), semilla fija.

var cfg: Dictionary = DataDB.balance(&"overworld")


func test_rate_is_ten_percent() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var hits: int = 0
	for i: int in 10000:
		if EncounterCheck.roll(cfg, rng):
			hits += 1
	assert_almost_eq(float(hits) / 10000.0, 0.10, 0.01)


func test_running_uses_run_chance_and_zero_cfg_never_hits() -> void:
	assert_eq(EncounterCheck.chance(cfg, true), 0.10)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for i: int in 200:
		assert_false(EncounterCheck.roll({}, rng))


func test_same_seed_same_result() -> void:
	var a := RandomNumberGenerator.new()
	var b := RandomNumberGenerator.new()
	a.seed = 7
	b.seed = 7
	for i: int in 50:
		assert_eq(EncounterCheck.roll(cfg, a), EncounterCheck.roll(cfg, b))
