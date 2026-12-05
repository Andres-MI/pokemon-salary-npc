extends GutTest
## Examen: generador de preguntas, puntuacion, turno, paga, disponibilidad y script.

var db: GameData = GameData.from_disk()
var cfg: Dictionary = db.exam()
var cal: Dictionary = db.balance(&"calendar")


func _qs(answers_ok: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ok: bool in answers_ok:
		out.append({"atk": &"a", "def": [&"b"] as Array[StringName], "answer": 1.0 if ok else 2.0, "truth": 1.0})
	return out


func _verd(v: Array) -> Array[bool]:
	var out: Array[bool] = []
	for b: bool in v:
		out.append(b)
	return out


func test_generate_truth_matches_chart_and_count() -> void:
	var qs: Array[Dictionary] = ExamQuiz.generate(db, cfg, 0.7, TestFixtures.rng(5))
	assert_eq(qs.size(), 5)
	for q: Dictionary in qs:
		assert_eq(float(q["truth"]), db.type_multiplier(q["atk"], q["def"]))
		assert_has(ExamQuiz.ANSWERS, float(q["answer"]))


func test_generate_is_deterministic_for_seed() -> void:
	var a: Array[Dictionary] = ExamQuiz.generate(db, cfg, 0.6, TestFixtures.rng(9))
	var b: Array[Dictionary] = ExamQuiz.generate(db, cfg, 0.6, TestFixtures.rng(9))
	assert_eq(a, b)


func test_accuracy_extremes() -> void:
	var r := TestFixtures.rng(3)
	for q: Dictionary in ExamQuiz.generate(db, cfg, 1.0, r, 200):
		assert_eq(float(q["answer"]), float(q["truth"]))
	for q: Dictionary in ExamQuiz.generate(db, cfg, 0.0, r, 200):
		assert_ne(float(q["answer"]), float(q["truth"]), "la respuesta falsa nunca es la verdadera")


func test_multiplier_weights_within_5_percent() -> void:
	var counts: Dictionary = {}
	for q: Dictionary in ExamQuiz.generate(db, cfg, 1.0, TestFixtures.rng(12), 1000):
		counts[float(q["truth"])] = int(counts.get(float(q["truth"]), 0)) + 1
	var w: Dictionary = cfg["multiplier_weights"]
	for k: String in w:
		assert_almost_eq(counts.get(float(k), 0) / 1000.0, float(w[k]), 0.05, "peso de x%s" % k)


func test_score_table() -> void:
	# [respuestas reales correctas, marcas "Correcta", declared, real, perfect, wrong_pass]
	var rows: Array = [
		[[true, true, true, true, true], [true, true, true, true, true], true, true, true, false],
		[[true, true, true, false, false], [true, true, true, false, false], true, true, true, false],  # borde 3/5
		[[true, true, false, false, false], [true, true, true, false, false], true, false, false, true],  # aprueba a quien no debia
		[[true, true, true, false, false], [true, true, false, false, false], false, true, false, false],  # suspende a quien aprobaba
		[[false, false, false, false, false], [false, false, false, false, false], false, false, true, false],
	]
	for r: Array in rows:
		var s: Dictionary = ExamQuiz.score(_qs(r[0]), _verd(r[1]))
		assert_eq([s["declared_pass"], s["real_pass"], s["perfect"], s["wrong_pass"]], [r[2], r[3], r[4], r[5]], str(r))


func _shift(aspirants: Array) -> ExamShift:
	var s := ExamShift.new()
	for a: Dictionary in aspirants:
		s.aspirants.append(a)
	return s


func _asp(perfect: bool, wrong_pass: bool, won: bool, elegido: bool = false) -> Dictionary:
	return {"elegido": elegido, "won": won, "questions": [], "result": {"perfect": perfect, "wrong_pass": wrong_pass}}


func test_pay_formula_and_limits() -> void:
	assert_eq(_shift([_asp(false, false, false)]).pay(cfg), 150)
	assert_eq(_shift([_asp(true, false, true), _asp(true, false, true)]).pay(cfg), 430)
	assert_eq(_shift([_asp(false, false, true, true)]).pay(cfg), 150 + 150, "Elegido: 150 por victoria")
	assert_eq(_shift([_asp(false, true, true)]).pay(cfg), 30)
	assert_eq(_shift([_asp(false, true, false), _asp(false, true, false)]).pay(cfg), 0, "minimo 0")


func test_start_shift_rules() -> void:
	var n1: int = 0
	var elegidos_ok: bool = true
	for seed_value: int in 200:
		var s: ExamShift = ExamShift.start(db, cfg, TestFixtures.rng(seed_value))
		assert_between(s.aspirant_count(), 1, 2)
		n1 += int(s.aspirant_count() == 1)
		var el: int = 0
		for a: Dictionary in s.aspirants:
			el += int(a["elegido"])
			assert_eq((a["questions"] as Array).size(), 5)
			if a["elegido"]:
				assert_eq(a["skill"], 1.0)
			else:
				assert_between(float(a["skill"]), 0.4, 0.9)
		elegidos_ok = elegidos_ok and el <= 1
	assert_true(elegidos_ok, "maximo 1 Elegido por turno")
	assert_between(n1 / 200.0, 0.5, 0.7)


func test_record_quiz_and_battle() -> void:
	var s: ExamShift = ExamShift.start(db, cfg, TestFixtures.rng(1))
	var v: Array[bool] = []
	for q: Dictionary in s.questions(0):
		v.append(is_equal_approx(float(q["answer"]), float(q["truth"])))
	assert_true(s.record_quiz(0, v, cfg)["perfect"])
	s.record_battle(true)
	assert_eq([s.battles_done, s.wins()], [1, 1])
	assert_eq(s.quiz_score(), 5)


func _open_player() -> PlayerState:
	var p := PlayerState.new()
	p.world.set_flag("free_movement")
	p.world.set_flag("civil_applied")
	p.counters["civil_start_day"] = 1
	p.calendar.day_index = 1
	return p


func test_availability() -> void:
	var p: PlayerState = _open_player()
	assert_true(ExamShift.availability(p, cfg, cal)["open"])
	p.calendar.slot = 1
	assert_true(ExamShift.availability(p, cfg, cal)["open"], "tarde vale")
	p.calendar.slot = 2
	assert_eq(ExamShift.availability(p, cfg, cal)["reason"], "night")
	p.calendar.slot = 0
	p.calendar.day_index = 6
	assert_eq(ExamShift.availability(p, cfg, cal)["reason"], "closed_day")
	p.calendar.day_index = 1
	p.counters["work_done_day"] = 1
	assert_eq(ExamShift.availability(p, cfg, cal)["reason"], "done_today")
	p.counters["work_done_day"] = 0
	p.counters["civil_start_day"] = 2
	assert_eq(ExamShift.availability(p, cfg, cal)["reason"], "pending")
	p.world.flags.erase("civil_applied")
	assert_eq(ExamShift.availability(p, cfg, cal)["reason"], "not_applied")
	p.world.flags.erase("free_movement")
	assert_eq(ExamShift.availability(p, cfg, cal)["reason"], "no_access")
	for reason: String in cfg["closed_texts"]:
		assert_ne(String(cfg["closed_texts"][reason]), "")


func test_script_shape() -> void:
	var s: ExamShift = ExamShift.start(db, cfg, TestFixtures.rng(2))
	var cmds: Array = ExamScript.build(s, cfg)
	var names: Array[String] = []
	for c: Dictionary in cmds:
		names.append(String(c["cmd"]))
	var expect: Array[String] = ["say"]
	for i: int in s.aspirant_count():
		expect.append_array(["exam_quiz", "rental_battle"] as Array[String])
	expect.append_array(["exam_pay", "say"] as Array[String])
	assert_eq(names, expect)
	assert_eq(ExamScript.build_closed({"text": "dlg_x"}), [{"cmd": "say", "text": "dlg_x"}])


func test_data_references_exist() -> void:
	var ids: Array = (cfg["aspirant"]["pool"] as Array) + (db.rental(StringName(cfg["rental"]))["team"] as Array)
	for id: String in ids:
		assert_false(db.species(StringName(id)).is_empty(), id)
	assert_eq((cal["slots"] as Array).size(), (cal["slot_names_es"] as Array).size())
	assert_eq((cal["tint"] as Dictionary).keys(), cal["slots"])
