extends GutTest
## GameState: avance de tiempo, dormir, firma de alquiler, turno (usa el autoload; restaura el estado).

var _saved: PlayerState
var _shift: ExamShift
var _events: Array = []


func before_each() -> void:
	_saved = GameState.player
	_shift = GameState.shift
	GameState.player = PlayerState.new_game(DataDB.data, &"bug_catcher", &"f", &"caterpie", TestFixtures.rng(1), false)
	GameState.shift = null
	_events = []


func after_each() -> void:
	GameState.player = _saved
	GameState.shift = _shift


func test_advance_time_emits_slot_and_forced_sleep() -> void:
	watch_signals(GameState)
	GameState.player.calendar.points = 11
	GameState.advance_time(&"combat")
	assert_signal_emitted_with_parameters(GameState, "slot_changed", [&"tarde"])
	GameState.player.calendar.slot = 2
	GameState.player.calendar.points = 11
	GameState.advance_time(&"warp")
	assert_signal_emitted(GameState, "forced_sleep_due")


func test_sleep_summary_signals_and_ledger() -> void:
	watch_signals(GameState)
	var p: PlayerState = GameState.player
	p.add_money(500, &"prize")
	p.add_money(-100, &"shop")
	var s: Dictionary = GameState.sleep()
	assert_eq(s["from_text"], "Lunes 1")
	assert_eq(s["to_text"], "Martes 2")
	assert_eq(s["ledger"]["net"], 400)
	assert_eq(p.calendar.day_index, 1)
	assert_true(p.ledger.entries.is_empty(), "dia nuevo, libro vacio")
	assert_signal_emitted_with_parameters(GameState, "day_changed", [1])


func test_sleep_charges_rent_on_due_day_into_new_ledger() -> void:
	var p: PlayerState = GameState.player
	p.money = 4000
	assert_true(GameState.sign_rent(&"almazara"))
	assert_eq(p.money, 1000)
	var last: Dictionary = {}
	for i: int in 7:
		last = GameState.sleep()
	assert_eq(last["rent"].size(), 1)
	assert_eq(p.money, 400)
	assert_eq(p.ledger.totals()["rent"], -600)
	assert_true(GameState.active_goal().is_empty())


func test_sign_rent_fails_without_money() -> void:
	GameState.player.money = 10
	assert_false(GameState.sign_rent(&"almazara"))
	assert_eq(GameState.active_goal()["target"], 3000)


func test_shift_flow_pays_and_consumes_slot() -> void:
	var p: PlayerState = GameState.player
	assert_null(GameState.begin_shift(), "sin free_movement no hay turno")
	p.world.set_flag("free_movement")
	GameState.apply_civil_service()
	assert_false(GameState.shift_availability(&"")["open"], "el tramite tarda un dia")
	GameState.sleep()
	assert_true(GameState.shift_availability(&"")["open"])
	var s: ExamShift = GameState.begin_shift(TestFixtures.rng(1))
	assert_not_null(s)
	GameState.apply_battle_outcome(_rental_state(true))
	assert_eq(s.battles_done, 1)
	assert_eq(p.calendar.points, 0, "el combate de alquiler no suma puntos")
	var pay: int = GameState.finish_shift()
	assert_eq(p.money, pay)
	assert_eq(p.calendar.slot, 1)
	assert_null(GameState.shift)
	assert_eq(GameState.shift_availability(&"")["reason"], "done_today")


func _rental_state(won: bool) -> BattleState:
	var st := BattleState.new()
	st.is_wild = false
	st.rental = true
	st.outcome = BattleState.Outcome.WIN if won else BattleState.Outcome.LOSE
	return st


func test_normal_battle_and_heal_add_points() -> void:
	var p: PlayerState = GameState.player
	var st := BattleState.new()
	st.outcome = BattleState.Outcome.RUN
	GameState.apply_battle_outcome(st)
	assert_eq(p.calendar.points, 2)
	p.money = 1000
	GameState.visit_center()
	assert_eq(p.calendar.points, 3)


func test_lost_rental_does_not_send_to_center_or_charge() -> void:
	var p: PlayerState = GameState.player
	p.money = 800
	GameState.shift = ExamShift.start(DataDB.data, DataDB.data.exam(), TestFixtures.rng(2))
	GameState.apply_battle_outcome(_rental_state(false))
	assert_eq(p.money, 800)
	assert_true(bool(p.world.last_battle["rental"]))
	assert_false(GameState.shift.aspirants[0]["won"])
