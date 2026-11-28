extends GutTest
## Criterios 2-5, 7, 11, 13: determinismo, sorteo, visitas, resultados, recompensas, historial.

var db: GameData = GameData.from_disk()
var sched: Dictionary = db.elegidos_schedule()


func _day(cycle: int, cday: int) -> int:
	return ElegidoSchedule.day_of(sched, cycle, cday)


func test_rng_is_stable_across_versions() -> void:
	assert_eq(McSimulation.mix(1), -7995527694508729151, "splitmix64 de referencia")
	var a: RandomNumberGenerator = McSimulation.rng_for(42, 7, &"x")
	var b: RandomNumberGenerator = McSimulation.rng_for(42, 7, &"x")
	for i: int in 10:
		assert_eq(a.randi(), b.randi())
	assert_ne(McSimulation.rng_for(42, 7, &"x").randi(), McSimulation.rng_for(42, 8, &"x").randi())
	assert_ne(McSimulation.rng_for(42, 7, &"x").randi(), McSimulation.rng_for(42, 7, &"y").randi())
	assert_ne(McSimulation.rng_for(42, 7, &"x").randi(), McSimulation.rng_for(43, 7, &"x").randi())


func test_same_seed_same_cycles_other_seed_differs() -> void:
	var a: McState = McState.new_seeded(77)
	var b: McState = McState.new_seeded(77)
	var seq_a: Array = []
	var seq_c: Array = []
	var c: McState = McState.new_seeded(78)
	for cy: int in 12:
		assert_eq(McSimulation.who(a, db, cy, "elegido"), McSimulation.who(b, db, cy, "elegido"))
		assert_eq(McSimulation.who(a, db, cy, "mc"), McSimulation.who(b, db, cy, "mc"))
		seq_a.append(McSimulation.who(a, db, cy, "elegido"))
		seq_c.append(McSimulation.who(c, db, cy, "elegido"))
	assert_ne(seq_a, seq_c)


func test_cycle0_is_classic_then_no_repeats_and_mc_differs() -> void:
	var s: McState = McState.new_seeded(5)
	assert_eq(String(McSimulation.archetype_for(s, db, 0)), String(sched["first_cycle_archetype"]))
	assert_true(bool(db.mc(McSimulation.archetype_for(s, db, 0))["classic"]))
	for cy: int in range(1, 40):
		var prev: StringName = McSimulation.archetype_for(s, db, cy - 1)
		var cur: StringName = McSimulation.archetype_for(s, db, cy)
		assert_ne(cur, prev, "ciclo %d repite" % cy)
		var mc: StringName = McSimulation.mc_archetype_for(s, db, cy)
		assert_ne(mc, cur)
		assert_false(bool(db.mc(mc)["classic"]))
	# el orden de consulta no cambia el resultado (cache)
	var s2: McState = McState.new_seeded(5)
	assert_eq(McSimulation.archetype_for(s2, db, 30), McSimulation.archetype_for(s, db, 30))


func test_all_archetypes_get_drawn() -> void:
	var s: McState = McState.new_seeded(9)
	var seen: Dictionary = {}
	for cy: int in 200:
		seen[McSimulation.archetype_for(s, db, cy)] = true
	assert_eq(seen.size(), db.mc_ids().size())


func test_appearance_only_on_visit_days_and_slots() -> void:
	var s: McState = McState.new_seeded(1)
	for cday: int in 21:
		for slot: StringName in [&"manana", &"tarde", &"noche"]:
			var app: Dictionary = McSimulation.appearance_at(s, db, _day(1, cday), slot, &"ruta3")
			var want: bool = [2, 4, 6, 8, 10, 12].has(cday) and slot != &"noche"
			assert_eq(not app.is_empty(), want, "cday %d %s" % [cday, slot])
			if want:
				assert_eq(String(app["kind"]), "elegido" if [2, 6, 10].has(cday) else "mc")
				assert_eq(app["visit_id"], "c1:ruta3:%d" % cday)
				assert_eq(app["m"], DifficultyModel.band(ElegidoSchedule.medals(sched, cday)))
				var who_role: Dictionary = McSimulation.who(s, db, 1, String(app["kind"]))
				assert_eq(app["archetype"], who_role["archetype"])
				assert_eq(app["name"], who_role["name"])


func test_ayuntamiento_elegido_only_once_in_14_15() -> void:
	var s: McState = McState.new_seeded(1)
	for cday: int in 21:
		var app: Dictionary = McSimulation.appearance_at(s, db, _day(0, cday), &"manana", &"ayuntamiento")
		assert_eq(not app.is_empty(), [14, 15].has(cday))
	var first: Dictionary = McSimulation.appearance_at(s, db, _day(0, 14), &"manana", &"ayuntamiento")
	assert_false(first["done"])
	McSimulation.record_visit(s, db, first["visit_id"], true)
	var second: Dictionary = McSimulation.appearance_at(s, db, _day(0, 15), &"manana", &"ayuntamiento")
	assert_true(second["done"], "solo uno de los dos dias")


func test_visit_done_after_battle_win_or_lose_and_no_repeat() -> void:
	var s: McState = McState.new_seeded(1)
	var id: String = "c0:ruta3:2"
	var r: Dictionary = McSimulation.record_visit(s, db, id, false)
	assert_true(s.is_done(id))
	assert_eq(r["rep"], 1)
	var again: Dictionary = McSimulation.record_visit(s, db, id, false)
	assert_true(again["duplicate"])
	assert_eq(again["rep"], 0)
	assert_eq(s.losses_streak, 1, "una sola vez")
	assert_true(McSimulation.appearance_at(s, db, _day(0, 2), &"manana", &"ruta3")["done"])


func test_streak_plus_one_on_loss_zero_on_win_untouched_on_missed() -> void:
	var s: McState = McState.new_seeded(1)
	McSimulation.record_visit(s, db, "c0:ruta3:2", false)
	McSimulation.record_visit(s, db, "c0:ruta3:4", false)
	assert_eq(s.losses_streak, 2)
	McSimulation.on_new_day(s, db, _day(0, 7))  # el dia 6 (visita) pasa sin ir: no toca la racha
	assert_eq(s.losses_streak, 2)
	McSimulation.record_visit(s, db, "c0:ruta3:8", true)
	assert_eq(s.losses_streak, 0)


func test_reputation_first_win_bonus_cap_and_loss_once() -> void:
	var s: McState = McState.new_seeded(1)
	var r1: Dictionary = McSimulation.record_visit(s, db, "c0:ruta3:2", true)
	assert_eq(r1["rep"], 8)
	assert_true(r1["first"])
	assert_eq(McSimulation.record_visit(s, db, "c0:ruta3:4", true)["rep"], 2, "MC secundario")
	assert_eq(McSimulation.record_visit(s, db, "c0:ruta3:6", true)["rep"], 4, "ya no es la primera")
	assert_eq(McSimulation.record_visit(s, db, "c0:ruta3:8", true)["rep"], 2)
	assert_eq(McSimulation.record_visit(s, db, "c0:ruta3:10", true)["rep"], 0, "tope 16 por ciclo (8+2+4+2)")
	assert_eq(int(s.rep_cycle["gained"]), 16)
	var l: Dictionary = McSimulation.record_visit(s, db, "c0:ruta3:12", false)
	assert_eq(l["rep"], 1, "aguantar fuera del tope")
	assert_eq(int(s.rep_cycle["gained"]), 16)
	# ciclo nuevo: tope nuevo
	assert_eq(McSimulation.record_visit(s, db, "c1:ruta3:2", true)["rep"], 8)


func test_ayto_visit_gives_no_rep_nor_streak() -> void:
	var s: McState = McState.new_seeded(1)
	s.losses_streak = 2
	var r: Dictionary = McSimulation.record_visit(s, db, "c0:ayto:14", true)
	assert_eq(r["rep"], 0)
	assert_eq(s.losses_streak, 2)
	assert_eq(s.results["c0:ayto:14"], "win")


func test_n_days_in_a_row_equals_state_when_replayed() -> void:
	var a: McState = McState.new_seeded(31)
	var b: McState = McState.new_seeded(31)
	var ev_a: Array = []
	var ev_b: Array = []
	for d: int in range(1, 90):
		ev_a.append_array(McSimulation.on_new_day(a, db, d))
	for d: int in range(1, 90):
		ev_b.append_array(McSimulation.on_new_day(b, db, d))
	assert_eq(ev_a, ev_b)
	assert_eq(JSON.stringify(a.to_dict()), JSON.stringify(b.to_dict()))
	# cargar a mitad y seguir == seguir sin cargar
	var c: McState = McState.new_seeded(31)
	for d: int in range(1, 50):
		McSimulation.on_new_day(c, db, d)
	c = McState.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	for d: int in range(50, 90):
		McSimulation.on_new_day(c, db, d)
	assert_eq(JSON.stringify(c.to_dict()), JSON.stringify(a.to_dict()))


func test_events_badges_missed_and_crown() -> void:
	var s: McState = McState.new_seeded(2)
	var badges: Array = []
	var missed: Array = []
	var crowned: int = 0
	for d: int in range(1, 21):
		for e: Dictionary in McSimulation.on_new_day(s, db, d):
			match e["kind"]:
				&"badge":
					badges.append(e["n"])
				&"missed":
					missed.append(e["visit_id"])
				&"crowned":
					crowned += 1
	assert_eq(badges, [1, 2, 3, 4, 5, 6, 7, 8])
	assert_eq(crowned, 1)
	assert_eq(missed.size(), 7, "6 visitas de ruta3 + la del ayuntamiento")
	assert_true(missed.has("c0:ayto:15"))
	assert_true(missed.has("c0:ruta3:2"))


func test_cycle_close_adds_history_once_with_results() -> void:
	var s: McState = McState.new_seeded(2)
	McSimulation.record_visit(s, db, "c0:ruta3:2", true)
	var ended: int = 0
	for d: int in range(1, 22):
		for e: Dictionary in McSimulation.on_new_day(s, db, d):
			if e["kind"] == &"cycle_end":
				ended += 1
	assert_eq(ended, 1)
	assert_eq(s.history.size(), 1)
	var h: Dictionary = s.history[0]
	assert_eq(h["cycle"], 0)
	assert_eq(h["archetype"], "elegido")
	assert_eq(h["medals"], 8)
	assert_eq(h["results"]["c0:ruta3:2"], "win")
	assert_eq(h["results"]["c0:ruta3:6"], "missed")
	assert_true(s.results.is_empty())
	McSimulation.on_new_day(s, db, 21)
	assert_eq(s.history.size(), 1, "idempotente")


func test_jump_of_several_cycles_closes_all() -> void:
	var s: McState = McState.new_seeded(2)
	McSimulation.on_new_day(s, db, 70)
	assert_eq(s.history.size(), 3)


func test_exam_context_elegido_then_skin() -> void:
	var s: McState = McState.new_seeded(4)
	var ctx14: Dictionary = McSimulation.exam_context(s, db, _day(0, 14))
	assert_false(ctx14["app"].is_empty())
	assert_true(ctx14["skin"].is_empty())
	var ctx3: Dictionary = McSimulation.exam_context(s, db, _day(0, 3))
	assert_true(ctx3["app"].is_empty())
	assert_eq(ctx3["skin"]["visit_id"], "c0:ayto_mc")
	assert_almost_eq(float(ctx3["skin_chance"]), 0.10, 0.0001)
	McSimulation.mark_exam_skin(s, "c0:ayto_mc")
	assert_true(McSimulation.exam_context(s, db, _day(0, 3))["skin"].is_empty(), "1 por ciclo")
