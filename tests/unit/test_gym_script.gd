extends GutTest
## GymScript (puro): mostrador, jornada (resumen, combates del lider uno tras otro, cierre), reanudacion tras un combate,
## textos del retador y del Elegido, actores del mapa y gag de Sanidad.

var db: GameData = DataDB.data
var p: PlayerState


func before_each() -> void:
	p = GymFixtures.player(db, &"fire", 2, 12, 5000, 25)
	p.gym.upgrades = [&"goteras", &"palomas"]
	GameState.player = p


func _day() -> GymDay:
	return GymDay.open(db, p, &"manana")


func _cmds(list: Array, name: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c: Dictionary in list:
		if String(c["cmd"]) == name:
			out.append(c)
	return out


func _check_script(list: Array) -> void:
	var labels: Array[String] = []
	for c: Dictionary in list:
		if String(c["cmd"]) == "label":
			labels.append(String(c["name"]))
	var table: Dictionary = db.world_text()
	for c: Dictionary in list:
		if c.has("text"):
			assert_true(table.has(String(c["text"])), "texto inexistente %s" % c["text"])
		for k: String in ["goto", "yes", "no", "done", "cancel", "open", "close", "fail"]:
			if c.has(k) and String(c[k]) != "":
				assert_true(labels.has(String(c[k])), "etiqueta inexistente %s" % c[k])


func test_desk_before_registration_asks_to_found() -> void:
	p.gym.open = false
	var s: Array = GymScript.desk(p)
	assert_eq(_cmds(s, "gym_found").size(), 1)
	assert_eq(_cmds(s, "gym_menu").size(), 0)
	_check_script(s)


func test_desk_after_registration_opens_menu_and_day() -> void:
	var s: Array = GymScript.desk(p)
	assert_eq(_cmds(s, "gym_menu").size(), 1)
	assert_eq(_cmds(s, "gym_open").size(), 1)
	_check_script(s)


func test_day_script_has_one_battle_per_pending_leader_and_closes() -> void:
	var d: GymDay = _day()
	var s: Array = GymScript.day(db, p, d)
	assert_eq(_cmds(s, "battle").size(), d.leader_queue.size())
	assert_gt(d.leader_queue.size(), 0)
	for i: int in d.leader_queue.size():
		assert_eq(int(_cmds(s, "battle")[i]["n"]), i)
		assert_eq(_cmds(s, "battle")[i]["kind"], "gym")
	assert_eq(String(s[0]["text"]), "dlg_jornada_inicio")
	assert_eq(_cmds(s, "gym_sim_summary").size(), 1)
	assert_eq(String(s.back()["cmd"]), "gym_close")
	_check_script(s)


func test_resume_skips_done_and_starts_with_the_fought_one() -> void:
	var d: GymDay = _day()
	assert_gt(d.leader_queue.size(), 1)
	d.record_leader(p, 0, true)
	var s: Array = GymScript.day(db, p, d, 0)
	assert_eq(String(s[0]["cmd"]), "gym_show")
	assert_true(bool(s[0]["instant"]))
	assert_eq(_cmds(s, "battle").size(), d.leader_queue.size() - 1)
	assert_eq(int(_cmds(s, "battle")[0]["n"]), 1)
	assert_eq(_cmds(s, "gym_sim_summary").size(), 0, "sin resumen ni apertura al reanudar")
	assert_eq(String(s.back()["cmd"]), "gym_close")
	_check_script(s)


func test_resume_after_last_battle_only_comments_and_closes() -> void:
	var d: GymDay = _day()
	for i: int in d.leader_queue.size():
		d.record_leader(p, i, i % 2 == 0)
	var last: int = d.leader_queue.size() - 1
	var s: Array = GymScript.day(db, p, d, last)
	assert_eq(_cmds(s, "battle").size(), 0)
	assert_eq(String(s.back()["cmd"]), "gym_close")


func test_post_branches_on_win_and_loss_texts() -> void:
	var d: GymDay = _day()
	var s: Array = GymScript.post(db, p, d, 0)
	assert_eq(String(s[0]["cmd"]), "if_won")
	var prof: String = String(d.leader_queue[0]["profile"])
	var texts: Array = []
	for c: Dictionary in s:
		if c.has("text"):
			texts.append(String(c["text"]))
	assert_true(texts.has("dlg_retador_gana_" + prof))
	assert_true(texts.has("dlg_retador_pierde_" + prof))
	assert_eq(String(s.back()["cmd"]), "gym_leave")
	_check_script(s)


func test_lines_of_elegido_and_mc() -> void:
	p.calendar.day_index = 14
	var d: GymDay = _day()
	var e: Dictionary = d.leader_queue.back()
	assert_eq(e["kind"], &"mc")
	var ln: Dictionary = GymScript.lines_of(db, p, e)
	assert_true((ln["pre"] as Array).has("dlg_gym_elegido_llega"))
	assert_true((ln["win"] as Array).has("dlg_gym_elegido_medalla8_tramite"), "si le ganas, medalla 8 por via administrativa")
	assert_true((ln["loss"] as Array).has("dlg_gym_elegido_medalla8"))
	p.calendar.day_index = 17
	var d2: GymDay = _day()
	var ln2: Dictionary = GymScript.lines_of(db, p, d2.leader_queue.back())
	assert_true((ln2["pre"] as Array).has("dlg_gym_mc_llega"))
	assert_false((ln2["win"] as Array).has("dlg_gym_elegido_medalla8_tramite"))


func test_every_profile_has_its_three_texts() -> void:
	for row: Variant in db.challenger_profiles():
		var id: String = String((row as Dictionary)["id"])
		for k: String in ["pre", "gana", "pierde"]:
			assert_true(db.world_text().has("dlg_retador_%s_%s" % [k, id]), "dlg_retador_%s_%s" % [k, id])


func test_map_npcs_helpers_and_waiting_line() -> void:
	GymFixtures.hire(p, db, "becario")
	var m: MapData = MapData.load_map(&"almazara", GameState.gym_map_patches(&"almazara"))
	var none: Array[Dictionary] = GymScript.map_npcs(db, p, m, null, false)
	assert_eq(none.size(), 1, "solo el ayudante contratado")
	assert_eq(String(none[0]["id"]), "gym_helper_0")
	assert_eq(MapData.cell_of(none[0]["at"]), m.spots("helpers")[0])
	var d: GymDay = _day()
	var all: Array[Dictionary] = GymScript.map_npcs(db, p, m, d, true)
	assert_eq(all.size(), 1 + d.arrivals.size())
	var pending: Array[Dictionary] = GymScript.map_npcs(db, p, m, d, false)
	assert_eq(pending.size(), 1 + d.leader_queue.size() - _cmds_mc(d))
	var seats: Array[Vector2i] = m.spots("wait")
	for e: Dictionary in all:
		if String(e["id"]).begins_with("gch:"):
			assert_true(seats.has(MapData.cell_of(e["at"])))


func _cmds_mc(d: GymDay) -> int:
	var n: int = 0
	for e: Dictionary in d.leader_queue:
		if e["kind"] == &"mc":
			n += 1
	return n


func test_helper_cmds_strike_text() -> void:
	GymFixtures.hire(p, db, "becario")
	assert_eq(String(GymScript.helper_cmds(p, 0)[1]["text"]), "dlg_ayudante_convenio")
	p.gym.helpers[0]["wage_unpaid"] = 100
	assert_eq(String(GymScript.helper_cmds(p, 0)[1]["text"]), "dlg_ayudante_huelga")


func test_inspection_is_deterministic_and_stops_without_the_penalty() -> void:
	p.gym.upgrades = []
	var days: Array[int] = []
	for d: int in range(0, 80):
		if GymScript.inspection_today(db, p, d):
			days.append(d)
	var again: Array[int] = []
	for d: int in range(0, 80):
		if GymScript.inspection_today(db, p, d):
			again.append(d)
	assert_eq(days, again)
	assert_gt(days.size(), 5)
	assert_lt(days.size(), 50)
	p.gym.upgrades = [&"palomas"]
	for d: int in range(0, 80):
		assert_false(GymScript.inspection_today(db, p, d))


func test_vars_and_sign() -> void:
	var v: Dictionary = GymScript.vars_for(db, p)
	assert_eq(v["gym_name"], p.gym.name)
	assert_eq(v["type"], GymRules.type_name(db, p.gym.type))
	assert_eq(String(GymScript.sign_cmds(p)[0]["text"]), "dlg_gym_cartel")
	p.gym.open = false
	assert_eq(String(GymScript.sign_cmds(p)[0]["text"]), "dlg_cartel_almazara")


func test_new_dialogue_ids_exist_and_fit() -> void:
	var t: Dictionary = GameData.read_json("res://data/dialogue/gym_ui_es.json")
	for k: String in DialogueText.ids(t):
		assert_true(t[k] is Array, k)
		if k.begins_with("dlg_"):
			for page: Variant in t[k]:
				for line: String in String(page).split("\n"):
					assert_lte(line.length(), 44, "%s: linea larga '%s'" % [k, line])
