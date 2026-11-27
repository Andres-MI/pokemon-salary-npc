extends GutTest
## Criterios 9, 13, 14: handlers por campo de moves.json.


func _setup(moves: Array, cfg_over: Dictionary = {}) -> BattleEngine:
	var db: GameData = TestFixtures.db(moves, [], cfg_over)
	var r := TestFixtures.rng(4)
	var a: PokemonInstance = TestFixtures.mon(db, "alpha", 50, ["hit"], r)
	var b: PokemonInstance = TestFixtures.mon(db, "beta", 50, ["hit"], r)
	return TestFixtures.engine(db, [a], [b], r)


func _apply(eng: BattleEngine, move: Dictionary, dmg: int) -> Array[BattleEvent]:
	var ev: Array[BattleEvent] = []
	eng.resolver.apply(eng.state, 0, move, dmg, ev)
	return ev


func test_drain_min_one_and_proportional() -> void:
	var eng: BattleEngine = _setup([])
	var user: PokemonInstance = eng.state.side(0).mon()
	user.hp = 10
	_apply(eng, TestFixtures.move("d", {"drain": [1, 2]}), 1)
	assert_eq(user.hp, 11)  # floor(1/2)=0 -> min 1
	_apply(eng, TestFixtures.move("d", {"drain": [1, 2]}), 20)
	assert_eq(user.hp, 21)


func test_recoil_min_one_and_fraction() -> void:
	var eng: BattleEngine = _setup([])
	var user: PokemonInstance = eng.state.side(0).mon()
	var full: int = user.hp
	_apply(eng, TestFixtures.move("r", {"recoil": [1, 4]}), 1)
	assert_eq(user.hp, full - 1)
	_apply(eng, TestFixtures.move("r", {"recoil": [33, 100]}), 30)
	assert_eq(user.hp, full - 1 - 9)


func test_heal_caps_at_max_and_fails_when_full() -> void:
	var eng: BattleEngine = _setup([])
	var user: PokemonInstance = eng.state.side(0).mon()
	var heal_move: Dictionary = TestFixtures.move("h", {"category": "status", "power": null, "target": "self", "heal": [1, 2]})
	_apply(eng, heal_move, 0)
	assert_false(eng.resolver.applied)  # lleno
	user.hp = user.max_hp() - 5
	_apply(eng, heal_move, 0)
	assert_true(eng.resolver.applied)
	assert_eq(user.hp, user.max_hp())


func test_secondary_chance_rate() -> void:
	var eng: BattleEngine = _setup([])
	var foe: PokemonInstance = eng.state.side(1).mon()
	var move: Dictionary = TestFixtures.move("s", {"secondary": {"chance": 30, "status": "brn", "volatile_status": null, "boosts": null, "self_boosts": null}})
	var hits: int = 0
	for i: int in 10000:
		foe.status = &""
		_apply(eng, move, 10)
		if foe.status == &"brn":
			hits += 1
	assert_between(hits / 10000.0, 0.27, 0.33)


func test_secondary_needs_damage() -> void:
	var eng: BattleEngine = _setup([])
	var move: Dictionary = TestFixtures.move("s", {"secondary": {"chance": 100, "status": "brn", "volatile_status": null, "boosts": null, "self_boosts": null}})
	_apply(eng, move, 0)
	assert_eq(eng.state.side(1).mon().status, &"")
	_apply(eng, move, 5)
	assert_eq(eng.state.side(1).mon().status, &"brn")


func test_status_move_sets_status_and_boosts() -> void:
	var eng: BattleEngine = _setup([])
	_apply(eng, TestFixtures.move("t", {"category": "status", "power": null, "status": "par"}), 0)
	assert_eq(eng.state.side(1).mon().status, &"par")
	_apply(eng, TestFixtures.move("g", {"category": "status", "power": null, "boosts": {"atk": -1}}), 0)
	assert_eq(eng.state.side(1).stages["atk"], -1)
	_apply(eng, TestFixtures.move("sd", {"category": "status", "power": null, "target": "self", "boosts": {"atk": 2}}), 0)
	assert_eq(eng.state.side(0).stages["atk"], 2)
	_apply(eng, TestFixtures.move("sb", {"self_boosts": {"spe": 1}}), 5)
	assert_eq(eng.state.side(0).stages["spe"], 1)


func test_stage_at_limit_reports() -> void:
	var eng: BattleEngine = _setup([])
	eng.state.side(0).stages["atk"] = 6
	var ev: Array[BattleEvent] = _apply(eng, TestFixtures.move("sd", {"category": "status", "power": null, "target": "self", "boosts": {"atk": 1}}), 0)
	assert_true(TestFixtures.keys_of(ev).has("stat_max_up"))
	assert_eq(eng.state.side(0).stages["atk"], 6)


func test_unsupported_volatile_is_ignored() -> void:
	var eng: BattleEngine = _setup([])
	var ev: Array[BattleEvent] = _apply(eng, TestFixtures.move("tt", {"category": "status", "power": null, "volatile_status": "taunt"}), 0)
	assert_false(eng.resolver.applied)
	assert_eq(ev.size(), 0)
	assert_true(eng.state.side(1).volatiles.is_empty())


func test_confusion_volatile_applies_with_2_to_5_turns() -> void:
	var eng: BattleEngine = _setup([])
	_apply(eng, TestFixtures.move("c", {"category": "status", "power": null, "volatile_status": "confusion"}), 0)
	assert_between(int(eng.state.side(1).volatiles["confusion"]), 2, 5)
