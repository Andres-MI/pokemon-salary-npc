extends GutTest
## Criterios 3 a 7: formula de dano.

var real: GameData = GameData.from_disk()


func _ctx(over: Dictionary = {}) -> DamageContext:
	var c := DamageContext.new()
	c.db = real
	c.cfg = real.battle_cfg()
	c.level = 50
	c.power = 80
	c.attack = 100
	c.defense = 100
	c.move_type = &"normal"
	c.fixed_roll = 1.0
	c.no_crit = true
	for k: String in over:
		c.set(k, over[k])
	return c


func _dmg(ctx: DamageContext) -> int:
	return DamageCalc.compute(ctx, TestFixtures.rng()).damage


func test_reference_damage() -> void:
	assert_eq(_dmg(_ctx()), 37)
	assert_eq(_dmg(_ctx({"fixed_roll": 0.85})), 31)


func test_random_roll_stays_in_range() -> void:
	var r := TestFixtures.rng(5)
	for i: int in 500:
		var d: int = DamageCalc.compute(_ctx({"fixed_roll": -1.0}), r).damage
		assert_between(d, 31, 37)


func test_stab() -> void:
	assert_eq(_dmg(_ctx({"user_types": ["normal"]})), 55)  # floor(37*1.5)


func test_effectiveness() -> void:
	assert_eq(_dmg(_ctx({"move_type": &"fire", "target_types": ["grass"]})), 74)
	assert_eq(_dmg(_ctx({"move_type": &"fire", "target_types": ["grass", "bug"]})), 148)
	assert_eq(_dmg(_ctx({"move_type": &"fire", "target_types": ["water", "rock"]})), 9)  # 0.25x


func test_immunity_deals_zero() -> void:
	var res: DamageResult = DamageCalc.compute(_ctx({"move_type": &"ghost", "target_types": ["normal"]}), TestFixtures.rng())
	assert_eq(res.damage, 0)
	assert_eq(res.effectiveness, 0.0)


func test_crit_multiplies_and_ignores_bad_stages() -> void:
	assert_eq(_dmg(_ctx({"no_crit": false, "crit_override": 1})), 55)
	assert_eq(_dmg(_ctx({"no_crit": false, "crit_override": 1, "attack_stage": -2, "defense_stage": 2})), 55)
	assert_eq(_dmg(_ctx({"attack_stage": -2})), 19)  # sin critico se aplican


func test_crit_keeps_favorable_stages() -> void:
	var plain: int = _dmg(_ctx({"no_crit": false, "crit_override": 1}))
	var boosted: int = _dmg(_ctx({"no_crit": false, "crit_override": 1, "attack_stage": 2}))
	assert_gt(boosted, plain)


func test_crit_rate_ratio1_is_one_in_24() -> void:
	var r := TestFixtures.rng(42)
	var crits: int = 0
	for i: int in 24000:
		if DamageCalc.compute(_ctx({"no_crit": false}), r).crit:
			crits += 1
	assert_between(crits, 900, 1100)


func test_burn_halves_physical_only() -> void:
	assert_eq(_dmg(_ctx({"burned": true})), 18)
	assert_eq(_dmg(_ctx({"burned": true, "category": &"special"})), 37)


func test_fixed_damage() -> void:
	assert_eq(_dmg(_ctx({"fixed_damage": 40, "user_types": ["normal"]})), 40)
	assert_eq(_dmg(_ctx({"fixed_damage": "level"})), 50)
	assert_eq(_dmg(_ctx({"fixed_damage": 40, "move_type": &"ghost", "target_types": ["normal"]})), 0)


func test_minimum_damage_is_one() -> void:
	var ctx: DamageContext = _ctx({"power": 1, "attack": 1, "defense": 500, "level": 1,
		"move_type": &"fire", "target_types": ["water", "rock"]})
	assert_eq(_dmg(ctx), 1)  # base 2 * 0.25 = 0 -> minimo 1
