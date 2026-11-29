extends GutTest
## GameState del gimnasio: abrir/cerrar jornada, resultado del combate manual, dormir (alquiler y sueldos), guardado a mitad.

var db: GameData = DataDB.data


func before_each() -> void:
	GameState.new_game(&"bug_catcher", &"f", GymFixtures.species_of(db, &"fire"))
	GameState.player = GymFixtures.player(db, &"fire", 2, 12, 3000, 25)
	GameState.player.gym.upgrades = [&"goteras", &"palomas"]


func _win(n: int, mc: StringName = &"") -> BattleState:
	var st := BattleState.new()
	st.is_wild = false
	st.gym_n = n
	st.mc_app = mc
	st.outcome = BattleState.Outcome.WIN
	return st


func test_open_close_day_pays_and_signals() -> void:
	watch_signals(GameState)
	assert_true(bool(GameState.gym_availability()["open"]))
	var d: GymDay = GameState.open_gym_day()
	assert_not_null(d)
	assert_signal_emitted(GameState, "gym_day_opened")
	assert_eq(GameState.player.calendar.slot, 1)
	assert_null(GameState.open_gym_day(), "1 jornada al dia")
	var money: int = GameState.player.money
	var r: Dictionary = GameState.close_gym_day()
	assert_eq(GameState.player.money, money + int(r["income"]))
	assert_eq(r["arrived"], 3)
	assert_signal_emitted(GameState, "gym_day_closed")
	assert_null(GameState.gym_day)
	assert_eq(GameState.close_gym_day(), {})


func test_manual_battle_outcome_records_without_prize_or_time() -> void:
	var d: GymDay = GameState.open_gym_day()
	var points: int = GameState.player.calendar.points
	var money: int = GameState.player.money
	var res: Dictionary = GameState.apply_battle_outcome(_win(0))
	assert_eq(res["money_delta"], 0)
	assert_eq(GameState.player.money, money)
	assert_eq(GameState.player.calendar.points, points, "el combate manual no suma puntos de accion")
	assert_true(d.leader_done[0])
	assert_true(d.leader_won[0])
	var r: Dictionary = GameState.close_gym_day()
	assert_eq(r["leader_wins"], 1)
	assert_eq(r["rep"], 2)
	assert_eq(GameState.player.reputation, 27)


func test_loss_has_no_fine_and_costs_rep() -> void:
	GameState.open_gym_day()
	var st: BattleState = _win(0)
	st.outcome = BattleState.Outcome.LOSE
	st.fine_pct = 50
	var money: int = GameState.player.money
	GameState.apply_battle_outcome(st)
	assert_eq(GameState.player.money, money)
	var r: Dictionary = GameState.close_gym_day()
	assert_eq(r["badges"], 1)
	assert_eq(r["rep"], -1)


func test_elegido_in_gym_uses_elegido_reputation_not_plus2() -> void:
	GameState.player.calendar.day_index = 14
	var d: GymDay = GameState.open_gym_day()
	var n: int = d.leader_queue.size() - 1
	assert_eq(d.leader_queue[n]["kind"], &"mc")
	var res: Dictionary = GameState.apply_battle_outcome(_win(n, &"c0:gym:14"))
	assert_eq(res["mc"]["rep"], 8)
	assert_eq(GameState.player.reputation, 25 + 8)
	var r: Dictionary = GameState.close_gym_day()
	assert_eq(r["leader_wins"], 0, "el Elegido no cuenta como +2")
	assert_eq(r["mc"].size(), 1)
	assert_true(GameState.player.mc.is_done("c0:gym:14"))


func test_save_mid_jornada_resumes_same_queue() -> void:
	var d: GymDay = GameState.open_gym_day()
	GameState.apply_battle_outcome(_win(0))
	var data: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	var queue: String = JSON.stringify(d.queue)
	GameState.new_game(&"bug_catcher", &"f", GymFixtures.species_of(db, &"fire"))
	GameState.from_dict(data)
	assert_not_null(GameState.gym_day)
	assert_eq(JSON.stringify(GameState.gym_day.queue), queue)
	assert_true(GameState.gym_day.leader_done[0])
	assert_eq(GameState.gym_day.next_leader(), 1)


func test_sleeping_with_open_jornada_settles_it() -> void:
	GameState.open_gym_day()
	var money: int = GameState.player.money
	GameState.sleep()
	assert_gt(GameState.player.money, money - 1, "se liquido la jornada antes de dormir")
	assert_true(GameState.player.gym.today.is_empty())
	assert_eq(GameState.player.gym.history.size(), 1)


func test_sleep_charges_rent_and_wages_and_reports_events() -> void:
	GameState.player.calendar.day_index = 6
	GameState.player.gym.jornada_done_day = 6
	GymFixtures.hire(GameState.player, db, "becario")
	GameState.player.gym.helpers[0]["hired_day"] = -30
	var money: int = GameState.player.money
	watch_signals(GameState)
	var summary: Dictionary = GameState.sleep()
	assert_eq(GameState.player.money, money - 600 - 100)
	assert_eq(summary["rent"].size(), 1)
	assert_true((summary["gym"] as Array).any(func(e: Dictionary) -> bool: return e["kind"] == &"wage"))
	assert_signal_emitted(GameState, "gym_events")


func test_missing_medal_on_sleep_costs_rep() -> void:
	GameState.player.calendar.day_index = 15
	GameState.player.gym.jornada_done_day = 15
	GameState.player.gym.opened_day = 15
	var rep: int = GameState.player.reputation
	GameState.sleep()
	assert_eq(GameState.player.reputation, rep - 3)
	assert_eq(GameState.player.gym.medals_lost, 1)
	assert_eq(GameState.player.mc.results["c0:gym:15"], "missed")


func test_found_gym_through_game_state() -> void:
	var p: PlayerState = PlayerState.new_game(db, &"bug_catcher", &"f", GymFixtures.species_of(db, &"fire"), TestFixtures.rng(1), false)
	p.add_pokemon(PokemonInstance.create(db, GymFixtures.species_of(db, &"fire", 1), 5, TestFixtures.rng(2)))
	p.rent = RentContract.sign(&"almazara", db.buildings()["almazara"], 0)
	GameState.player = p
	watch_signals(GameState)
	var uids: Array[int] = [1, 2]
	assert_true(GameState.found_gym(&"fire", "Mi gimnasio", uids)["ok"])
	assert_signal_emitted(GameState, "gym_changed")
	assert_true(GameState.player.gym.open)
