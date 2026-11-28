extends GutTest
## Bloque B (logica): McScript, reglas "mc" del overworld, noticias para tablon/pausa/resumen y opciones de prueba.

var db: GameData = GameData.from_disk()
var sched: Dictionary = db.elegidos_schedule()
var spot: Dictionary = sched["visits"]["ruta3"]["spot"]


func before_each() -> void:
	var cls: Dictionary = DataDB.data.classes()[0]
	GameState.new_game(StringName(cls["id"]), &"f", StringName(cls["starters"][0]))


func _app(cday: int = 2) -> Dictionary:
	return McSimulation.appearance_at(McState.new_seeded(1), db, ElegidoSchedule.day_of(sched, 0, cday), &"manana", &"ruta3")


func _drain(q: CutsceneQueue) -> Array[String]:
	var out: Array[String] = []
	var c: Dictionary = q.next()
	while not c.is_empty():
		out.append(String(c["cmd"]) + (":" + String(c["text"]) if c.has("text") else ""))
		c = q.next()
	return out


func test_entry_comes_from_schedule_and_archetype_data() -> void:
	var s: McState = McState.new_seeded(1)
	var app: Dictionary = _app()
	var e: Dictionary = McScript.entry(s, app, spot, db)
	assert_eq(e["id"], "mc:" + String(app["visit_id"]))
	assert_true(McScript.is_mc_id(e["id"]))
	assert_eq(McScript.visit_of(e["id"]), app["visit_id"])
	assert_eq(e["at"], [int(spot["cell"][0]), int(spot["cell"][1])])
	assert_eq(e["sprite"], app["sprite"])
	assert_eq(e["sight"], 0, "Sight.spotter lo ignora: lo ve spot_check")
	var dlg: Dictionary = db.mc(StringName(app["archetype"]))["dlg"]
	assert_eq(e["defeat"], dlg["win"])
	assert_eq(e["victory"], dlg["lose"])
	var table: Dictionary = db.world_text()
	for k: String in ["card", "before", "defeat", "victory", "after"]:
		assert_true(table.has(String(e[k])), "%s existe" % k)


func test_spot_check_distance_axis_and_steps() -> void:
	var at := Vector2i(11, 6)
	assert_eq(McScript.spot_check(at, 3, Vector2i(11, 10)), {}, "a 4 casillas no ve")
	assert_eq(McScript.spot_check(at, 3, at), {})
	var r: Dictionary = McScript.spot_check(at, 3, Vector2i(11, 9))
	assert_eq(r["dir"], "down")
	assert_eq(r["steps"], 2, "camina hasta quedar pegado")
	assert_eq(McScript.spot_check(at, 3, Vector2i(11, 7))["steps"], 0)
	var side: Dictionary = McScript.spot_check(at, 3, Vector2i(10, 6))
	assert_eq(side["dir"], "left")
	assert_eq(side["steps"], 0)
	var diag: Dictionary = McScript.spot_check(at, 3, Vector2i(10, 8))  # eje vertical (mayor)
	assert_eq(diag["dir"], "down")
	assert_eq(diag["steps"], 2)
	assert_eq(McScript.spot_check(at, 3, Vector2i(10, 7))["dir"], "down", "empate: vertical")
	assert_eq(McScript.spot_check(at, 3, Vector2i(14, 6))["dir"], "right")


func test_resume_cell_next_to_player_toward_the_spot() -> void:
	assert_eq(McScript.resume_cell(Vector2i(11, 6), Vector2i(11, 8)), Vector2i(11, 7))
	assert_eq(McScript.resume_cell(Vector2i(11, 6), Vector2i(9, 6)), Vector2i(10, 6))
	assert_eq(McScript.resume_cell(Vector2i(11, 6), Vector2i(11, 6)), Vector2i(11, 6))


func test_build_shape_and_branches() -> void:
	var e: Dictionary = McScript.entry(McState.new_seeded(1), _app(), spot, db)
	var s: Array = McScript.build(e, 2, "down", true)
	assert_eq(s[0]["cmd"], "alert")
	assert_eq(s[1]["cmd"], "face")
	assert_eq(s[2]["cmd"], "approach")
	assert_eq(s[2]["steps"], 2)
	var near: Array = McScript.build(e, 0, "down", false)
	assert_eq(near[0]["cmd"], "face")
	var battle: Dictionary = {}
	for c: Dictionary in near:
		if c["cmd"] == "battle":
			battle = c
	assert_eq(battle["kind"], "mc")
	assert_eq(battle["visit"], McScript.visit_of(e["id"]))
	assert_eq(near.back()["cmd"], "hide")
	var w := WorldState.new()
	w.last_battle = {"won": true, "lost": false}
	var bi: int = near.find(battle)
	var win: Array[String] = _drain(CutsceneQueue.new(near, w, bi + 1))
	assert_true(win.has("say:" + String(e["defeat"])), str(win))
	assert_false(win.has("say:" + String(e["victory"])))
	w.last_battle = {"won": false, "lost": true}
	var lose: Array[String] = _drain(CutsceneQueue.new(near, w, bi + 1))
	assert_true(lose.has("say:" + String(e["victory"])), str(lose))
	assert_false(lose.has("say:" + String(e["defeat"])))
	assert_eq(lose.back(), "hide")


func test_card_pages_use_vars_and_vars_for() -> void:
	var app: Dictionary = _app(6)
	var v: Dictionary = McScript.vars_for(app, db)
	assert_eq(v["name"], app["name"])
	assert_eq(v["badges"], app["medals"])
	assert_eq(v["cycle"], 1)
	assert_eq(v["archetype"], db.mc(StringName(app["archetype"]))["name_es"])
	var pages: PackedStringArray = DialogueText.resolve(db.world_text(), "dlg_reto_cartel", v)
	assert_true(pages[0].contains(String(app["name"])))
	assert_false(pages[0].contains("{"))


func test_faint_line_only_for_archetypes_that_define_it() -> void:
	var with_faint: Array[String] = []
	for id: String in db.mc_ids():
		var line: String = McScript.faint_line(db, StringName(id), TestFixtures.rng(1))
		if line != "":
			with_faint.append(id)
			var pages: PackedStringArray = DialogueText.pages(db.world_text(), String(db.mc(StringName(id))["dlg"]["faint"]))
			assert_true(pages.has(line))
	assert_gt(with_faint.size(), 0, "al menos un arquetipo llora")
	assert_lt(with_faint.size(), db.mc_ids().size(), "no todos")
	assert_eq(McScript.faint_line(db, &"no_existe", TestFixtures.rng(1)), "")


func test_overworld_rules_kind_mc_sets_met_only() -> void:
	var p: PlayerState = GameState.player
	var cmd: Dictionary = {"cmd": "battle", "id": "mc:c0:ruta3:2", "kind": "mc", "visit": "c0:ruta3:2"}
	var cfg: Dictionary = DataDB.balance(&"overworld")
	assert_eq(OverworldRules.apply_battle_result(p, cmd, true, cfg), 0, "la reputacion la lleva McSimulation")
	assert_true(p.world.has_flag("elegido_met"))
	assert_false(p.world.has_flag(WorldState.defeated_flag("mc:c0:ruta3:2")), "repetible: sin flag de derrotado")
	assert_eq(OverworldRules.apply_battle_result(p, cmd, false, cfg), 0)


func test_status_line_matches_cycle_info() -> void:
	var cal: Calendar = GameState.player.calendar
	for cday: int in [0, 5, 14, 17, 20]:
		cal.day_index = ElegidoSchedule.day_of(sched, 0, cday)
		var info: Dictionary = GameState.mc_info()
		var line: String = McBoard.status_line()
		assert_true(line.contains("%d/21" % (cday + 1)), line)
		if info["phase"] == &"crowned":
			assert_true(line.contains("Campe"), line)
		else:
			assert_true(line.contains("%d medallas" % int(info["medals"])), line)
		assert_false(line.contains("{"))


func test_board_tabs_actual_and_history_text() -> void:
	var cal: Calendar = GameState.player.calendar
	cal.day_index = ElegidoSchedule.day_of(sched, 0, 6)
	var cur: String = McBoard.actual_text()
	var info: Dictionary = GameState.mc_info()
	assert_true(cur.contains(String(info["elegido"]["name"])), cur)
	assert_true(cur.contains("%d medallas" % int(info["medals"])))
	assert_true(cur.contains("Ruta 3"), "proxima visita conocida")
	assert_false(cur.contains("{"), cur)
	# Historial: resultados ganado / perdido / no te cruzaste.
	var s: McState = GameState.player.mc
	s.results = {"c0:ruta3:2": "win", "c0:ruta3:4": "loss", "c0:ruta3:6": "missed"}
	var h: String = McBoard.history_text()
	assert_true(h.contains("ganado") and h.contains("perdido") and h.contains("no te cruzaste"), h)
	assert_true(h.contains("Victorias tuyas: 1"), h)
	assert_false(h.contains("{"), h)
	# Con ciclos cerrados aparece su fila y la coronacion.
	cal.day_index = ElegidoSchedule.day_of(sched, 1, 3)
	for d: int in range(1, cal.day_index + 1):
		McSimulation.on_new_day(s, db, d)
	var h2: String = McBoard.history_text()
	assert_true(h2.contains("Coronado el d"), h2)
	assert_true(h2.contains("Ciclo 1") and h2.contains("Ciclo 2"), h2)


func test_next_visit_known_and_skips_done() -> void:
	var s: McState = McState.new_seeded(1)
	var d0: int = ElegidoSchedule.day_of(sched, 0, 0)
	var nv: Dictionary = McNews.next_visit(s, db, d0, &"manana")
	assert_eq(nv["place"], "ruta3")
	assert_eq(nv["cday"], 2)
	assert_eq(nv["kind"], "elegido")
	s.visits_done.append("c0:ruta3:2")
	assert_eq(McNews.next_visit(s, db, d0, &"manana")["cday"], 4)
	assert_eq(McNews.next_visit(s, db, ElegidoSchedule.day_of(sched, 0, 4), &"noche")["cday"], 6, "de noche el puente esta libre")


func test_day_summary_news_lines_headline_and_missed() -> void:
	var s: McState = GameState.player.mc
	var cal: Calendar = GameState.player.calendar
	cal.day_index = ElegidoSchedule.day_of(sched, 0, 1)  # medalla 1 hoy
	var lines: Array[String] = DaySummary.news_lines({"to_day": cal.day_index, "mc": []})
	assert_eq(lines.size(), 1)
	assert_false(lines[0].contains("{"), lines[0])
	cal.day_index = ElegidoSchedule.day_of(sched, 0, 2)  # sin novedad
	assert_eq(DaySummary.news_lines({"to_day": cal.day_index, "mc": []}), [] as Array[String])
	var missed: Array[String] = DaySummary.news_lines({"to_day": cal.day_index, "mc": [{"kind": &"missed", "visit_id": "c0:ruta3:2"}]})
	assert_eq(missed.size(), 1)
	assert_true(missed[0].contains(String(McSimulation.who(s, DataDB.data, 0, "elegido")["name"])), missed[0])


func test_sleep_summary_carries_news_for_the_new_day() -> void:
	var cal: Calendar = GameState.player.calendar
	cal.day_index = ElegidoSchedule.day_of(sched, 0, 0)
	var summary: Dictionary = GameState.sleep()  # amanece en cday 1: medalla 1
	assert_eq(DaySummary.news_lines(summary).size(), 1)


func test_debug_next_cycle_day_and_force_visit() -> void:
	var cal: Calendar = GameState.player.calendar
	cal.day_index = ElegidoSchedule.day_of(sched, 0, 0)
	GameState.debug_next_cycle_day()
	assert_eq(GameState.mc_info()["cday"], 1)
	assert_eq(cal.slot, 0)
	var cday: int = GameState.debug_force_visit()
	assert_eq(cday, 2)
	assert_false(GameState.mc_appearance(&"ruta3").is_empty(), "hay visita hoy por la manana")
	# Resuelta: la siguiente es otra.
	GameState.mc_record(&"c0:ruta3:2", true)
	assert_eq(GameState.debug_force_visit(), 4)
	# De noche el puente esta libre: salta a la siguiente.
	cal.slot = 2
	assert_eq(GameState.debug_force_visit(), 6)
	assert_eq(GameState.mc_appearance(&"ruta3")["kind"], "elegido")


func test_battle_outcome_records_enemy_level_for_dialogue() -> void:
	var s: McState = GameState.player.mc
	var party: Array[PokemonInstance] = []
	for i: int in 3:
		party.append(PokemonInstance.create(db, StringName(db.species_ids()[0]), 12, TestFixtures.rng(i + 1)))
	var app: Dictionary = McSimulation.appearance_at(s, db, ElegidoSchedule.day_of(sched, 0, 2), &"manana", &"ruta3")
	var eng: BattleEngine = BattleFactory.mc(db, s, app, party, party, {}, 3, TestFixtures.rng(1))
	eng.state.outcome = BattleState.Outcome.WIN
	GameState.apply_battle_outcome(eng.state)
	assert_eq(int(GameState.world.last_battle["enemy_level"]), BattleFactory.side_avg_level(eng.state.side(BattleState.ENEMY)))
	var v: Dictionary = {}
	v["level"] = int(GameState.world.last_battle["enemy_level"])
	assert_false(DialogueText.fill("nivel {level}", v).contains("{"))
