extends GutTest
## Integracion de Elegidos/MC con examen, fabrica de combates y GameState (agenda, sueno, registro).

var db: GameData = GameData.from_disk()
var sched: Dictionary = db.elegidos_schedule()


func _party(level: int, n: int = 3) -> Array[PokemonInstance]:
	var out: Array[PokemonInstance] = []
	for i: int in n:
		out.append(PokemonInstance.create(db, &"pidgey", level, TestFixtures.rng(i + 1)))
	return out


func _day(cycle: int, cday: int) -> int:
	return ElegidoSchedule.day_of(sched, cycle, cday)


# ---- ExamShift

func test_exam_no_elegido_without_appointment() -> void:
	var s: McState = McState.new_seeded(1)
	for i: int in 60:
		var sh: ExamShift = ExamShift.start(db, db.exam(), TestFixtures.rng(i), McSimulation.exam_context(s, db, _day(0, 3)))
		for a: Dictionary in sh.aspirants:
			assert_false(a["elegido"], "sin cita no hay Elegido (elegido_chance 0)")


func test_exam_elegido_replaces_first_aspirant_on_appointment() -> void:
	var s: McState = McState.new_seeded(1)
	var ctx: Dictionary = McSimulation.exam_context(s, db, _day(0, 14))
	for i: int in 20:
		var sh: ExamShift = ExamShift.start(db, db.exam(), TestFixtures.rng(i), ctx)
		assert_true(sh.aspirants[0]["elegido"])
		assert_eq(sh.aspirants[0]["mc_app"]["visit_id"], "c0:ayto:14")
		assert_eq(sh.aspirants[0]["sprite"], ctx["app"]["sprite"])
		assert_eq(sh.aspirants[0]["skill"], 1.0)
		for k: int in range(1, sh.aspirants.size()):
			assert_false(sh.aspirants[k]["elegido"])


func test_exam_skin_at_most_one_and_respects_chance() -> void:
	var s: McState = McState.new_seeded(1)
	var ctx: Dictionary = McSimulation.exam_context(s, db, _day(0, 3))
	var with_skin: int = 0
	for i: int in 300:
		var sh: ExamShift = ExamShift.start(db, db.exam(), TestFixtures.rng(i), ctx)
		var n: int = 0
		for a: Dictionary in sh.aspirants:
			n += int(a.has("mc_skin"))
			assert_false(a["elegido"])
		assert_lte(n, 1)
		with_skin += n
	assert_gt(with_skin, 5)
	assert_lt(with_skin, 90)
	ctx["skin_chance"] = 1.0
	assert_true(ExamShift.start(db, db.exam(), TestFixtures.rng(1), ctx).aspirants[0].has("mc_skin"))


func test_exam_without_ctx_is_legacy_behaviour() -> void:
	var a: ExamShift = ExamShift.start(db, db.exam(), TestFixtures.rng(9))
	var b: ExamShift = ExamShift.start(db, db.exam(), TestFixtures.rng(9), {})
	assert_eq(a.aspirants.size(), b.aspirants.size())
	assert_eq(a.aspirants[0]["sprite"], b.aspirants[0]["sprite"])


# ---- BattleFactory

func test_rental_with_mc_app_uses_archetype_team_and_ai() -> void:
	var s: McState = McState.new_seeded(1)
	var app: Dictionary = McSimulation.appearance_at(s, db, _day(0, 14), &"manana", &"ayuntamiento")
	var eng: BattleEngine = BattleFactory.rental(db, db.exam(), {"elegido": true, "mc_app": app, "name": app["name"]}, _party(20), TestFixtures.rng(3))
	assert_true(eng.state.rental)
	assert_eq(eng.state.mc_app, &"c0:ayto:14")
	assert_eq(eng.state.side(1).trainer_name, app["name"])
	assert_eq(eng.state.side(1).party.size(), 4, "limit 3 del examen + 1 con m 7")
	for p: PokemonInstance in eng.state.side(1).party:
		assert_between(p.level, 20, 25)
	assert_true(eng.ai is TrainerAI)
	assert_true(eng.state.side(0).bag.is_empty())


func test_mc_battle_team_prize_and_retry_same_team() -> void:
	var s: McState = McState.new_seeded(1)
	var party: Array[PokemonInstance] = _party(20, 4)
	var app: Dictionary = McSimulation.appearance_at(s, db, _day(0, 6), &"tarde", &"ruta3")
	var picked: Array[PokemonInstance] = [party[0], party[1], party[2]]
	var e1: BattleEngine = BattleFactory.mc(db, s, app, party, picked, {}, 3, TestFixtures.rng(1))
	var e2: BattleEngine = BattleFactory.mc(db, s, app, party, picked, {}, 3, TestFixtures.rng(99))
	assert_eq(e1.state.mc_app, &"c0:ruta3:6")
	assert_false(e1.state.rental)
	assert_eq(e1.state.fine_pct, 25)
	var sp1: Array = []
	var sp2: Array = []
	for p: PokemonInstance in e1.state.side(1).party:
		sp1.append(p.species_id)
		assert_eq(p.level, DifficultyModel.mon_level(db.elegidos_cfg(), DifficultyModel.base_level(db.elegidos_cfg(), 20, 3, 0),
			int(db.mc(StringName(app["archetype"])).get("team", {}).get("level_mod", 0)), 20))
	for p: PokemonInstance in e2.state.side(1).party:
		sp2.append(p.species_id)
	assert_eq(sp1, sp2, "reintentar = mismo equipo")
	assert_eq(e1.state.prize_money, DifficultyModel.prize(db.elegidos_cfg(), BattleFactory.side_avg_level(e1.state.side(1)), 1.0))
	assert_eq(e1.state.side(1).bag, {"hyper_potion": 1})


func test_mc_battle_streak_lowers_enemy_level() -> void:
	var s: McState = McState.new_seeded(1)
	var party: Array[PokemonInstance] = _party(20, 3)
	var app: Dictionary = McSimulation.appearance_at(s, db, _day(0, 6), &"tarde", &"ruta3")
	var lv0: int = (BattleFactory.mc(db, s, app, party, party, {}, 3, TestFixtures.rng(1)) as BattleEngine).state.side(1).party[0].level
	s.losses_streak = 2
	var lv2: int = (BattleFactory.mc(db, s, app, party, party, {}, 3, TestFixtures.rng(1)) as BattleEngine).state.side(1).party[0].level
	assert_eq(lv0 - lv2, 2)


# ---- GameState (autoload)

func _new_game() -> void:
	var cls: Dictionary = DataDB.data.classes()[0]
	GameState.new_game(StringName(cls["id"]), &"f", StringName(cls["starters"][0]))


func test_game_state_sleep_runs_mc_days_and_emits() -> void:
	_new_game()
	watch_signals(GameState)
	GameState.player.calendar.day_index = 0
	var sum: Dictionary = GameState.sleep()
	assert_eq(sum["to_day"], 1)
	assert_signal_emitted(GameState, "mc_events")
	var kinds: Array = []
	for e: Dictionary in sum["mc"]:
		kinds.append(e["kind"])
	assert_has(kinds, &"badge")


func test_game_state_appearance_follows_day_and_slot() -> void:
	_new_game()
	var cal: Calendar = GameState.player.calendar
	cal.day_index = _day(0, 2)
	cal.slot = 0
	var app: Dictionary = GameState.mc_appearance(&"ruta3")
	assert_eq(app["visit_id"], "c0:ruta3:2")
	cal.slot = 2
	assert_true(GameState.mc_appearance(&"ruta3").is_empty())
	cal.slot = 1
	cal.day_index = _day(0, 3)
	assert_true(GameState.mc_appearance(&"ruta3").is_empty())


func test_game_state_record_applies_reputation_and_hides_visit() -> void:
	_new_game()
	GameState.player.calendar.day_index = _day(0, 2)
	GameState.player.calendar.slot = 0
	var before: int = GameState.player.reputation
	var r: Dictionary = GameState.mc_record(&"c0:ruta3:2", true)
	assert_eq(r["rep"], 8)
	assert_eq(GameState.player.reputation, before + 8)
	assert_true(GameState.mc_appearance(&"ruta3").is_empty(), "resuelta: ya no aparece")


func test_game_state_battle_outcome_records_mc_visit() -> void:
	_new_game()
	GameState.player.calendar.day_index = _day(0, 2)
	var st := BattleState.new()
	st.is_wild = false
	st.mc_app = &"c0:ruta3:2"
	st.outcome = BattleState.Outcome.LOSE
	GameState.apply_battle_outcome(st)
	assert_true(GameState.player.mc.is_done("c0:ruta3:2"))
	assert_eq(GameState.player.mc.losses_streak, 1)


func test_game_state_finish_shift_records_ayto_elegido() -> void:
	_new_game()
	GameState.player.calendar.day_index = _day(0, 14)
	GameState.player.calendar.slot = 0
	GameState.shift = ExamShift.start(DataDB.data, DataDB.data.exam(), TestFixtures.rng(1),
		McSimulation.exam_context(GameState.player.mc, DataDB.data, _day(0, 14)))
	GameState.shift.record_battle(true)
	GameState.finish_shift()
	assert_eq(GameState.player.mc.results["c0:ayto:14"], "win")
	assert_true(GameState.mc_appearance(&"ayuntamiento").is_empty())
