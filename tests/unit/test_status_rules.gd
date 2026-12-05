extends GutTest
## Criterios 11 y 12 (parte pura): estados y confusion.

var db: GameData = TestFixtures.db()
var cfg: Dictionary = db.battle_cfg()


func _mon(types_species: String = "alpha", level: int = 50) -> PokemonInstance:
	return PokemonInstance.create(db, StringName(types_species), level, TestFixtures.rng())


func test_type_immunities() -> void:
	var cases: Array = [["brn", "fire_mon"], ["psn", "alpha"], ["par", "sparky"], ["frz", "alpha"]]
	assert_true(StatusRules.can_apply(&"brn", _mon("alpha"), ["normal"], cfg))
	assert_false(StatusRules.can_apply(&"brn", _mon("fire_mon"), ["fire"], cfg))
	assert_false(StatusRules.can_apply(&"psn", _mon(), ["poison"], cfg))
	assert_false(StatusRules.can_apply(&"tox", _mon(), ["steel"], cfg))
	assert_false(StatusRules.can_apply(&"par", _mon(), ["electric"], cfg))
	assert_false(StatusRules.can_apply(&"frz", _mon(), ["ice"], cfg))
	assert_true(StatusRules.can_apply(&"slp", _mon(), ["electric"], cfg))
	assert_eq(cases.size(), 4)


func test_status_does_not_overwrite() -> void:
	var m: PokemonInstance = _mon()
	StatusRules.apply(&"brn", m, TestFixtures.rng(), cfg)
	assert_false(StatusRules.can_apply(&"par", m, ["normal"], cfg))


func test_paralysis_skips_25_percent() -> void:
	var m: PokemonInstance = _mon()
	m.status = &"par"
	var r := TestFixtures.rng(7)
	var skipped: int = 0
	for i: int in 4000:
		if not StatusRules.check_can_act(m, r, cfg)["can_act"]:
			skipped += 1
	assert_between(skipped / 4000.0, 0.22, 0.28)


func test_sleep_lasts_1_to_3_turns() -> void:
	var seen: Dictionary = {}
	var r := TestFixtures.rng(3)
	for i: int in 200:
		var m: PokemonInstance = _mon()
		StatusRules.apply(&"slp", m, r, cfg)
		var slept: int = 0
		while not StatusRules.check_can_act(m, r, cfg)["can_act"]:
			slept += 1
		seen[slept] = true
		assert_eq(m.status, &"")
	assert_eq(seen.keys().size(), 3)
	for n: int in seen:
		assert_between(n, 1, 3)


func test_freeze_thaws_20_percent() -> void:
	var r := TestFixtures.rng(9)
	var thawed: int = 0
	for i: int in 4000:
		var m: PokemonInstance = _mon()
		m.status = &"frz"
		if StatusRules.check_can_act(m, r, cfg)["can_act"]:
			thawed += 1
			assert_eq(m.status, &"")
	assert_between(thawed / 4000.0, 0.17, 0.23)


func test_end_of_turn_damage() -> void:
	var m: PokemonInstance = _mon("alpha", 50)  # PS = (115*50)/100 + 60 = 117
	var mx: int = m.max_hp()
	m.status = &"brn"
	assert_eq(StatusRules.end_of_turn_damage(m, cfg), mx / 16)
	m.status = &"psn"
	assert_eq(StatusRules.end_of_turn_damage(m, cfg), mx / 8)
	m.status = &"par"
	assert_eq(StatusRules.end_of_turn_damage(m, cfg), 0)


func test_toxic_counter_grows() -> void:
	var m: PokemonInstance = _mon()
	m.status = &"tox"
	var mx: int = m.max_hp()
	assert_eq(StatusRules.end_of_turn_damage(m, cfg), mx * 1 / 16)
	assert_eq(StatusRules.end_of_turn_damage(m, cfg), mx * 2 / 16)
	assert_eq(StatusRules.end_of_turn_damage(m, cfg), mx * 3 / 16)
	assert_eq(m.status_counter, 3)


func test_paralysis_halves_speed() -> void:
	var m: PokemonInstance = _mon()
	assert_eq(StatusRules.speed_mult(m, cfg), 1.0)
	m.status = &"par"
	assert_eq(StatusRules.speed_mult(m, cfg), 0.5)


func test_confusion_turns_and_self_hit_rate() -> void:
	var r := TestFixtures.rng(11)
	var lo: int = 99
	var hi: int = 0
	for i: int in 500:
		var t: int = StatusRules.roll_confusion_turns(r, cfg)
		lo = mini(lo, t)
		hi = maxi(hi, t)
	assert_eq(lo, 2)
	assert_eq(hi, 5)
	var hits: int = 0
	for i: int in 6000:
		if StatusRules.confusion_self_hit(r, cfg):
			hits += 1
	assert_between(hits / 6000.0, 0.303, 0.363)
