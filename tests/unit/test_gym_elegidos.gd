extends GutTest
## Elegidos/MC en el gimnasio: visitas de data/elegidos/schedule.json -> visits.gimnasio, una sola vez, "entregada" si no abres.

var db: GameData = GameData.from_disk()
var sched: Dictionary = db.elegidos_schedule()


func _day(cycle: int, cday: int) -> int:
	return ElegidoSchedule.day_of(sched, cycle, cday)


func test_schedule_has_gym_visits() -> void:
	var v: Dictionary = sched["visits"]["gimnasio"]
	assert_true(ElegidoSchedule.has_day(v["elegido"], 14) and ElegidoSchedule.has_day(v["elegido"], 15))
	assert_true(ElegidoSchedule.has_day(v["mc"], 17))
	assert_eq(v["slots"], ["manana", "tarde"])
	assert_eq(ElegidoSchedule.visit_kind_at(sched, "gym", 14), "elegido")
	assert_eq(ElegidoSchedule.visit_kind_at(sched, "gym", 17), "mc")
	assert_eq(ElegidoSchedule.visit_kind_at(sched, "gym", 5), "")
	assert_eq(ElegidoSchedule.visit_id(2, "gym", 15), "c2:gym:15")


func test_appearance_days_and_slots() -> void:
	var s: McState = McState.new_seeded(3)
	for cday: int in 21:
		for slot: StringName in [&"manana", &"tarde", &"noche"]:
			var app: Dictionary = McSimulation.appearance_at(s, db, _day(1, cday), slot, &"gimnasio")
			var want: bool = [14, 15, 17].has(cday) and slot != &"noche"
			assert_eq(not app.is_empty(), want, "cday %d %s" % [cday, slot])
			if want:
				assert_eq(app["visit_id"], "c1:gym:%d" % cday)
				assert_eq(app["kind"], "mc" if cday == 17 else "elegido")
				assert_eq(app["m"], 7, "tope 7 (medalla 8 = banda 7)")


func test_only_one_of_14_15_and_no_repeat() -> void:
	var s: McState = McState.new_seeded(3)
	var first: Dictionary = McSimulation.appearance_at(s, db, _day(0, 14), &"manana", &"gimnasio")
	assert_false(first["done"])
	McSimulation.record_visit(s, db, first["visit_id"], true)
	assert_true(McSimulation.appearance_at(s, db, _day(0, 14), &"tarde", &"gimnasio")["done"])
	assert_true(McSimulation.appearance_at(s, db, _day(0, 15), &"manana", &"gimnasio")["done"])
	assert_false(McSimulation.appearance_at(s, db, _day(0, 17), &"manana", &"gimnasio")["done"], "el MC es otra visita")


func test_already_taken_at_ayuntamiento_changes_nothing() -> void:
	var s: McState = McState.new_seeded(3)
	McSimulation.record_visit(s, db, "c0:ayto:14", true)
	assert_true(McSimulation.appearance_at(s, db, _day(0, 15), &"manana", &"gimnasio")["done"])


func test_ayuntamiento_has_no_elegido_once_gym_took_it() -> void:
	# con gimnasio abierto el flujo del turno ya no se ofrece (ExamShift.availability = gym_open); la visita del gimnasio
	# resuelta marca ademas el Ayuntamiento como pasado: no hay dos medallas 8
	var s: McState = McState.new_seeded(3)
	McSimulation.record_visit(s, db, "c0:gym:14", true)
	var ev: Array[Dictionary] = []
	for d: int in range(_day(0, 15), _day(0, 17)):
		ev.append_array(McSimulation.on_new_day(s, db, d, true))
	assert_false(ev.any(func(e: Dictionary) -> bool: return e["kind"] == &"missed" and String(e["visit_id"]).begins_with("c0:gym:1")))


func test_not_opening_marks_medal_given_as_missed() -> void:
	var s: McState = McState.new_seeded(3)
	var ev: Array[Dictionary] = []
	for d: int in range(_day(0, 14), _day(0, 17) + 2):
		ev.append_array(McSimulation.on_new_day(s, db, d, true))
	var missed: Array = ev.filter(func(e: Dictionary) -> bool: return e["kind"] == &"missed").map(func(e: Dictionary) -> String: return e["visit_id"])
	assert_true(missed.has("c0:gym:15"), str(missed))
	assert_true(missed.has("c0:gym:17"), "el MC tambien queda perdido, sin penalizacion")
	assert_false(missed.has("c0:gym:14"))
	assert_eq(s.results["c0:gym:15"], "missed")
	var p: PlayerState = GymFixtures.player(db, &"fire", 2, 10, 0, 10)
	var out: Array[Dictionary] = GymEconomy.on_mc_events(p, db, ev)
	assert_eq(out.size(), 1)
	assert_eq(p.reputation, 7)


func test_without_gym_open_the_ayuntamiento_logic_is_unchanged() -> void:
	var s: McState = McState.new_seeded(3)
	var ev: Array[Dictionary] = []
	for d: int in range(_day(0, 14), _day(0, 17)):
		ev.append_array(McSimulation.on_new_day(s, db, d, false))
	var missed: Array = ev.filter(func(e: Dictionary) -> bool: return e["kind"] == &"missed").map(func(e: Dictionary) -> String: return e["visit_id"])
	assert_true(missed.has("c0:ayto:15"))
	assert_false(missed.has("c0:gym:15"))


func test_record_visit_in_gym_gives_elegido_rep_with_cycle_cap() -> void:
	var s: McState = McState.new_seeded(3)
	var win: Dictionary = McSimulation.record_visit(s, db, "c0:gym:14", true)
	assert_eq(win["rep"], 8, "primera victoria contra el Elegido del ciclo")
	assert_true(win["first"])
	assert_eq(s.rep_cycle["gained"], 8)
	var loss: Dictionary = McSimulation.record_visit(s, db, "c0:gym:17", false)
	assert_eq(loss["rep"], 1, "perder da la rep de 'aguantar' de elegidos.json")
	assert_eq(s.losses_streak, 1)


func test_ruta3_first_win_still_counts_gym_elegido_as_taken() -> void:
	var s: McState = McState.new_seeded(3)
	McSimulation.record_visit(s, db, "c0:ruta3:2", true)
	assert_eq(McSimulation.record_visit(s, db, "c0:gym:14", true)["rep"], 4, "no es la primera del ciclo")
