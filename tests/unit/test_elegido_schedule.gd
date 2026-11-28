extends GutTest
## Criterio 1: medallas, fases y ciclo; visitas.

var sched: Dictionary = GameData.from_disk().elegidos_schedule()


func test_medals_table() -> void:
	var want: Dictionary = {0: 0, 1: 1, 2: 1, 3: 2, 13: 7, 14: 8, 15: 8, 20: 8}
	for cday: int in want:
		assert_eq(ElegidoSchedule.medals(sched, cday), want[cday], "cday %d" % cday)


func test_phases() -> void:
	assert_eq(ElegidoSchedule.phase(sched, 0), &"arriving")
	assert_eq(ElegidoSchedule.phase(sched, 1), &"touring")
	assert_eq(ElegidoSchedule.phase(sched, 13), &"touring")
	assert_eq(ElegidoSchedule.phase(sched, 14), &"hesperia")
	assert_eq(ElegidoSchedule.phase(sched, 15), &"hesperia")
	assert_eq(ElegidoSchedule.phase(sched, 16), &"liga")
	assert_eq(ElegidoSchedule.phase(sched, 19), &"liga")
	assert_eq(ElegidoSchedule.phase(sched, 20), &"crowned")


func test_cycle_of_day() -> void:
	assert_eq(ElegidoSchedule.cycle_of(sched, 20), 0)
	assert_eq(ElegidoSchedule.cycle_of(sched, 21), 1)
	assert_eq(ElegidoSchedule.cycle_of(sched, 41), 1)
	assert_eq(ElegidoSchedule.cycle_of(sched, 42), 2)
	assert_eq(ElegidoSchedule.cday_of(sched, 42), 0)
	assert_eq(ElegidoSchedule.day_of(sched, 2, 5), 47)


func test_visit_days() -> void:
	for cday: int in 21:
		var want: String = ""
		if [2, 6, 10].has(cday):
			want = "elegido"
		elif [4, 8, 12].has(cday):
			want = "mc"
		assert_eq(ElegidoSchedule.visit_kind_at(sched, "ruta3", cday), want, "ruta3 cday %d" % cday)
		assert_eq(ElegidoSchedule.visit_kind_at(sched, "ayto", cday), "elegido" if [14, 15].has(cday) else "")


func test_visit_id_round_trip() -> void:
	assert_eq(ElegidoSchedule.visit_id(3, "ruta3", 6), "c3:ruta3:6")
	assert_eq(ElegidoSchedule.parse_visit_id("c3:ruta3:6"), {"cycle": 3, "place": "ruta3", "cday": 6})
	assert_true(ElegidoSchedule.parse_visit_id("basura").is_empty())
