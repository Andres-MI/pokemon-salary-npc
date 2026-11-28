extends GutTest
## GymEconomy: cobro, patrocinio, reputacion, semana (alquiler y sueldos), impago, mejoras, ayudantes, calendario.

var db: GameData = GameData.from_disk()


func _cal() -> Dictionary:
	return db.balance(&"calendar")


func _p(money: int = 5000, rep: int = 25) -> PlayerState:
	var p: PlayerState = GymFixtures.player(db, &"fire", 2, 12, money, rep)
	p.gym.upgrades = [&"goteras", &"palomas"]
	return p


func _report(p: PlayerState, fees: int, sponsor: int, rep: int, day: int = 0) -> Dictionary:
	return {"day": day, "fees": fees, "sponsor": sponsor, "income": fees + sponsor, "rep": rep}


# ---------------------------------------------------------------- ingresos

func test_fee_and_sponsor_modifiers() -> void:
	var g := GymState.new()
	assert_eq(g.fee(db), 60)
	g.upgrades = [&"goteras"]
	assert_eq(GymEconomy.sponsor(db, g, 40), roundi(3 * 40 * 0.75), "palomas: x0,75")
	g.upgrades = [&"goteras", &"palomas"]
	assert_eq(GymEconomy.sponsor(db, g, 40), 120)
	g.upgrades = [&"goteras", &"palomas", &"suelo", &"decoracion"]
	assert_eq(g.fee(db), 70)
	assert_eq(GymEconomy.sponsor(db, g, 40), 150, "decoracion x1,25")


func test_apply_day_pays_through_ledger_and_closes() -> void:
	var p: PlayerState = _p(1000, 25)
	p.gym.today = {"day": 3}
	GymEconomy.apply_day(p, db, _report(p, 180, 75, 4, 3))
	assert_eq(p.money, 1000 + 255)
	assert_eq(p.reputation, 29)
	assert_eq(p.ledger.totals()["gym_fee"], 180)
	assert_eq(p.ledger.totals()["gym_sponsor"], 75)
	assert_true(p.gym.today.is_empty())
	assert_eq(p.gym.jornada_done_day, 3)
	assert_eq(p.gym.history.size(), 1)


func test_reputation_never_negative_and_history_capped() -> void:
	var p: PlayerState = _p(1000, 1)
	for d: int in 20:
		GymEconomy.apply_day(p, db, _report(p, 0, 0, -3, d))
	assert_eq(p.reputation, 0)
	assert_eq(p.gym.history.size(), 14)
	assert_eq(int(p.gym.history[0]["day"]), 6)


func test_typical_day_numbers() -> void:
	var p: PlayerState = _p(0, 25)
	assert_eq(3 * p.gym.fee(db) + GymEconomy.sponsor(db, p.gym, p.reputation), 255)


# ---------------------------------------------------------------- calendario / jornada

func test_start_day_consumes_slot_once_per_day() -> void:
	var p: PlayerState = _p()
	assert_true(bool(GymEconomy.availability(p, db, _cal())["open"]))
	var d: GymDay = GymEconomy.start_day(p, db, _cal())
	assert_not_null(d)
	assert_eq(p.calendar.slot, 1, "manana -> tarde")
	assert_eq(p.calendar.points, 0)
	assert_eq(p.gym.jornada_done_day, p.calendar.day_index)
	var a: Dictionary = GymEconomy.availability(p, db, _cal())
	assert_eq(a["reason"], "done")
	assert_eq(a["text"], "dlg_gym_cerrado_hecho")
	assert_null(GymEconomy.start_day(p, db, _cal()))


func test_not_at_night_nor_league_nor_unfounded() -> void:
	var p: PlayerState = _p()
	p.calendar.slot = 2
	assert_eq(GymEconomy.availability(p, db, _cal())["reason"], "night")
	p.calendar.slot = 0
	p.world.set_flag("league_active")
	assert_eq(GymEconomy.availability(p, db, _cal())["reason"], "league")
	assert_null(GymEconomy.start_day(p, db, _cal()))
	var q: PlayerState = PlayerState.new_game(db, &"bug_catcher", &"f", GymFixtures.species_of(db, &"fire"), TestFixtures.rng(1), false)
	assert_eq(GymEconomy.availability(q, db, _cal())["reason"], "not_open")


func test_sunday_opens_and_afternoon_opens() -> void:
	var p: PlayerState = _p()
	p.calendar.day_index = 6  # domingo
	p.calendar.slot = 1
	assert_true(bool(GymEconomy.availability(p, db, _cal())["open"]))


func test_invalid_team_blocks_without_losing_the_slot() -> void:
	var p: PlayerState = _p()
	p.gym.team_uids = [1, 99]
	var a: Dictionary = GymEconomy.availability(p, db, _cal())
	assert_eq(a["reason"], "team")
	assert_eq(a["text"], "dlg_gym_cerrado_equipo")
	assert_null(GymEconomy.start_day(p, db, _cal()))
	assert_eq(p.calendar.slot, 0)
	assert_eq(p.gym.jornada_done_day, -1)


func test_rep_drop_lowers_limit_and_invalidates_team() -> void:
	var p: PlayerState = GymFixtures.player(db, &"fire", 3, 10, 5000, 20)
	assert_true(bool(GymEconomy.availability(p, db, _cal())["open"]))
	p.reputation = 19
	var a: Dictionary = GymEconomy.availability(p, db, _cal())
	assert_eq(a["reason"], "team")
	assert_eq(a["check"]["reasons"][0]["key"], &"ui_gym_equipo_tamano_max")


func test_finish_day_applies_report() -> void:
	var p: PlayerState = _p(100, 25)
	var d: GymDay = GymEconomy.start_day(p, db, _cal())
	var r: Dictionary = GymEconomy.finish_day(p, db, d)
	assert_eq(p.money, 100 + int(r["income"]))
	assert_true(p.gym.today.is_empty())


# ---------------------------------------------------------------- semana: alquiler y sueldos

func _advance(p: PlayerState, to_day: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	while p.calendar.day_index < to_day:
		p.calendar.day_index += 1
		out.append_array(GymEconomy.on_new_day(p, db, p.calendar.day_index))
	return out


func _keep_open(p: PlayerState, until: int) -> void:
	p.gym.jornada_done_day = until  # evita la penalizacion por cerrado en estos tests (se prueba aparte)


func test_week_charges_rent_and_wages_in_order() -> void:
	var p: PlayerState = _p(5000)
	GymFixtures.hire(p, db, "becario")
	var wage: int = 100
	p.gym.helpers[0]["hired_day"] = -30
	var money0: int = p.money
	var ev: Array[Dictionary] = _advance(p, 7)
	assert_eq(p.money, money0 - 600 - wage)
	var kinds: Array = ev.filter(func(e: Dictionary) -> bool: return e["kind"] != &"closed_penalty").map(func(e: Dictionary) -> StringName: return e["kind"])
	assert_eq(kinds, [&"rent", &"wage"], "alquiler antes que sueldos")
	assert_eq(p.rent.next_due, 14)


func test_first_week_wage_is_prepaid_on_hire() -> void:
	var p: PlayerState = _p(5000)
	p.calendar.day_index = 5
	GymFixtures.hire(p, db, "cunado")
	assert_eq(p.money, 5000 - 150)
	var money: int = p.money
	_advance(p, 7)  # el cobro del dia 7 cae dentro de la primera semana prepagada
	assert_eq(p.money, money - 600)
	_advance(p, 14)
	assert_eq(p.money, money - 1200 - 150)


func test_no_money_means_unpaid_events_never_negative() -> void:
	var p: PlayerState = _p(100)
	GymFixtures.hire(p, db, "becario")
	p.gym.helpers[0]["hired_day"] = -30
	var ev: Array[Dictionary] = _advance(p, 7)
	assert_gte(p.money, 0)
	assert_eq(p.rent.missed, 1)
	assert_eq(p.rent.debt, 600)
	assert_eq(p.gym.helpers[0]["wage_unpaid"], 100)
	assert_eq(p.gym.wage_debt(), 100)
	assert_true(ev.any(func(e: Dictionary) -> bool: return e["kind"] == &"strike"))
	assert_eq(p.gym.active_helpers().size(), 0, "en huelga no defiende")


func test_debts_paid_next_day_in_order_rent_debt_then_wages() -> void:
	var p: PlayerState = _p(100)
	GymFixtures.hire(p, db, "becario")
	p.gym.helpers[0]["hired_day"] = -30
	_advance(p, 7)
	p.money = 600 + 100 + 50  # alcanza deuda de alquiler + sueldo atrasado
	p.calendar.day_index = 8
	var ev: Array[Dictionary] = GymEconomy.on_new_day(p, db, 8)
	assert_eq(p.rent.debt, 0)
	assert_eq(p.rent.missed, 0)
	assert_eq(p.gym.helpers[0]["wage_unpaid"], 0)
	assert_eq(p.money, 50)
	var kinds: Array = ev.filter(func(e: Dictionary) -> bool: return e["kind"] != &"closed_penalty").map(func(e: Dictionary) -> StringName: return e["kind"])
	assert_eq(kinds, [&"rent_debt_paid", &"wage_arrears_paid"])


func test_wage_arrears_wait_when_rent_debt_eats_the_money() -> void:
	var p: PlayerState = _p(0)
	p.gym.helpers = [{"uid": 1, "profile": "becario", "seed": 1, "hired_day": -30, "wage_unpaid": 100}]
	p.rent.debt = 600
	p.rent.missed = 1
	p.money = 650
	GymEconomy.on_new_day(p, db, 1)
	assert_eq(p.rent.debt, 0)
	assert_eq(p.gym.helpers[0]["wage_unpaid"], 100, "primero la deuda de alquiler; el sueldo espera")
	assert_eq(p.money, 50)


func test_three_missed_rents_evict_and_paying_reopens_keeping_upgrades() -> void:
	var p: PlayerState = _p(0)
	var ups: int = p.gym.upgrades.size()
	var events: Array[Dictionary] = _advance(p, 21)
	assert_eq(p.rent.missed, 3)
	assert_true(GymEconomy.evicted(p, db))
	assert_true(events.any(func(e: Dictionary) -> bool: return e["kind"] == &"eviction"))
	var a: Dictionary = GymEconomy.availability(p, db, _cal())
	assert_eq(a["reason"], "evicted")
	assert_eq(a["text"], "dlg_gym_cerrado_desalojo")
	assert_eq(p.gym.upgrades.size(), ups)
	p.money = 5000
	GymEconomy.on_new_day(p, db, 22)
	assert_false(GymEconomy.evicted(p, db))
	assert_eq(p.rent.debt, 0)
	assert_true(bool(GymEconomy.availability(p, db, _cal())["open"]) or GymEconomy.availability(p, db, _cal())["reason"] != "evicted")


func test_rent_two_weeks_in_one_step_charges_two() -> void:
	var p: PlayerState = _p(5000)
	p.calendar.day_index = 15
	GymEconomy.on_new_day(p, db, 15)
	assert_eq(p.money, 5000 - 1200)


func test_closed_streak_penalty_after_grace() -> void:
	var p: PlayerState = _p(100000, 30)
	p.gym.opened_day = 0
	var reps: Array[int] = []
	for d: int in range(1, 8):
		p.calendar.day_index = d
		GymEconomy.on_new_day(p, db, d)
		reps.append(p.reputation)
	# dias 1..3 sin jornada: gracia; del 4 al 7: -1 cada dia
	assert_eq(str(reps), "[30, 30, 30, 29, 28, 27, 26]")
	p.gym.jornada_done_day = 7
	p.calendar.day_index = 8
	GymEconomy.on_new_day(p, db, 8)
	assert_eq(p.gym.closed_streak, 0)
	assert_eq(p.reputation, 26)


func test_no_closed_penalty_in_league_or_evicted() -> void:
	var p: PlayerState = _p(100000, 30)
	p.gym.closed_streak = 10
	p.world.set_flag("league_active")
	GymEconomy.on_new_day(p, db, 5)
	assert_eq(p.reputation, 30)
	p.world.flags.erase("league_active")
	p.rent.missed = 3
	p.rent.debt = 1800
	p.money = 0
	GymEconomy.on_new_day(p, db, 6)
	assert_eq(p.reputation, 30)


func test_medal_given_costs_rep_and_counts() -> void:
	var p: PlayerState = _p(0, 10)
	var ev: Array[Dictionary] = [{"kind": &"missed", "visit_id": "c0:gym:15"}, {"kind": &"missed", "visit_id": "c0:ruta3:2"},
		{"kind": &"missed", "visit_id": "c0:gym:17"}]
	var out: Array[Dictionary] = GymEconomy.on_mc_events(p, db, ev)
	assert_eq(out.size(), 1, "solo el Elegido en el gimnasio; ni ruta3 ni el MC")
	assert_eq(p.reputation, 7)
	assert_eq(p.gym.medals_lost, 1)


# ---------------------------------------------------------------- mejoras y tipo

func test_upgrade_requirements_cost_and_once() -> void:
	var p: PlayerState = _p(10000)
	p.gym.upgrades.clear()
	assert_eq(GymEconomy.upgrade_state(p, db, &"suelo"), &"locked")
	assert_false(GymEconomy.buy_upgrade(p, db, &"suelo"))
	assert_true(GymEconomy.buy_upgrade(p, db, &"goteras"))
	assert_eq(p.money, 9400)
	assert_false(GymEconomy.buy_upgrade(p, db, &"goteras"), "una sola vez")
	assert_eq(GymEconomy.upgrade_state(p, db, &"goteras"), &"owned")
	assert_true(GymEconomy.buy_upgrade(p, db, &"suelo"))
	assert_eq(p.gym.fee(db), 70)
	assert_false(GymEconomy.buy_upgrade(p, db, &"decoracion"), "falta palomas")
	assert_true(GymEconomy.buy_upgrade(p, db, &"palomas"))
	assert_true(GymEconomy.buy_upgrade(p, db, &"decoracion"))
	assert_eq(p.ledger.totals()["gym_upgrade"], -(600 + 800 + 300 + 1000))


func test_upgrade_without_money_fails() -> void:
	var p: PlayerState = _p(599)
	p.gym.upgrades.clear()
	assert_eq(GymEconomy.upgrade_state(p, db, &"goteras"), &"unaffordable")
	assert_false(GymEconomy.buy_upgrade(p, db, &"goteras"))
	assert_eq(p.money, 599)


func test_upgrade_effects_slots_and_waiting_room() -> void:
	var p: PlayerState = _p(100000)
	p.gym.upgrades.clear()
	for id: StringName in [&"goteras", &"ayudantes_1", &"suelo", &"ayudantes_2", &"sala_1", &"sala_2", &"sala_3"]:
		assert_true(GymEconomy.buy_upgrade(p, db, id), String(id))
	assert_eq(p.gym.helper_slots(db), 3)
	assert_eq(p.gym.challenger_count(db), 6)


func test_change_type_costs_and_empties_team() -> void:
	var p: PlayerState = _p(1500)
	assert_false(GymEconomy.change_type(p, db, p.gym.type), "mismo tipo")
	assert_false(GymEconomy.change_type(p, db, &"nonexistent"))
	assert_true(GymEconomy.change_type(p, db, &"water"))
	assert_eq(p.money, 500)
	assert_eq(p.gym.type, &"water")
	assert_true(p.gym.team_uids.is_empty())
	assert_eq(GymEconomy.availability(p, db, _cal())["reason"], "team")
	p.money = 999
	assert_false(GymEconomy.change_type(p, db, &"grass"), "solo si hay dinero")


# ---------------------------------------------------------------- ayudantes

func test_hire_candidates_three_distinct_stable_by_week() -> void:
	var a: Array[Dictionary] = GymEconomy.hire_candidates(db, 99, 0)
	assert_eq(a.size(), 3)
	var ids: Dictionary = {}
	for c: Dictionary in a:
		ids[c["profile"]] = true
		assert_gt(int(c["wage"]), 0)
		assert_true(String(c["name"]) != "")
	assert_eq(ids.size(), 3)
	assert_eq(JSON.stringify(a), JSON.stringify(GymEconomy.hire_candidates(db, 99, 6)), "misma semana")
	assert_ne(JSON.stringify(a), JSON.stringify(GymEconomy.hire_candidates(db, 99, 7)), "otra semana")


func test_hire_needs_slot_money_and_listed_candidate() -> void:
	var p: PlayerState = _p(120)
	var cands: Array[Dictionary] = GymEconomy.hire_candidates(db, p.mc.rng_seed, 0)
	var cheap: Dictionary = {}
	var dear: Dictionary = {}
	for c: Dictionary in cands:
		if c["profile"] == "becario":
			cheap = c
		if c["profile"] == "jubilado":
			dear = c
	assert_false(GymEconomy.hire(p, db, dear), "200 > 120")
	assert_false(GymEconomy.hire(p, db, {"profile": "becario", "seed": 1}), "no esta en el tablon")
	assert_true(GymEconomy.hire(p, db, cheap))
	assert_eq(p.money, 20)
	assert_eq(p.gym.helpers.size(), 1)
	assert_eq(p.gym.helpers[0]["uid"], 1)
	p.money = 1000
	assert_false(GymEconomy.hire(p, db, dear), "cupo base 1")
	p.gym.upgrades.append(&"ayudantes_1")
	assert_true(GymEconomy.hire(p, db, dear))
	assert_eq(p.gym.helpers[1]["uid"], 2)
	assert_eq(GymEconomy.weekly_wages(p, db), 300)


func test_fire_is_free_and_frees_slot() -> void:
	var p: PlayerState = _p(1000)
	GymFixtures.hire(p, db, "cunado")
	var money: int = p.money
	assert_true(GymEconomy.fire(p, 0))
	assert_eq(p.money, money)
	assert_false(GymEconomy.fire(p, 0))
	assert_eq(p.gym.helpers.size(), 0)


# ---------------------------------------------------------------- registro

func test_open_gym_validations() -> void:
	var p: PlayerState = PlayerState.new_game(db, &"bug_catcher", &"f", GymFixtures.species_of(db, &"fire"), TestFixtures.rng(1), false)
	p.add_pokemon(PokemonInstance.create(db, GymFixtures.species_of(db, &"fire", 1), 5, TestFixtures.rng(2)))
	var uids: Array[int] = [1, 2]
	assert_eq(GymEconomy.open_gym(p, db, &"fire", "X", uids)["reason"], "no_rent")
	p.rent = RentContract.sign(&"almazara", db.buildings()["almazara"], 0)
	assert_eq(GymEconomy.open_gym(p, db, &"nope", "X", uids)["reason"], "bad_input")
	assert_eq(GymEconomy.open_gym(p, db, &"fire", "  ", uids)["reason"], "bad_input")
	var bad: Array[int] = [1, 1]
	assert_eq(GymEconomy.open_gym(p, db, &"fire", "X", bad)["reason"], "team")
	var one: Array[int] = [1]
	assert_eq(GymEconomy.open_gym(p, db, &"fire", "X", one)["reason"], "team")
	var r: Dictionary = GymEconomy.open_gym(p, db, &"fire", " Nombre ", uids)
	assert_true(r["ok"])
	assert_true(p.gym.open)
	assert_eq(p.gym.name, "Nombre")
	assert_true(p.world.has_flag("gym_open"))
	assert_eq(GymEconomy.open_gym(p, db, &"fire", "X", uids)["reason"], "already_open")


func test_set_team_only_when_valid() -> void:
	var p: PlayerState = _p()
	var before: Array[int] = p.gym.team_uids.duplicate()
	var bad: Array[int] = [1]
	assert_false(GymEconomy.set_team(p, db, bad)["ok"])
	assert_eq(p.gym.team_uids, before)
	var ok: Array[int] = [2, 1]
	assert_true(GymEconomy.set_team(p, db, ok)["ok"])
	assert_eq(p.gym.team_uids, ok)


func test_exam_shift_closed_when_gym_open() -> void:
	var p: PlayerState = _p()
	p.world.set_flag("free_movement")
	p.world.set_flag("civil_applied")
	var cfg: Dictionary = db.exam()
	var a: Dictionary = ExamShift.availability(p, cfg, db.balance(&"calendar"))
	assert_false(a["open"])
	assert_eq(a["reason"], "gym_open")
	assert_eq(a["text"], "dlg_jefe_convalidado")
	assert_true(db.world_text().has("dlg_jefe_convalidado"))
