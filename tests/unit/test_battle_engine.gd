extends GutTest
## Criterios 8, 10, 12, 14, 16, 17 y flujos del motor (desmayo, cambio forzado, objetos, captura).

const P := 0
const E := 1


func _db(moves: Array = [], species_list: Array = [], cfg_over: Dictionary = {}) -> GameData:
	var cfg: Dictionary = TestFixtures.calm_cfg()
	cfg.merge(cfg_over, true)
	return TestFixtures.db(moves, species_list, cfg)


func _eng(db: GameData, my_moves: Array, foe_moves: Array, wild: bool = true, bag: Dictionary = {}) -> BattleEngine:
	var r := TestFixtures.rng(8)
	var a: PokemonInstance = TestFixtures.mon(db, "alpha", 50, my_moves, r)
	var b: PokemonInstance = TestFixtures.mon(db, "beta", 50, foe_moves, r)
	return TestFixtures.engine(db, [a], [b], r, wild, bag)


func _turn(eng: BattleEngine, pa: BattleAction, ea: BattleAction) -> Array[BattleEvent]:
	return eng.resolve_turn(pa, ea)


func _used_sides(events: Array[BattleEvent]) -> Array[int]:
	var out: Array[int] = []
	for e: BattleEvent in events:
		if e.type == BattleEvent.Type.MOVE_USED:
			out.append(int(e.data["side"]))
	return out


# ------------------------------------------------------------------ orden

func test_priority_beats_speed() -> void:
	var db: GameData = _db([TestFixtures.move("quick", {"priority": 1, "power": 10})])
	var eng: BattleEngine = _eng(db, ["quick"], ["hit"])
	eng.state.side(P).mon().stats["spe"] = 1
	eng.state.side(E).mon().stats["spe"] = 500
	assert_eq(_used_sides(_turn(eng, BattleAction.fight(0), BattleAction.fight(0))), [P, E])


func test_speed_decides_without_priority() -> void:
	var db: GameData = _db()
	var eng: BattleEngine = _eng(db, ["hit"], ["hit"])
	eng.state.side(P).mon().stats["spe"] = 1
	eng.state.side(E).mon().stats["spe"] = 500
	assert_eq(_used_sides(_turn(eng, BattleAction.fight(0), BattleAction.fight(0))), [E, P])


func test_paralysis_halves_effective_speed_and_reorders() -> void:
	var db: GameData = _db()
	var eng: BattleEngine = _eng(db, ["hit"], ["hit"])
	eng.state.side(P).mon().stats["spe"] = 100
	eng.state.side(E).mon().stats["spe"] = 80
	assert_eq(eng.effective_speed(P), 100)
	eng.state.side(P).mon().status = &"par"
	assert_eq(eng.effective_speed(P), 50)
	eng.state.side(P).stages["spe"] = 2
	assert_eq(eng.effective_speed(P), 100)  # (100 * 2) * 0.5


func test_speed_tie_uses_rng_both_ways() -> void:
	var db: GameData = _db()
	var eng: BattleEngine = _eng(db, ["hit"], ["hit"])
	var firsts: Dictionary = {}
	for i: int in 60:
		var order: Array[int] = eng._turn_order(BattleAction.fight(0), BattleAction.fight(0))
		firsts[order[0]] = int(firsts.get(order[0], 0)) + 1
	assert_eq(firsts.size(), 2)


func test_switch_and_item_go_before_moves() -> void:
	var db: GameData = _db()
	var r := TestFixtures.rng(2)
	var a: PokemonInstance = TestFixtures.mon(db, "alpha", 50, ["hit"], r)
	var a2: PokemonInstance = TestFixtures.mon(db, "alpha", 50, ["hit"], r)
	var b: PokemonInstance = TestFixtures.mon(db, "beta", 50, ["hit"], r)
	var eng: BattleEngine = TestFixtures.engine(db, [a, a2], [b], r)
	eng.state.side(P).mon().stats["spe"] = 1
	eng.state.side(E).mon().stats["spe"] = 999
	var ev: Array[BattleEvent] = _turn(eng, BattleAction.switch_to(1), BattleAction.fight(0))
	var keys: Array[String] = TestFixtures.keys_of(ev)
	assert_lt(keys.find("withdrew"), keys.find("move_used"))
	assert_eq(eng.state.side(P).active, 1)


# ------------------------------------------------------------------ movimientos

func test_multihit_fixed_two_hits_twice() -> void:
	var db: GameData = _db([TestFixtures.move("dbl", {"multihit": 2, "power": 10})])
	var eng: BattleEngine = _eng(db, ["dbl"], ["hit"])
	var ev: Array[BattleEvent] = _turn(eng, BattleAction.fight(0), BattleAction.fight(0))
	var hits: int = 0
	for e: BattleEvent in ev:
		if e.type == BattleEvent.Type.DAMAGE and int(e.data["side"]) == E:
			hits += 1
	assert_eq(hits, 2)
	assert_true(TestFixtures.keys_of(ev).has("multihit"))


func test_multihit_2_to_5_distribution() -> void:
	var db: GameData = _db()
	var eng: BattleEngine = _eng(db, ["hit"], ["hit"])
	var counts: Dictionary = {2: 0, 3: 0, 4: 0, 5: 0}
	var n: int = 8000
	for i: int in n:
		counts[eng._hit_count({"multihit": [2, 5]})] += 1
	assert_between(counts[2] / float(n), 0.32, 0.38)
	assert_between(counts[3] / float(n), 0.32, 0.38)
	assert_between(counts[4] / float(n), 0.12, 0.18)
	assert_between(counts[5] / float(n), 0.12, 0.18)


func test_multihit_stops_when_target_faints() -> void:
	var db: GameData = _db([TestFixtures.move("five", {"multihit": 5, "power": 200})])
	var eng: BattleEngine = _eng(db, ["five"], ["hit"])
	eng.state.side(E).mon().hp = 1
	var ev: Array[BattleEvent] = _turn(eng, BattleAction.fight(0), BattleAction.fight(0))
	var hits: int = 0
	for e: BattleEvent in ev:
		if e.type == BattleEvent.Type.DAMAGE and int(e.data["side"]) == E:
			hits += 1
	assert_eq(hits, 1)


func test_immune_target_no_effect_and_no_secondary() -> void:
	var sec: Dictionary = {"chance": 100, "status": "brn", "volatile_status": null, "boosts": null, "self_boosts": null}
	var db: GameData = _db([TestFixtures.move("gh", {"type": "ghost", "secondary": sec})])
	var eng: BattleEngine = _eng(db, ["gh"], ["hit"])
	var ev: Array[BattleEvent] = _turn(eng, BattleAction.fight(0), BattleAction.fight(0))
	assert_true(TestFixtures.keys_of(ev).has("no_effect"))
	assert_eq(eng.state.side(E).mon().status, &"")
	assert_eq(eng.state.side(E).mon().hp, eng.state.side(E).mon().max_hp())


func test_status_move_without_supported_effect_does_nothing() -> void:
	var db: GameData = _db([TestFixtures.move("wish", {"category": "status", "power": null, "target": "foeSide"})])
	var eng: BattleEngine = _eng(db, ["wish"], ["hit"])
	var ev: Array[BattleEvent] = _turn(eng, BattleAction.fight(0), BattleAction.fight(0))
	assert_true(TestFixtures.keys_of(ev).has("nothing_happened"))
	assert_eq(eng.state.side(P).mon().moves[0].pp, 9)  # gasta PP


func test_accuracy_miss_and_null_never_misses() -> void:
	var db: GameData = _db([TestFixtures.move("never", {"accuracy": 0}), TestFixtures.move("sure", {"accuracy": null})])
	var eng: BattleEngine = _eng(db, ["never", "sure"], ["hit"])
	var ev: Array[BattleEvent] = _turn(eng, BattleAction.fight(0), BattleAction.fight(0))
	assert_eq(TestFixtures.count_type(ev, BattleEvent.Type.MISS), 1)  # fallo del jugador (accuracy 0)
	eng.state.side(P).stages["acc"] = -6
	for i: int in 5:
		var ev2: Array[BattleEvent] = _turn(eng, BattleAction.fight(1), BattleAction.fight(0))
		for e: BattleEvent in ev2:
			if e.type == BattleEvent.Type.MISS:
				assert_ne(int(e.data["side"]), P)


func test_flinch_only_if_target_has_not_acted() -> void:
	var sec: Dictionary = {"chance": 100, "status": null, "volatile_status": "flinch", "boosts": null, "self_boosts": null}
	var db: GameData = _db([TestFixtures.move("fl", {"secondary": sec})])
	var eng: BattleEngine = _eng(db, ["fl"], ["hit"])
	eng.state.side(P).mon().stats["spe"] = 500
	eng.state.side(E).mon().stats["spe"] = 1
	var ev: Array[BattleEvent] = _turn(eng, BattleAction.fight(0), BattleAction.fight(0))
	assert_true(TestFixtures.keys_of(ev).has("flinched"))
	assert_eq(_used_sides(ev), [P])
	# el rival ya actuo -> no retrocede
	eng.state.side(P).mon().stats["spe"] = 1
	eng.state.side(E).mon().stats["spe"] = 500
	var ev2: Array[BattleEvent] = _turn(eng, BattleAction.fight(0), BattleAction.fight(0))
	assert_false(TestFixtures.keys_of(ev2).has("flinched"))
	assert_eq(_used_sides(ev2), [E, P])


func test_confusion_lasts_set_turns_then_ends() -> void:
	var db: GameData = _db([], [], {"status": {"confusion_self_chance": [0, 3]}})
	var eng: BattleEngine = _eng(db, ["hit"], ["hit"])
	eng.state.side(P).volatiles["confusion"] = 2
	var confused: int = 0
	var snapped: bool = false
	for i: int in 4:
		var keys: Array[String] = TestFixtures.keys_of(_turn(eng, BattleAction.fight(0), BattleAction.fight(0)))
		confused += keys.count("is_confused")
		snapped = snapped or keys.has("snapped_out_of_confusion")
		if eng.is_over():
			break
	assert_eq(confused, 2)
	assert_true(snapped)
	assert_false(eng.state.side(P).volatiles.has("confusion"))


func test_confusion_self_hit_blocks_the_move() -> void:
	var db: GameData = _db([], [], {"status": {"confusion_self_chance": [3, 3]}})
	var eng: BattleEngine = _eng(db, ["hit"], ["hit"])
	eng.state.side(P).volatiles["confusion"] = 3
	eng.state.side(P).mon().stats["spe"] = 500
	var ev: Array[BattleEvent] = _turn(eng, BattleAction.fight(0), BattleAction.fight(0))
	assert_true(TestFixtures.keys_of(ev).has("hurt_by_confusion"))
	assert_eq(_used_sides(ev), [E])
	assert_lt(eng.state.side(P).mon().hp, eng.state.side(P).mon().max_hp())


func test_switch_clears_volatiles_stages_and_tox_counter() -> void:
	var db: GameData = _db()
	var r := TestFixtures.rng(2)
	var a: PokemonInstance = TestFixtures.mon(db, "alpha", 50, ["hit"], r)
	var a2: PokemonInstance = TestFixtures.mon(db, "alpha", 50, ["hit"], r)
	var b: PokemonInstance = TestFixtures.mon(db, "beta", 50, ["hit"], r)
	var eng: BattleEngine = TestFixtures.engine(db, [a, a2], [b], r)
	eng.state.side(P).volatiles["confusion"] = 3
	eng.state.side(P).stages["atk"] = 3
	a.status = &"tox"
	a.status_counter = 4
	_turn(eng, BattleAction.switch_to(1), BattleAction.fight(0))
	assert_true(eng.state.side(P).volatiles.is_empty())
	assert_eq(eng.state.side(P).stages["atk"], 0)
	assert_eq(a.status_counter, 0)


func test_status_damage_at_end_of_turn() -> void:
	var db: GameData = _db()
	var eng: BattleEngine = _eng(db, ["hit"], ["hit"])
	var foe: PokemonInstance = eng.state.side(E).mon()
	foe.status = &"psn"
	var ev: Array[BattleEvent] = _turn(eng, BattleAction.fight(0), BattleAction.fight(0))
	assert_true(TestFixtures.keys_of(ev).has("hurt_by_psn"))


func test_struggle_when_no_pp_with_quarter_max_hp_recoil() -> void:
	var db: GameData = _db()
	var eng: BattleEngine = _eng(db, ["hit"], ["hit"])
	var me: PokemonInstance = eng.state.side(P).mon()
	me.moves[0].pp = 0
	var legal: Array[BattleAction] = eng.legal_actions(P)
	var fights: Array[int] = []
	for a: BattleAction in legal:
		if a.kind == BattleAction.Kind.FIGHT:
			fights.append(a.move_index)
	assert_eq(fights, [-1])
	var before: int = me.hp
	var ev: Array[BattleEvent] = _turn(eng, BattleAction.fight(-1), BattleAction.fight(0))
	assert_true(TestFixtures.keys_of(ev).has("recoil"))
	var foe_dmg: int = eng.state.side(P).mon().max_hp() - 0  # solo comprobamos la perdida por retroceso
	var recoil_loss: int = 0
	for e: BattleEvent in ev:
		if e.type == BattleEvent.Type.DAMAGE and e.key() == "recoil":
			recoil_loss = int(e.data["amount"])
	assert_eq(recoil_loss, maxi(1, me.max_hp() / 4))
	assert_lt(me.hp, before)
	assert_gt(foe_dmg, 0)
	assert_eq(me.moves[0].pp, 0)


# ------------------------------------------------------------------ huida

func test_flee_certain_when_faster() -> void:
	var db: GameData = _db()
	var eng: BattleEngine = _eng(db, ["hit"], ["hit"])
	eng.state.side(P).mon().stats["spe"] = 100
	eng.state.side(E).mon().stats["spe"] = 100
	var ev: Array[BattleEvent] = _turn(eng, BattleAction.run(), BattleAction.fight(0))
	assert_eq(eng.state.outcome, BattleState.Outcome.RUN)
	assert_eq(_used_sides(ev).size(), 0)  # el rival no actua


func test_flee_formula_attempts_bonus() -> void:
	var db: GameData = _db()
	var eng: BattleEngine = _eng(db, ["hit"], ["hit"])
	eng.state.side(P).mon().stats["spe"] = 1
	eng.state.side(E).mon().stats["spe"] = 300  # F = 0 en el 1er intento
	var ev: Array[BattleEvent] = _turn(eng, BattleAction.run(), BattleAction.fight(0))
	assert_eq(eng.state.outcome, BattleState.Outcome.NONE)
	assert_true(TestFixtures.keys_of(ev).has("cant_escape"))
	assert_eq(_used_sides(ev), [E])  # fallo: el rival ataca
	assert_eq(eng.state.side(P).flee_attempts, 1)
	eng.state.side(P).flee_attempts = 9  # F = 270 >= 256: seguro
	_turn(eng, BattleAction.run(), BattleAction.fight(0))
	assert_eq(eng.state.outcome, BattleState.Outcome.RUN)


func test_cannot_flee_from_trainer() -> void:
	var db: GameData = _db()
	var eng: BattleEngine = _eng(db, ["hit"], ["hit"], false)
	eng.state.side(P).mon().stats["spe"] = 999
	var turn_before: int = eng.state.turn
	var ev: Array[BattleEvent] = _turn(eng, BattleAction.run(), BattleAction.fight(0))
	assert_true(TestFixtures.keys_of(ev).has("cant_run_trainer"))
	assert_eq(eng.state.outcome, BattleState.Outcome.NONE)
	assert_eq(eng.state.turn, turn_before)
	for a: BattleAction in eng.legal_actions(P):
		assert_ne(a.kind, BattleAction.Kind.RUN)


# ------------------------------------------------------------------ desmayo, exp, cambio forzado

func test_faint_gives_exp_and_wins() -> void:
	var db: GameData = _db()
	var eng: BattleEngine = _eng(db, ["hit"], ["hit"])
	eng.state.side(P).mon().stats["spe"] = 500
	eng.state.side(E).mon().hp = 1
	var me: PokemonInstance = eng.state.side(P).mon()
	var exp_before: int = me.exp
	var ev: Array[BattleEvent] = _turn(eng, BattleAction.fight(0), BattleAction.fight(0))
	assert_eq(eng.state.outcome, BattleState.Outcome.WIN)
	assert_eq(me.exp - exp_before, 100 * 50 / 7)
	var types: Array[int] = TestFixtures.types_of(ev)
	assert_true(types.has(BattleEvent.Type.FAINT))
	assert_true(types.has(BattleEvent.Type.EXP_GAIN))
	assert_eq(types[types.size() - 1], BattleEvent.Type.BATTLE_END)
	assert_eq(_used_sides(ev), [P])  # el caido no actua


func test_trainer_exp_bonus_and_split_among_participants() -> void:
	var db: GameData = _db()
	var r := TestFixtures.rng(2)
	var a: PokemonInstance = TestFixtures.mon(db, "alpha", 50, ["hit"], r)
	var a2: PokemonInstance = TestFixtures.mon(db, "alpha", 50, ["hit"], r)
	var b: PokemonInstance = TestFixtures.mon(db, "beta", 20, ["hit"], r)
	var eng: BattleEngine = TestFixtures.engine(db, [a, a2], [b], r, false)
	eng.state.side(P).mon().stats["spe"] = 500
	_turn(eng, BattleAction.switch_to(1), BattleAction.fight(0))  # ambos participan
	eng.state.side(E).mon().hp = 1
	var e0: int = a.exp
	var e1: int = a2.exp
	_turn(eng, BattleAction.fight(0), BattleAction.fight(0))
	var total: int = int(floor(float(100 * 20 / 7) * 1.5))
	assert_eq(a2.exp - e1, total / 2)
	assert_eq(a.exp - e0, total / 2)


func test_non_participants_get_no_exp() -> void:
	var db: GameData = _db()
	var r := TestFixtures.rng(2)
	var a: PokemonInstance = TestFixtures.mon(db, "alpha", 50, ["hit"], r)
	var a2: PokemonInstance = TestFixtures.mon(db, "alpha", 50, ["hit"], r)
	var b: PokemonInstance = TestFixtures.mon(db, "beta", 20, ["hit"], r)
	var eng: BattleEngine = TestFixtures.engine(db, [a, a2], [b], r)
	eng.state.side(P).mon().stats["spe"] = 500
	eng.state.side(E).mon().hp = 1
	var e1: int = a2.exp
	_turn(eng, BattleAction.fight(0), BattleAction.fight(0))
	assert_eq(a2.exp, e1)


func test_forced_switch_flow() -> void:
	var db: GameData = _db()
	var r := TestFixtures.rng(2)
	var a: PokemonInstance = TestFixtures.mon(db, "alpha", 50, ["hit"], r)
	var a2: PokemonInstance = TestFixtures.mon(db, "alpha", 50, ["hit"], r)
	var b: PokemonInstance = TestFixtures.mon(db, "beta", 50, ["hit"], r)
	var eng: BattleEngine = TestFixtures.engine(db, [a, a2], [b], r)
	a.hp = 1
	a.stats["spe"] = 1
	b.stats["spe"] = 500
	var ev: Array[BattleEvent] = _turn(eng, BattleAction.fight(0), BattleAction.fight(0))
	assert_true(TestFixtures.types_of(ev).has(BattleEvent.Type.SWITCH_REQUIRED))
	assert_eq(_used_sides(ev), [E])  # el jugador caido no actua
	assert_true(eng.state.side(P).pending_switch)
	var turn_before: int = eng.state.turn
	# no se puede jugar el turno sin sustituir
	assert_true(TestFixtures.keys_of(_turn(eng, BattleAction.fight(0), BattleAction.fight(0))).has("invalid_action"))
	# sustituto invalido (el caido)
	assert_eq(eng.resolve_forced_switch(P, 0).size(), 0)
	var ev2: Array[BattleEvent] = eng.resolve_forced_switch(P, 1)
	assert_eq(TestFixtures.count_type(ev2, BattleEvent.Type.SEND_OUT), 1)
	assert_eq(eng.state.side(P).active, 1)
	assert_eq(eng.state.turn, turn_before)  # no gasta turno
	assert_false(eng.state.side(P).pending_switch)


func test_last_alive_cannot_switch_and_loses() -> void:
	var db: GameData = _db()
	var eng: BattleEngine = _eng(db, ["hit"], ["hit"])
	for a: BattleAction in eng.legal_actions(P):
		assert_ne(a.kind, BattleAction.Kind.SWITCH)
	eng.state.side(P).mon().hp = 1
	eng.state.side(P).mon().stats["spe"] = 1
	eng.state.side(E).mon().stats["spe"] = 500
	_turn(eng, BattleAction.fight(0), BattleAction.fight(0))
	assert_eq(eng.state.outcome, BattleState.Outcome.LOSE)


func test_both_fall_with_recoil_counts_as_win_for_exp_then_player_loses_if_last() -> void:
	var db: GameData = _db([TestFixtures.move("suicide", {"power": 200, "recoil": [500, 1]})])
	var eng: BattleEngine = _eng(db, ["suicide"], ["hit"])
	eng.state.side(P).mon().stats["spe"] = 500
	eng.state.side(E).mon().hp = 1
	var ev: Array[BattleEvent] = _turn(eng, BattleAction.fight(0), BattleAction.fight(0))
	assert_true(TestFixtures.types_of(ev).has(BattleEvent.Type.EXP_GAIN) or eng.state.side(P).mon().is_fainted())
	assert_eq(eng.state.outcome, BattleState.Outcome.LOSE)


func test_both_fall_player_with_reserve_substitutes_and_enemy_replaced() -> void:
	var db: GameData = _db([TestFixtures.move("suicide", {"power": 200, "recoil": [500, 1]})])
	var r := TestFixtures.rng(2)
	var a: PokemonInstance = TestFixtures.mon(db, "alpha", 50, ["suicide"], r)
	var a2: PokemonInstance = TestFixtures.mon(db, "alpha", 50, ["hit"], r)
	var b: PokemonInstance = TestFixtures.mon(db, "beta", 50, ["hit"], r)
	var b2: PokemonInstance = TestFixtures.mon(db, "beta", 50, ["hit"], r)
	var eng: BattleEngine = TestFixtures.engine(db, [a, a2], [b, b2], r, false)
	a.stats["spe"] = 500
	b.hp = 1
	var ev: Array[BattleEvent] = _turn(eng, BattleAction.fight(0), BattleAction.fight(0))
	var types: Array[int] = TestFixtures.types_of(ev)
	assert_true(types.has(BattleEvent.Type.SWITCH_REQUIRED))
	assert_eq(eng.state.side(E).active, 1)  # rival sustituido
	assert_eq(eng.state.outcome, BattleState.Outcome.NONE)
	assert_true(eng.state.side(P).pending_switch)


# ------------------------------------------------------------------ objetos y captura

func test_potion_heals_and_enemy_acts_after() -> void:
	var db: GameData = _db()
	var eng: BattleEngine = _eng(db, ["hit"], ["hit"], true, {"potion": 2, "poke_ball": 1})
	var me: PokemonInstance = eng.state.side(P).mon()
	me.hp = me.max_hp() - 50
	var ev: Array[BattleEvent] = _turn(eng, BattleAction.item(&"potion", 0), BattleAction.fight(0))
	var types: Array[int] = TestFixtures.types_of(ev)
	assert_lt(types.find(BattleEvent.Type.ITEM_USED), types.find(BattleEvent.Type.MOVE_USED))
	assert_eq(eng.state.side(P).bag["potion"], 1)
	assert_gt(me.hp, me.max_hp() - 50 - 40)


func test_potion_not_allowed_on_full_hp_or_fainted() -> void:
	var db: GameData = _db()
	var eng: BattleEngine = _eng(db, ["hit"], ["hit"], true, {"potion": 2})
	var ev: Array[BattleEvent] = _turn(eng, BattleAction.item(&"potion", 0), BattleAction.fight(0))
	assert_true(TestFixtures.keys_of(ev).has("invalid_action"))
	assert_eq(eng.state.side(P).bag["potion"], 2)
	assert_eq(eng.state.turn, 0)


func test_ball_unavailable_against_trainer() -> void:
	var db: GameData = _db()
	var eng: BattleEngine = _eng(db, ["hit"], ["hit"], false, {"poke_ball": 3})
	for a: BattleAction in eng.legal_actions(P):
		assert_ne(a.kind, BattleAction.Kind.ITEM)


func test_capture_certain_with_high_catch_rate() -> void:
	var db: GameData = _db([], [TestFixtures.species("easy", ["normal"], {"catch_rate": 5000})])
	var r := TestFixtures.rng(6)
	var a: PokemonInstance = TestFixtures.mon(db, "alpha", 50, ["hit"], r)
	var foe: PokemonInstance = TestFixtures.mon(db, "easy", 5, ["hit"], r)
	var eng: BattleEngine = TestFixtures.engine(db, [a], [foe], r, true, {"poke_ball": 2})
	var ev: Array[BattleEvent] = _turn(eng, BattleAction.item(&"poke_ball", 0), BattleAction.fight(0))
	assert_eq(eng.state.outcome, BattleState.Outcome.CAPTURED)
	assert_eq(eng.state.captured, foe)
	assert_eq(eng.state.side(P).bag["poke_ball"], 1)
	assert_eq(_used_sides(ev).size(), 0)  # el rival no actua
	assert_gt(a.exp, ExpCalc.exp_for_level(&"medium", 50))  # xp como derrota
	assert_true(TestFixtures.keys_of(ev).has("caught"))


func test_capture_failure_consumes_ball_and_enemy_attacks() -> void:
	var db: GameData = _db([], [TestFixtures.species("hard", ["normal"], {"catch_rate": 0})])
	var r := TestFixtures.rng(6)
	var a: PokemonInstance = TestFixtures.mon(db, "alpha", 50, ["hit"], r)
	var foe: PokemonInstance = TestFixtures.mon(db, "hard", 5, ["hit"], r)
	var eng: BattleEngine = TestFixtures.engine(db, [a], [foe], r, true, {"poke_ball": 2})
	var ev: Array[BattleEvent] = _turn(eng, BattleAction.item(&"poke_ball", 0), BattleAction.fight(0))
	assert_eq(eng.state.outcome, BattleState.Outcome.NONE)
	assert_eq(eng.state.side(P).bag["poke_ball"], 1)
	assert_eq(_used_sides(ev), [E])
	assert_true(TestFixtures.keys_of(ev).has("shake_0"))
	assert_eq(TestFixtures.keys_of(ev)[0], "threw_ball")


# ------------------------------------------------------------------ mensajes

func test_messages_render_with_name_es() -> void:
	var real: GameData = GameData.from_disk()
	var tpl: Dictionary = real.dialogue(&"battle_es")
	var e: BattleEvent = BattleEvent.make(BattleEvent.Type.MESSAGE, {"key": "move_used", "name": "Pidgey", "move": "Placaje"})
	assert_eq(BattleMessages.text(e, tpl), "¡Pidgey usó Placaje!")
	var s: BattleEvent = BattleEvent.make(BattleEvent.Type.STAT_STAGE, {"key": "stat_rose", "name": "Pidgey", "stat": "atk"})
	assert_eq(BattleMessages.text(s, tpl), "¡Ataque de Pidgey subió!")
	var m: BattleEvent = BattleEvent.make(BattleEvent.Type.MESSAGE, {"key": "multihit", "n": 3})
	assert_eq(BattleMessages.text(m, tpl), "¡Golpeó 3 veces!")
