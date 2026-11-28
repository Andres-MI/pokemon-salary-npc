extends GutTest
## Pantallas del gimnasio (humo y logica de UI): GymFound, GymMenu (pestanas, compra, contratar, despedir, tipo), GymReport,
## editor de equipo y estado de la pausa. Botones >= 48 px.

var db: GameData = DataDB.data
var p: PlayerState


func before_each() -> void:
	Dialogs.auto_mode = true
	p = GymFixtures.player(db, &"fire", 2, 12, 9000, 25)
	GameState.player = p


func after_each() -> void:
	Dialogs.auto_mode = false


func _all_buttons(n: Node, out: Array[Button]) -> void:
	if n is Button:
		out.append(n as Button)
	for c: Node in n.get_children():
		_all_buttons(c, out)


func _check_button_sizes(root: Node, where: String) -> void:
	var bs: Array[Button] = []
	_all_buttons(root, bs)
	assert_gt(bs.size(), 0, where)
	for b: Button in bs:
		assert_gte(b.custom_minimum_size.y, 48.0, "%s: boton '%s' bajo de 48 px" % [where, b.text])


func _unfounded() -> void:
	p.gym = GymState.new()
	p.world.flags.erase("gym_open")


# ---------------------------------------------------------------- editor de equipo

func test_team_editor_roles_counter_and_reasons() -> void:
	var ed := GymTeamEditor.new()
	add_child_autofree(ed)
	var none: Array[int] = []
	ed.setup(&"fire", none)
	assert_false(bool(ed.check["ok"]))
	assert_gt(GymTeamEditor.reason_lines(db, ed.check).size(), 0, "faltan Pokemon: motivo legible")
	ed._toggle(p.party[0].uid)
	ed._toggle(p.party[1].uid)
	assert_true(bool(ed.check["ok"]), str(ed.check))
	assert_eq(ed.team().size(), 2)
	var role: String = GymTeamEditor.role_text(db, &"fire", ed.check["roles"][0])
	assert_true(role.begins_with("Cuenta"), role)
	ed._toggle(p.party[1].uid)
	assert_eq(ed.uids.size(), 1)


func test_team_editor_over_limit_is_invalid() -> void:
	var ed := GymTeamEditor.new()
	add_child_autofree(ed)
	p.reputation = 0
	var all: Array[int] = []
	for m: PokemonInstance in GymTeamEditor.candidates(p):
		all.append(m.uid)
	for i: int in 3:
		var extra: PokemonInstance = PokemonInstance.create(db, GymFixtures.species_of(db, &"fire", 5 + i), 10, TestFixtures.rng(30 + i))
		p.add_pokemon(extra)
		all.append(extra.uid)
	ed.setup(&"fire", all)
	assert_false(bool(ed.check["ok"]))
	var limit: int = GymRules.team_limit(db, 0)
	assert_gt(all.size(), limit)


# ---------------------------------------------------------------- registro

func test_found_flow_type_team_name_sign() -> void:
	_unfounded()
	var f := GymFound.new()
	add_child_autofree(f)
	f.open_screen()
	_check_button_sizes(f, "tipo")
	assert_eq(f._step, 0)
	f._pick_type(&"fire")
	assert_eq(f._step, 1)
	assert_true(f._next_btn.disabled, "sin equipo no se puede seguir")
	f.editor._toggle(p.party[0].uid)
	f.editor._toggle(p.party[1].uid)
	assert_false(f._next_btn.disabled)
	_check_button_sizes(f, "equipo")
	f._kept_uids = f.editor.uids.duplicate()
	f._show_step(2)
	var names: Array[String] = GymRules.name_options(db, &"fire", p.mc.rng_seed, 0)
	assert_eq(names.size(), 3)
	assert_eq(f.name_choice, names[0])
	f.batch = 1
	f.name_choice = ""
	f._show_step(2)
	assert_ne(f.name_choice, names[0], "otra tanda = otros nombres")
	_check_button_sizes(f, "nombre")
	watch_signals(f)
	f._sign()
	assert_signal_emitted_with_parameters(f, "finished", [true])
	assert_true(p.gym.open)
	assert_eq(p.gym.type, &"fire")
	assert_eq(p.gym.team_uids.size(), 2)


func test_found_cancel_emits_false() -> void:
	_unfounded()
	var f := GymFound.new()
	add_child_autofree(f)
	f.open_screen()
	watch_signals(f)
	f._cancel_pressed()
	assert_signal_emitted_with_parameters(f, "finished", [false])
	assert_false(p.gym.open)


func test_found_invalid_team_cannot_sign() -> void:
	_unfounded()
	var f := GymFound.new()
	add_child_autofree(f)
	f.open_screen()
	f.type = &"fire"
	f._kept_uids = [p.party[0].uid]
	f.name_choice = "X"
	f._show_step(2)
	f._sign()
	assert_false(p.gym.open)
	assert_ne(f._msg.text, "")


# ---------------------------------------------------------------- gestion

func _menu(tab: int = 0) -> GymMenu:
	var m := GymMenu.new()
	add_child_autofree(m)
	m.open_screen(tab)
	return m


func test_menu_all_tabs_build_with_big_buttons() -> void:
	GymFixtures.hire(p, db, "becario")
	var m: GymMenu = _menu()
	for t: int in 5:
		m._select(t)
		_check_button_sizes(m, "pestana %d" % t)
	assert_true(m._open_btn.visible)
	assert_false(m._open_btn.disabled)


func test_menu_open_button_disabled_with_reason_when_team_invalid() -> void:
	p.gym.team_uids.clear()
	var m: GymMenu = _menu()
	assert_true(m._open_btn.disabled)
	assert_ne(m._status.text, "")


func test_menu_from_pause_cannot_open_day() -> void:
	var m := GymMenu.new()
	add_child_autofree(m)
	m.open_screen(0, false)
	assert_false(m._open_btn.visible)


func test_menu_open_day_result() -> void:
	var m: GymMenu = _menu()
	watch_signals(m)
	m._open_day()
	assert_true(bool(m.result["open"]))
	assert_signal_emitted(m, "finished")


func test_menu_buy_upgrade_records_purchase_and_pays() -> void:
	p.gym.upgrades = []
	var m: GymMenu = _menu(GymMenu.Tab.UPGRADES)
	var money: int = p.money
	var row: Dictionary = db.gym_upgrade(&"goteras")
	await m._buy(row)
	assert_true(p.gym.has_upgrade(&"goteras"))
	assert_eq(p.money, money - int(row["cost"]))
	assert_eq(m.result["purchased"], ["goteras"])


func test_menu_cannot_buy_locked_or_without_money() -> void:
	p.gym.upgrades = []
	var m: GymMenu = _menu(GymMenu.Tab.UPGRADES)
	await m._buy(db.gym_upgrade(&"suelo"))
	assert_false(p.gym.has_upgrade(&"suelo"), "bloqueada: requiere goteras")
	p.money = 0
	await m._buy(db.gym_upgrade(&"goteras"))
	assert_false(p.gym.has_upgrade(&"goteras"))
	assert_eq((m.result["purchased"] as Array).size(), 0)


func test_upgrade_lines_show_state_cost_and_effect() -> void:
	p.gym.upgrades = []
	var lines: Array[String] = GymMenu.upgrade_lines(p, db, db.gym_upgrade(&"suelo"))
	assert_true(lines[0].contains(str(int(db.gym_upgrade(&"suelo")["cost"]))))
	assert_true(lines[0].contains("BLOQUEADA"), lines[0])
	assert_ne(lines[1], "")
	p.gym.upgrades = [&"goteras"]
	assert_true(GymMenu.upgrade_lines(p, db, db.gym_upgrade(&"goteras"))[0].contains("COMPRADA"))
	p.money = 0
	assert_true(GymMenu.upgrade_lines(p, db, db.gym_upgrade(&"suelo"))[0].contains("Faltan"))


func test_menu_hire_and_fire() -> void:
	var m: GymMenu = _menu(GymMenu.Tab.HELPERS)
	var cand: Dictionary = GymEconomy.hire_candidates(db, p.mc.rng_seed, p.calendar.day_index)[0]
	m._hire(cand)
	assert_eq(p.gym.helpers.size(), 1)
	assert_eq((m.result["hired"] as Array).size(), 1)
	assert_eq(m.result["hired"][0]["profile"], cand["profile"])
	await m._fire(0)
	assert_eq(p.gym.helpers.size(), 0)
	assert_eq((m.result["fired"] as Array).size(), 1)


func test_menu_hire_without_slot_does_nothing() -> void:
	p.gym.upgrades = []
	GymFixtures.hire(p, db, "becario")
	var m: GymMenu = _menu(GymMenu.Tab.HELPERS)
	for c: Dictionary in GymEconomy.hire_candidates(db, p.mc.rng_seed, p.calendar.day_index):
		if c["profile"] != "becario":
			m._hire(c)
	assert_eq(p.gym.helpers.size(), 1, "cupo base 1")


func test_menu_change_type_costs_and_empties_team() -> void:
	var m: GymMenu = _menu(GymMenu.Tab.TYPE)
	var money: int = p.money
	var other: StringName = &"water"
	await m._change_type(other)
	assert_eq(p.gym.type, other)
	assert_eq(p.money, money - int(db.gym_cfg()["type_change_cost"]))
	assert_eq(p.gym.team_uids.size(), 0)
	assert_true(bool(m.result["type_changed"]))
	assert_eq(m.tab, GymMenu.Tab.TEAM)


func test_menu_save_team_rejects_invalid() -> void:
	var m: GymMenu = _menu(GymMenu.Tab.TEAM)
	var before: Array[int] = p.gym.team_uids.duplicate()
	var none: Array[int] = []
	m.editor.uids = none
	m._save_team()
	assert_eq(p.gym.team_uids, before)
	m.editor._toggle(p.party[0].uid)
	m.editor._toggle(p.party[1].uid)
	m._save_team()
	assert_true(m._status.text.contains("guardado"), m._status.text)


func test_menu_report_tab_empty_and_with_history() -> void:
	var m: GymMenu = _menu(GymMenu.Tab.REPORT)
	assert_true(m._status != null)
	var d: GymDay = GameState.open_gym_day()
	assert_not_null(d)
	GameState.close_gym_day()
	m._select(GymMenu.Tab.REPORT)
	_check_button_sizes(m, "informe")
	m._history = true
	UIKit.clear(m._body)
	m._build_report()


# ---------------------------------------------------------------- informe y resumen

func test_report_lines_and_overlay() -> void:
	var d: GymDay = GameState.open_gym_day()
	var rep: Dictionary = GameState.close_gym_day()
	var lines: Array[Dictionary] = GymReport.report_lines(rep)
	assert_gte(lines.size(), 4)
	var joined: String = ""
	for ln: Dictionary in lines:
		joined += String(ln["text"]) + "\n"
	assert_true(joined.contains(str(int(rep["fees"]))), joined)
	assert_true(joined.contains("Retadores"), joined)
	var r := GymReport.new()
	add_child_autofree(r)
	r.show_report(rep)
	_check_button_sizes(r, "informe del dia")
	assert_not_null(d)


func test_summary_has_one_line_per_simulated_fight() -> void:
	GymFixtures.hire(p, db, "cunado")
	var d: GymDay = GameState.open_gym_day()
	var r := GymReport.new()
	add_child_autofree(r)
	r.show_summary(d)
	_check_button_sizes(r, "resumen")
	assert_eq(d.sim_lines(db, p.gym).size(), d.arrivals.size())


func test_history_line() -> void:
	var s: String = GymReport.history_line({"day": 4, "income": 120, "rep": 2, "arrived": 3})
	assert_true(s.contains("120"))
	assert_true(s.contains("+2"))


# ---------------------------------------------------------------- pausa

func test_pause_gym_status_lines() -> void:
	GymFixtures.hire(p, db, "becario")
	var s: String = PauseMenu.gym_status(p, db, db.balance(&"calendar"))
	assert_true(s.contains(p.gym.name), s)
	assert_true(s.contains("rep 25"), s)
	assert_true(s.contains("Jornada: pendiente"), s)
	assert_true(s.contains("abierto"), s)
	assert_true(s.contains("Próximo pago"), s)
	p.gym.jornada_done_day = p.calendar.day_index
	assert_true(PauseMenu.gym_status(p, db, db.balance(&"calendar")).contains("Jornada: hecha"))
	p.rent.debt = 300
	p.rent.missed = 3
	var s2: String = PauseMenu.gym_status(p, db, db.balance(&"calendar"))
	assert_true(s2.contains("DESALOJO"), s2)
	assert_true(s2.contains("300"), s2)
