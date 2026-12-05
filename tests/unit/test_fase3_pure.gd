extends GutTest
## Piezas puras de la UI/contenido de la fase 3: tinte, guion del NPC de examen, textos, resumen y barra de ahorro.

var _cfg_cal: Dictionary
var _cfg_exam: Dictionary


func before_each() -> void:
	_cfg_cal = DataDB.balance(&"calendar")
	_cfg_exam = DataDB.data.exam()


# ---------------------------------------------------------------- DayTint

func test_tint_outdoor_full_strength_indoor_25_percent() -> void:
	for slot: String in _cfg_cal["slots"]:
		var full: Array = _cfg_cal["tint"][slot]
		var out: Color = DayTint.color_for(_cfg_cal, StringName(slot), true)
		assert_almost_eq(out.r, float(full[0]), 0.001, slot)
		var inside: Color = DayTint.color_for(_cfg_cal, StringName(slot), false)
		assert_almost_eq(inside.r, lerpf(1.0, float(full[0]), 0.25), 0.001)
		assert_almost_eq(inside.b, lerpf(1.0, float(full[2]), 0.25), 0.001)


func test_tint_night_is_darker_than_afternoon_and_blue() -> void:
	var tarde: Color = DayTint.color_for(_cfg_cal, &"tarde", true)
	var noche: Color = DayTint.color_for(_cfg_cal, &"noche", true)
	assert_lt(noche.r + noche.g + noche.b, tarde.r + tarde.g + tarde.b)
	assert_gt(noche.b, noche.r)
	assert_eq(DayTint.color_for(_cfg_cal, &"manana", true), Color.WHITE)
	assert_eq(DayTint.color_for(_cfg_cal, &"inexistente", false), Color.WHITE, "franja desconocida: sin tinte")


# ---------------------------------------------------------------- ExamNpcScript

func _labels_ok(cmds: Array) -> void:
	var labels: Array[String] = []
	for c: Dictionary in cmds:
		if c["cmd"] == "label":
			labels.append(String(c["name"]))
	for c: Dictionary in cmds:
		for k: String in ["goto", "yes", "no"]:
			if c.has(k):
				assert_true(labels.has(String(c[k])), "etiqueta %s" % c[k])


func test_closed_reasons_say_their_text() -> void:
	for reason: String in ["no_access", "closed_day", "night", "done_today", "pending"]:
		var avail: Dictionary = {"open": false, "reason": reason, "text": String(_cfg_exam["closed_texts"][reason])}
		var cmds: Array = ExamNpcScript.build(avail, _cfg_exam, null, "jefe")
		assert_eq(cmds.size(), 1, reason)
		assert_eq(cmds[0]["cmd"], "say")
		assert_eq(cmds[0]["text"], avail["text"])


func test_not_applied_offers_the_application() -> void:
	var avail: Dictionary = {"open": false, "reason": "not_applied", "text": ""}
	var cmds: Array = ExamNpcScript.build(avail, _cfg_exam, null, "jefe")
	var names: Array[String] = []
	for c: Dictionary in cmds:
		names.append(String(c["cmd"]))
	assert_true(names.has("ask") and names.has("civil_apply"))
	assert_lt(names.find("ask"), names.find("civil_apply"))
	_labels_ok(cmds)


func test_open_script_enters_room_runs_every_aspirant_and_returns() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var shift: ExamShift = ExamShift.start(DataDB.data, _cfg_exam, rng)
	var cmds: Array = ExamNpcScript.build({"open": true, "reason": ""}, _cfg_exam, shift, "")
	_labels_ok(cmds)
	var seq: Array[String] = []
	for c: Dictionary in cmds:
		if ["exam_quiz", "rental_battle", "exam_pay", "warp", "shift_cancel"].has(String(c["cmd"])):
			seq.append(String(c["cmd"]))
	var expect: Array[String] = ["warp"]
	for i: int in shift.aspirant_count():
		expect.append_array(["exam_quiz", "rental_battle"])
	expect.append_array(["exam_pay", "warp", "shift_cancel"])
	assert_eq(seq, expect)
	var first_warp: Dictionary = cmds[2]
	assert_eq(first_warp["to"], _cfg_exam["room"]["map"])
	# regenerar con el mismo turno da la misma lista (reanudar tras el combate)
	assert_eq(ExamNpcScript.build({"open": true, "reason": ""}, _cfg_exam, shift, "").size(), cmds.size())


# ---------------------------------------------------------------- ExamTexts

func test_mult_text_and_names_are_deterministic() -> void:
	assert_eq(ExamTexts.mult_text(0.0), "x0")
	assert_eq(ExamTexts.mult_text(0.5), "x0,5")
	assert_eq(ExamTexts.mult_text(1.0), "x1")
	assert_eq(ExamTexts.mult_text(2.0), "x2")
	var names: Array = DataDB.data.dialogue(StringName(_cfg_exam["names_table"]))["aspirant_names"]
	assert_eq(names.size(), 12)
	assert_eq(ExamTexts.aspirant_name(names, 3, 1), ExamTexts.aspirant_name(names, 3, 1))
	assert_ne(ExamTexts.aspirant_name(names, 3, 0), ExamTexts.aspirant_name(names, 3, 1))
	assert_eq(ExamTexts.aspirant_name([], 3, 1), "")


func test_receipt_and_result_vars() -> void:
	var v: Dictionary = ExamTexts.receipt_vars({"base": 150, "perfect": 60, "wins": 80, "penalty": 200, "total": 90})
	assert_eq(v["amount"], 90)
	assert_eq(v["penalty"], 200)
	var names_table: Dictionary = DataDB.data.dialogue(&"exam_es")
	var ok: Dictionary = ExamTexts.result_vars("A", {"declared_pass": true, "marked_correct": 4}, 5, names_table)
	assert_eq(ok["correct"], 4)
	assert_ne(ok["result"], ExamTexts.result_vars("A", {"declared_pass": false}, 5, names_table)["result"])


func test_all_fase3_text_ids_exist() -> void:
	var t: Dictionary = DataDB.data.world_text()
	var ids: Array[String] = ["ui_recibo_titulo", "ui_recibo_base", "ui_recibo_perfect", "ui_recibo_wins", "ui_recibo_penalty",
		"ui_total", "ui_firmar", "ui_correcta", "ui_incorrecta", "ui_continuar", "ui_resumen_titulo", "ui_ingresos",
		"ui_gastos", "ui_balance", "ui_meta_almazara", "ui_proximo_alquiler", "ui_examen_pregunta", "ui_examen_enunciado",
		"ui_examen_respuesta", "ui_aspirante", "dlg_cartel_ayuntamiento", "dlg_sueno_forzado", "dlg_dormir", "dlg_cama_confirmar"]
	for k: String in _cfg_exam["texts"]:
		ids.append(String(_cfg_exam["texts"][k]))
	for k: String in _cfg_exam["closed_texts"]:
		ids.append(String(_cfg_exam["closed_texts"][k]))
	for id: String in ids:
		assert_true(t.has(id), id)


# ---------------------------------------------------------------- DaySummary / SavingsBar

func test_summary_lines_split_income_and_expense() -> void:
	var reasons: Dictionary = {"exam": "Nomina", "rent": "Alquiler", "shop": "Tienda"}
	var l: Dictionary = DaySummary.lines({"rent": -600, "exam": 300, "shop": 0, "x": -5}, reasons)
	assert_eq((l["income"] as Array).size(), 1)
	assert_eq(l["income"][0]["label"], "Nomina")
	assert_eq((l["expense"] as Array).size(), 2, "los ceros no salen")
	assert_eq(l["expense"][1]["label"], "x", "orden estable por clave; concepto desconocido: su id")


func test_savings_bar_goal_then_rent() -> void:
	var p := PlayerState.new()
	p.calendar = Calendar.from_cfg(_cfg_cal)
	var goal: Dictionary = {"id": "almazara", "target": 3000, "current": 750}
	var d: Dictionary = SavingsBar.describe(p, goal, _cfg_cal)
	assert_almost_eq(float(d["ratio"]), 0.25, 0.001)
	assert_true(String(d["text"]).contains("750") and String(d["text"]).contains("3000"))
	p.rent = RentContract.sign(&"almazara", DataDB.data.buildings()["almazara"], 0)
	p.rent.debt = 600
	var r: Dictionary = SavingsBar.describe(p, {}, _cfg_cal)
	assert_true(String(r["text"]).contains("7"), "faltan 7 dias")
	assert_true(String(r["extra"]).contains("600"), "deuda visible")
	assert_eq(SavingsBar.describe(PlayerState.new(), {}, _cfg_cal)["ratio"], 0.0)
