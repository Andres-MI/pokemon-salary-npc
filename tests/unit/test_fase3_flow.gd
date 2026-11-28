extends GutTest
## Fase 3 en la escena real del overworld: candado de la almazara, casero, dormir (cama y sueno forzado),
## warps que cuentan tiempo, turno completo de examinador con RNG fijo (combate de alquiler incluido) y recarga en la sala.

const SAVE_TMP := "user://test_fase3_save.json"
var _old_path: String
var _sc: OverworldScene


func before_each() -> void:
	SceneRouter.dry_run = true
	Dialogs.auto_mode = true
	ExamOverlay.auto_truthful = true
	_old_path = SaveSystem.path
	SaveSystem.path = SAVE_TMP
	SaveSystem.delete_save()
	var cls: Dictionary = DataDB.data.classes()[0]
	GameState.new_game(StringName(cls["id"]), &"f", StringName(cls["starters"][0]))
	GameState.set_flag("free_movement")


func after_each() -> void:
	SaveSystem.delete_save()
	SaveSystem.path = _old_path
	SceneRouter.dry_run = false
	Dialogs.auto_mode = false
	GameState.shift = null


func _spawn() -> OverworldScene:
	_sc = (load(String(SceneRouter.SCENES[&"overworld"])) as PackedScene).instantiate() as OverworldScene
	_sc.fade_enabled = false
	add_child_autofree(_sc)
	await get_tree().process_frame
	await _idle()
	return _sc


func _idle() -> void:
	var guard: int = 0
	while guard < 600 and (_sc.runner.running or _sc.transitioning or _sc.player.moving):
		guard += 1
		await get_tree().process_frame
	await get_tree().process_frame


func _put(map_id: StringName, cell: Vector2i, facing: Dir.D = Dir.D.DOWN) -> void:
	GameState.world.map_id = map_id
	GameState.world.cell = cell
	GameState.world.facing = facing
	GameState.world.pending = {}


func _step(d: Dir.D) -> void:
	_sc.controller.locked = false if not _sc.busy() else _sc.controller.locked
	_sc.controller.try_step(d, false)
	await _idle()


func _interact_at(cell: Vector2i, facing: Dir.D) -> void:
	_sc.player.teleport(cell, facing)
	_sc.grid.place(OverworldScene.PLAYER_ID, cell)
	_sc.interact()
	await _idle()


func _door_index(m: MapData) -> int:
	for i: int in m.warps.size():
		if String(m.warps[i].get("if_flag", "")) == "gym_rented":
			return i
	return -1


# ---------------------------------------------------------------- warps, candado y casero

func test_door_warp_costs_one_point_but_script_warps_do_not() -> void:
	_put(&"pueblo", Vector2i(6, 9), Dir.D.UP)
	await _spawn()
	var before: int = GameState.player.calendar.points
	await _step(Dir.D.UP)
	assert_eq(String(_sc.map.id), "casa")
	assert_eq(GameState.player.calendar.points, before + 1)
	await _sc.warp_to({"to": "pueblo", "to_at": [6, 9], "facing": "down"})
	assert_eq(GameState.player.calendar.points, before + 1, "los warps de script no cuentan")


func test_almazara_door_is_locked_until_rented_then_opens() -> void:
	_put(&"pueblo", Vector2i(27, 15), Dir.D.UP)
	await _spawn()
	var i: int = _door_index(_sc.map)
	assert_gte(i, 0)
	var door: Vector2i = MapData.cell_of(_sc.map.warps[i]["at"])
	assert_eq(_sc.grid.occupant(door), StringName("lock:%d" % i), "candado en la casilla de la puerta")
	await _step(Dir.D.UP)
	assert_eq(_sc.player.cell, Vector2i(27, 15), "no se puede entrar")
	_sc.interact()
	await _idle()
	assert_false(GameState.world.has_flag("gym_rented"))
	# El agente: sin dinero no firma; con dinero, si.
	GameState.player.money = 100
	await _interact_at(Vector2i(27, 16), Dir.D.RIGHT)
	assert_null(GameState.player.rent)
	assert_true(GameState.world.has_flag("inmo_met"))
	GameState.player.add_money(2900, &"debug")
	await _interact_at(Vector2i(27, 16), Dir.D.RIGHT)
	assert_not_null(GameState.player.rent, "contrato firmado")
	assert_true(GameState.world.has_flag("gym_rented"))
	assert_eq(GameState.player.money, 0, "fianza + 1a semana")
	assert_eq(_sc.grid.occupant(door), &"", "el candado se quita al acabar la cutscene")
	_sc.player.teleport(Vector2i(27, 15), Dir.D.UP)
	_sc.grid.place(OverworldScene.PLAYER_ID, Vector2i(27, 15))
	await _step(Dir.D.UP)
	assert_eq(String(_sc.map.id), "almazara")


func test_inmo_script_never_charges_without_money() -> void:
	_put(&"pueblo", Vector2i(27, 16), Dir.D.RIGHT)
	GameState.player.money = 2999
	await _spawn()
	_sc.interact()
	await _idle()
	assert_null(GameState.player.rent)
	assert_eq(GameState.player.money, 2999)


# ---------------------------------------------------------------- dormir

func test_bed_sleep_advances_the_day_and_closes_the_ledger() -> void:
	GameState.player.add_money(500, &"prize")
	GameState.player.calendar.slot = 1
	GameState.player.calendar.points = 5
	_put(&"casa", Vector2i(2, 6), Dir.D.UP)
	await _spawn()
	assert_eq(GameState.player.ledger.entries.size(), 1)
	var seen: Array = []
	GameState.day_changed.connect(func(d: int) -> void: seen.append(d))
	_sc.interact()
	await _idle()
	assert_eq(seen, [1])
	var cal: Calendar = GameState.player.calendar
	assert_eq([cal.day_index, cal.slot, cal.points], [1, 0, 0])
	assert_true(GameState.player.ledger.entries.is_empty(), "el dia nuevo empieza limpio")
	var home: Dictionary = GameState.home_spot()
	assert_eq(String(_sc.map.id), String(home["map"]))
	assert_eq(_sc.player.cell, home["cell"])
	assert_eq(GameState.player.money, 500, "dormir ni cura ni cobra")


func test_bed_declined_does_not_sleep() -> void:
	_put(&"casa", Vector2i(2, 6), Dir.D.UP)
	DialogueBox.auto_answer = false
	await _spawn()
	_sc.interact()
	await _idle()
	DialogueBox.auto_answer = true
	assert_eq(GameState.player.calendar.day_index, 0)


func test_forced_sleep_when_the_night_fills_up() -> void:
	GameState.player.calendar.slot = 2
	GameState.player.calendar.points = 11
	_put(&"pueblo", Vector2i(6, 9), Dir.D.UP)
	await _spawn()
	assert_eq(GameState.player.calendar.day_index, 0)
	await _step(Dir.D.UP)  # la puerta suma 1 punto: noche llena
	await _idle()
	assert_eq(GameState.player.calendar.day_index, 1, "sueno forzado")
	assert_eq(GameState.player.calendar.slot, 0)
	assert_eq(String(_sc.map.id), String(GameState.home_spot()["map"]))


func test_forced_sleep_waits_for_the_cutscene_to_end() -> void:
	_put(&"casa", Vector2i(2, 6), Dir.D.UP)
	await _spawn()
	GameState.player.calendar.slot = 2
	GameState.player.calendar.points = 12
	GameState.forced_sleep_due.emit()
	_sc.run_cmds([{"cmd": "wait", "s": 0.3}, {"cmd": "say", "text": "dlg_cama_confirmar"}])  # cutscene en curso
	await get_tree().process_frame
	assert_true(_sc.runner.running)
	assert_eq(GameState.player.calendar.day_index, 0, "no se duerme a mitad de la cutscene")
	await _idle()
	assert_eq(GameState.player.calendar.day_index, 1, "al terminar la cutscene, a la cama")


func test_slot_change_notice_after_the_warp() -> void:
	GameState.player.calendar.points = 11
	_put(&"pueblo", Vector2i(6, 9), Dir.D.UP)
	await _spawn()
	var slots: Array = []
	GameState.slot_changed.connect(func(s: StringName) -> void: slots.append(s))
	await _step(Dir.D.UP)
	assert_eq(slots, [&"tarde"])
	assert_eq(GameState.player.calendar.points, 0)


# ---------------------------------------------------------------- turno de examinador

func _unlock() -> void:
	GameState.debug_unlock_civil_service()
	GameState.player.add_money(0, &"debug")


func test_jefe_closed_cases_do_not_start_a_shift() -> void:
	_put(&"ayuntamiento", Vector2i(4, 4), Dir.D.UP)
	await _spawn()
	# sin solicitud: ofrece presentarla (auto: si) -> civil_applied y tramite de un dia
	_sc.interact()
	await _idle()
	assert_true(GameState.world.has_flag("civil_applied"))
	assert_eq(GameState.player.counter("civil_start_day"), 1)
	assert_null(GameState.shift)
	_sc.interact()
	await _idle()
	assert_null(GameState.shift, "el tramite tarda un dia")
	assert_eq(String(_sc.map.id), "ayuntamiento")
	# noche / domingo
	_unlock()
	GameState.player.calendar.slot = 2
	_sc.interact()
	await _idle()
	assert_null(GameState.shift)
	GameState.player.calendar.slot = 0
	GameState.player.calendar.day_index = 6
	_sc.interact()
	await _idle()
	assert_null(GameState.shift)
	assert_eq(String(_sc.map.id), "ayuntamiento")


func test_exam_room_door_is_locked_outside_a_shift() -> void:
	_put(&"ayuntamiento", Vector2i(6, 3), Dir.D.UP)
	await _spawn()
	await _step(Dir.D.UP)
	assert_eq(String(_sc.map.id), "ayuntamiento")
	assert_eq(_sc.player.cell, Vector2i(6, 3))


func test_full_shift_with_fixed_rng_pays_breaks_the_slot_and_returns_to_the_boss() -> void:
	_unlock()
	_put(&"ayuntamiento", Vector2i(4, 4), Dir.D.UP)
	await _spawn()
	_sc.rng.seed = 7
	GameState.player.add_money(1000, &"debug")
	var money0: int = GameState.player.money
	var party_before: String = str(GameState.player.party[0].hp)
	_sc.interact()
	await _idle()
	var shift: ExamShift = GameState.shift
	assert_not_null(shift, "turno sorteado")
	var count: int = shift.aspirant_count()
	# Cada aspirante: examen (marcas ciertas) + combate de alquiler que sale de la escena y vuelve.
	for n: int in count:
		assert_eq(SceneRouter.last_scene, &"battle", "combate %d" % n)
		assert_eq(SceneRouter.last_args["mode"], "rental")
		assert_eq(int(SceneRouter.last_args["n"]), n)
		assert_eq(String(_sc.map.id), String(DataDB.data.exam()["room"]["map"]))
		assert_true(bool(shift.aspirants[n]["result"].get("perfect", false)), "examen perfecto con marcas ciertas")
		shift.record_battle(true)
		SceneRouter.last_scene = &""
		GameState.world.last_battle = {"won": true, "lost": false, "wild": false, "rental": true}
		await _spawn()
	assert_null(GameState.shift, "turno cerrado")
	var b: Dictionary = shift.breakdown(DataDB.data.exam())
	assert_gt(int(b["total"]), 0)
	assert_eq(GameState.player.money, money0 + int(b["total"]), "cobra el desglose del recibo")
	assert_eq(String(_sc.map.id), "ayuntamiento", "vuelves con el Jefe, sin respawn de derrota")
	assert_eq(_sc.player.cell, Vector2i(4, 4))
	assert_eq(GameState.player.calendar.slot, 1, "el turno consume la manana")
	assert_eq(GameState.player.counter("work_done_day"), 0)
	assert_eq(str(GameState.player.party[0].hp), party_before, "tu equipo no se toca")
	assert_eq(int(GameState.player.ledger.totals().get("exam", 0)), int(b["total"]))
	# el mismo dia no se repite
	_sc.interact()
	await _idle()
	assert_null(GameState.shift)


func test_rental_defeat_does_not_respawn_nor_fine() -> void:
	_unlock()
	_put(&"ayuntamiento", Vector2i(4, 4), Dir.D.UP)
	await _spawn()
	_sc.rng.seed = 3
	_sc.interact()
	await _idle()
	var money: int = GameState.player.money
	GameState.shift.record_battle(false)
	GameState.world.last_battle = {"won": false, "lost": true, "wild": false, "rental": true}
	await _spawn()
	assert_gte(GameState.player.money, money, "sin multa de combate (como mucho cobras la nomina)")
	assert_ne(String(_sc.map.id), "centro", "perder el alquiler no manda al Centro")
	assert_false(GameState.world.has_flag("defeated:aspirante"))


func test_reload_inside_the_room_without_a_shift_sends_you_back() -> void:
	_unlock()
	GameState.shift = null
	_put(&"ayuntamiento_sala", Vector2i(4, 5), Dir.D.UP)
	await _spawn()
	assert_eq(String(_sc.map.id), "ayuntamiento")
	assert_eq(_sc.player.cell, Vector2i(4, 4))


func test_exam_overlay_auto_marks_follow_the_truth_or_all_correct() -> void:
	_unlock()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var shift: ExamShift = ExamShift.start(DataDB.data, DataDB.data.exam(), rng)
	var o := ExamOverlay.new()
	add_child_autofree(o)
	var v: Array[bool] = await o.run_quiz(shift, 0, "x")
	var r: Dictionary = shift.record_quiz(0, v, DataDB.data.exam())
	assert_true(bool(r["perfect"]))
	ExamOverlay.auto_truthful = false
	var all_true: Array[bool] = await o.run_quiz(shift, 0, "x")
	assert_eq(all_true, [true, true, true, true, true])


# ---------------------------------------------------------------- humo de las pantallas nuevas (sin auto_mode: se construyen y responden)

func _all_buttons_big(n: Node) -> void:
	if n is Button and (n as Button).is_visible_in_tree():
		assert_gte((n as Button).custom_minimum_size.y, 48.0, "boton tactil >= 48 px: %s" % (n as Button).text)
	for c: Node in n.get_children():
		_all_buttons_big(c)


func test_exam_overlay_quiz_and_receipt_screens_work_with_buttons() -> void:
	Dialogs.auto_mode = false
	var rng := RandomNumberGenerator.new()
	rng.seed = 2
	var shift: ExamShift = ExamShift.start(DataDB.data, DataDB.data.exam(), rng)
	var o := ExamOverlay.new()
	add_child_autofree(o)
	var res: Array = []
	var run := func() -> void:
		res.append(await o.run_quiz(shift, 0, "Test"))
	run.call()
	await get_tree().process_frame
	_all_buttons_big(o)
	var total: int = shift.questions(0).size()
	for i: int in total:
		await get_tree().create_timer(0.3).timeout
		o.answered.emit(i % 2 == 0)
		await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(res.size(), 1)
	assert_eq((res[0] as Array).size(), total)
	var r := ExamOverlay.new()
	add_child_autofree(r)
	var done: Array = []
	var rec := func() -> void:
		await r.show_receipt({"base": 150, "perfect": 60, "wins": 80, "penalty": 0, "total": 290})
		done.append(true)
	rec.call()
	await get_tree().process_frame
	_all_buttons_big(r)
	r.signed.emit()
	await get_tree().process_frame
	assert_eq(done.size(), 1)


func test_day_summary_screen_shows_ledger_and_closes() -> void:
	Dialogs.auto_mode = false
	var ds := DaySummary.new()
	add_child_autofree(ds)
	var done: Array = []
	var run := func() -> void:
		await ds.show_summary({"from_text": "Lunes 1", "to_text": "Martes 2", "rent": [],
			"ledger": {"totals": {"exam": 300, "shop": -100}, "net": 200}})
		done.append(true)
	run.call()
	await get_tree().process_frame
	_all_buttons_big(ds)
	ds.closed.emit()
	await get_tree().process_frame
	assert_eq(done.size(), 1)


func test_pause_menu_header_shows_date_and_savings() -> void:
	GameState.player.money = 1500
	_put(&"pueblo", Vector2i(14, 17))
	await _spawn()
	_sc.open_pause()
	assert_eq(_sc.pause.date_label.text, GameState.date_text())
	assert_almost_eq(_sc.pause.savings.bar.value, 0.5, 0.001)
	assert_true(_sc.pause.savings.label.text.contains("1500"))
	GameState.player.money = 3000
	assert_true(GameState.sign_rent(&"almazara"))
	_sc.pause.refresh_info()
	assert_true(_sc.pause.savings.label.text.contains("7"), "tras firmar: proximo alquiler en 7 dias")


# ---------------------------------------------------------------- opciones de prueba

func test_debug_time_and_civil_service_helpers() -> void:
	var slots: Array = []
	GameState.slot_changed.connect(func(s: StringName) -> void: slots.append(s))
	GameState.debug_next_slot()
	GameState.debug_next_slot()
	assert_eq(slots, [&"tarde", &"noche"])
	var due: Array = []
	GameState.forced_sleep_due.connect(func() -> void: due.append(true))
	GameState.debug_next_slot()  # noche: llena la franja
	assert_eq(due.size(), 1)
	assert_true(GameState.player.calendar.forced_sleep_due(GameState.calendar_cfg()))
	var sm: Dictionary = GameState.debug_sleep_now()
	assert_eq(GameState.player.calendar.day_index, 1)
	assert_eq(sm["to_text"], Calendar.short_day_text(GameState.calendar_cfg(), 1))
	assert_eq(GameState.world.map_id, GameState.home_spot()["map"])
	GameState.world.flags.erase("civil_applied")
	GameState.debug_unlock_civil_service()
	var a: Dictionary = GameState.shift_availability(&"x")
	assert_true(bool(a["open"]), "hoy mismo: %s" % a)
