extends GutTest
## GymDay: cola, goteras, reparto, cola del lider, Elegido/MC, reconstruccion, informe.

var db: GameData = GameData.from_disk()


func _cal() -> Dictionary:
	return db.balance(&"calendar")


func _repaired(p: PlayerState) -> void:
	p.gym.upgrades = [&"goteras"]


func test_open_stores_today_and_rebuild_is_identical() -> void:
	var p: PlayerState = GymFixtures.player(db)
	p.reputation = 30
	GymFixtures.hire(p, db, "becario")
	var d: GymDay = GymDay.open(db, p, &"manana")
	assert_false(p.gym.today.is_empty())
	var r: GymDay = GymDay.rebuild(db, p)
	assert_eq(JSON.stringify(r.queue), JSON.stringify(d.queue))
	assert_eq(JSON.stringify(r.sim), JSON.stringify(d.sim))
	assert_eq(JSON.stringify(r.leader_queue), JSON.stringify(d.leader_queue))
	assert_eq(r.leader_done, d.leader_done)


func test_rebuild_survives_save_round_trip_and_keeps_progress() -> void:
	var p: PlayerState = GymFixtures.player(db)
	var d: GymDay = GymDay.open(db, p, &"manana")
	assert_gt(d.leader_queue.size(), 0, "sin ayudantes todos te tocan")
	d.record_leader(p, 0, true)
	p.reputation = 77  # cambiar la reputacion a mitad no altera la cola: los parametros viajan en today
	var s: PlayerState = SaveCodec.decode(SaveCodec.migrate(JSON.parse_string(JSON.stringify(SaveCodec.encode(p, 1)))), db)
	var r: GymDay = GymDay.rebuild(db, s)
	assert_eq(JSON.stringify(r.queue), JSON.stringify(d.queue))
	assert_true(r.leader_done[0])
	assert_true(r.leader_won[0])
	assert_eq(r.next_leader(), 1)


func test_no_helpers_everyone_in_leader_queue() -> void:
	var p: PlayerState = GymFixtures.player(db)
	_repaired(p)
	var d: GymDay = GymDay.open(db, p, &"manana")
	assert_eq(d.arrivals.size(), 3)
	assert_eq(d.leader_queue.size(), 3)
	assert_eq(d.next_leader(), 0)


func test_leader_queue_is_those_who_beat_the_helper() -> void:
	var p: PlayerState = GymFixtures.player(db, &"fire", 3, 15, 5000, 40)
	_repaired(p)
	GymFixtures.hire(p, db, "becario")
	var d: GymDay = GymDay.open(db, p, &"manana")
	var expect: int = 0
	for i: int in d.sim.size():
		if d.sim[i]["outcome"] != &"helper_won":
			expect += 1
	assert_eq(d.leader_queue.size(), expect)
	assert_gte(d.sim.size(), 3)
	assert_ne(int(d.sim[2]["helper"]), -1, "con 1 ayudante y cap 3 los 3 primeros son suyos")


func test_goteras_make_some_flee_and_repair_stops_it() -> void:
	var fled: int = 0
	var total: int = 0
	for day: int in 120:
		var p: PlayerState = GymFixtures.player(db)
		p.calendar.day_index = day
		var d: GymDay = GymDay.open(db, p, &"manana")
		fled += d.fled.size()
		total += d.queue.size()
		assert_eq(d.fled.size() + d.arrivals.size(), d.queue.size())
	assert_almost_eq(float(fled) / total, 0.2, 0.05)
	var q: PlayerState = GymFixtures.player(db)
	_repaired(q)
	for day: int in 40:
		q.calendar.day_index = day
		assert_eq(GymDay.open(db, q, &"manana").fled.size(), 0)


func test_report_numbers_and_rep_cap() -> void:
	var p: PlayerState = GymFixtures.player(db)
	_repaired(p)
	p.reputation = 25
	var d: GymDay = GymDay.open(db, p, &"manana")
	d.leader_queue = [{"kind": &"npc"}, {"kind": &"npc"}, {"kind": &"npc"}, {"kind": &"npc"}, {"kind": &"npc"}, {"kind": &"npc"}]
	d.leader_done = [true, true, true, true, true, true]
	d.leader_won = [true, true, true, true, true, true]  # 6 x +2 = 12 -> tope 8
	var r: Dictionary = d.report(db, p.gym)
	assert_eq(r["leader_wins"], 6)
	assert_eq(r["rep_gain"], 8)
	assert_eq(r["rep"], 8)
	d.leader_won = [false, false, true, true, true, true]
	r = d.report(db, p.gym)
	assert_eq(r["rep_loss"], -2)
	assert_eq(r["badges"], 2)
	assert_eq(r["rep"], 8 - 2)


func test_report_income_typical_day() -> void:
	var p: PlayerState = GymFixtures.player(db)
	_repaired(p)
	p.gym.upgrades = [&"goteras", &"palomas"]
	p.reputation = 25
	var d: GymDay = GymDay.open(db, p, &"manana")
	var r: Dictionary = d.report(db, p.gym)
	assert_eq(r["arrived"], 3)
	assert_eq(r["fees"], 165)
	assert_eq(r["sponsor"], 25)
	assert_eq(r["income"], 190)


func test_elegido_visit_goes_last_and_only_once() -> void:
	var p: PlayerState = GymFixtures.player(db)
	_repaired(p)
	p.calendar.day_index = 14  # cday 14 del ciclo 0
	var d: GymDay = GymDay.open(db, p, &"manana")
	var last: Dictionary = d.leader_queue.back()
	assert_eq(last["kind"], &"mc")
	assert_eq(last["visit_id"], "c0:gym:14")
	assert_eq(d.visit, "c0:gym:14")
	# la resuelves: el dia 15 ya no vuelve
	McSimulation.record_visit(p.mc, db, "c0:gym:14", true)
	p.calendar.day_index = 15
	var d2: GymDay = GymDay.open(db, p, &"manana")
	assert_eq(d2.visit, "")
	for e: Dictionary in d2.leader_queue:
		assert_eq(e["kind"], &"npc")


func test_mc_visit_day_17_and_nothing_other_days() -> void:
	var p: PlayerState = GymFixtures.player(db)
	p.calendar.day_index = 17
	assert_eq(GymDay.open(db, p, &"tarde").visit, "c0:gym:17")
	p.calendar.day_index = 16
	assert_eq(GymDay.open(db, p, &"tarde").visit, "")
	p.calendar.day_index = 5
	assert_eq(GymDay.open(db, p, &"tarde").visit, "")


func test_record_leader_is_idempotent() -> void:
	var p: PlayerState = GymFixtures.player(db)
	var d: GymDay = GymDay.open(db, p, &"manana")
	d.record_leader(p, 0, true)
	d.record_leader(p, 0, false)
	assert_true(d.leader_won[0])
	d.record_leader(p, 99, true)
	assert_eq(d.pending_count(), d.leader_queue.size() - 1)


func test_sim_lines_format() -> void:
	var p: PlayerState = GymFixtures.player(db)
	_repaired(p)
	GymFixtures.hire(p, db, "cunado")
	var d: GymDay = GymDay.open(db, p, &"manana")
	var lines: Array[Dictionary] = d.sim_lines(db, p.gym)
	assert_eq(lines.size(), d.arrivals.size())
	assert_true([&"ui_gym_resumen_defendio", &"ui_gym_resumen_paso"].has(lines[2]["key"]), "cap 3: los 3 pasan por el ayudante")
	assert_true([&"ui_gym_resumen_defendio", &"ui_gym_resumen_paso"].has(lines[0]["key"]))
	assert_ne(lines[0]["vars"]["helper"], "")
	var texts: Dictionary = db.dialogue(&"gym_es")
	for l: Dictionary in lines:
		assert_true(texts.has(String(l["key"])))


func test_battle_factory_gym_builds_leader_team_and_enemy() -> void:
	var p: PlayerState = GymFixtures.player(db)
	_repaired(p)
	p.party[0].hp = 1
	var d: GymDay = GymDay.open(db, p, &"manana")
	var eng: BattleEngine = BattleFactory.gym(db, p, d, 0, TestFixtures.rng(1))
	var st: BattleState = eng.state
	assert_eq(st.gym_n, 0)
	assert_false(st.is_wild)
	assert_eq(st.prize_money, 0)
	assert_eq(st.side(BattleState.PLAYER).party.size(), 2)
	assert_eq(st.side(BattleState.PLAYER).party[0], p.party[0], "tus Pokemon, no copias")
	assert_eq(p.party[0].hp, p.party[0].max_hp(), "curado antes")
	assert_eq(st.side(BattleState.ENEMY).party.size(), (d.leader_queue[0]["specs"] as Array).size())
	assert_eq(st.side(BattleState.ENEMY).trainer_name, d.leader_queue[0]["name"])


func test_battle_factory_gym_mc_uses_gym_avg() -> void:
	var p: PlayerState = GymFixtures.player(db, &"fire", 2, 20)
	_repaired(p)
	p.calendar.day_index = 14
	var d: GymDay = GymDay.open(db, p, &"manana")
	var n: int = d.leader_queue.size() - 1
	var st: BattleState = BattleFactory.gym(db, p, d, n, TestFixtures.rng(1)).state
	assert_eq(st.mc_app, &"c0:gym:14")
	assert_eq(st.gym_n, n)
	var lv: int = BattleFactory.side_avg_level(st.side(BattleState.ENEMY))
	assert_between(lv, 18, 25)


func test_outcome_gym_has_no_prize_nor_fine() -> void:
	var p: PlayerState = GymFixtures.player(db)
	var st := BattleState.new()
	st.is_wild = false
	st.gym_n = 0
	st.prize_money = 500
	st.fine_pct = 50
	st.outcome = BattleState.Outcome.WIN
	var before: int = p.money
	assert_eq(BattleOutcome.apply(st, p)["money_delta"], 0)
	st.outcome = BattleState.Outcome.LOSE
	assert_eq(BattleOutcome.apply(st, p)["money_delta"], 0)
	assert_eq(p.money, before)


func test_state_gym_n_defaults_to_minus_one() -> void:
	assert_eq(BattleState.new().gym_n, -1)
