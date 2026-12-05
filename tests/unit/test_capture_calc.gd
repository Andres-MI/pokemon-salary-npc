extends GutTest
## Criterio 18: formula de captura. Valores esperados calculados aparte (PS max 53).

var db: GameData = TestFixtures.db()
var cfg: Dictionary = db.battle_cfg()


func _target(hp: int, status: String = "") -> PokemonInstance:
	var p: PokemonInstance = PokemonInstance.create(db, &"alpha", 20, TestFixtures.rng())
	assert_eq(p.max_hp(), 53)
	p.hp = hp
	p.status = StringName(status)
	return p


func test_a_and_b_values() -> void:
	# [catch_rate, hp, status, a, b] (b = 0 si captura segura)
	var table: Array = [
		[255, 53, "", 85, 49795], [255, 53, "slp", 170, 59217], [255, 1, "", 251, 65276], [255, 1, "slp", 502, 0],
		[45, 53, "", 15, 32274], [45, 53, "slp", 30, 38381], [45, 1, "", 44, 42237], [45, 1, "slp", 88, 50229],
		[3, 53, "", 1, 16399], [3, 53, "slp", 2, 19502], [3, 1, "", 2, 19502], [3, 1, "slp", 4, 23192],
	]
	for row: Array in table:
		var a: float = CaptureCalc.a_value(_target(row[1], row[2]), row[0], 1.0, cfg)
		assert_eq(a, float(row[3]), "a %s" % [row])
		if row[4] > 0:
			assert_eq(CaptureCalc.shake_threshold(a, cfg), row[4], "b %s" % [row])


func test_status_bonus_1_5() -> void:
	var a: float = CaptureCalc.a_value(_target(53, "par"), 45, 1.0, cfg)
	assert_eq(a, 22.5)


func test_a_at_least_255_is_certain() -> void:
	var r := TestFixtures.rng()
	for i: int in 50:
		assert_eq(CaptureCalc.shake_checks(_target(1, "slp"), 255, 1.0, cfg, r), 4)


func test_shake_probability_matches_b() -> void:
	var r := TestFixtures.rng(21)
	var first_pass: int = 0
	for i: int in 4000:
		if CaptureCalc.shake_checks(_target(53), 3, 1.0, cfg, r) >= 1:
			first_pass += 1
	assert_between(first_pass / 4000.0, 16399.0 / 65536.0 - 0.03, 16399.0 / 65536.0 + 0.03)


func test_shakes_are_between_0_and_4() -> void:
	var r := TestFixtures.rng(2)
	for i: int in 300:
		assert_between(CaptureCalc.shake_checks(_target(30), 45, 1.0, cfg, r), 0, 4)
