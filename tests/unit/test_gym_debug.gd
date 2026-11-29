extends GutTest
## Opciones de prueba del gimnasio: firmar ya, abrir rapido con el tipo del inicial y saltar al dia del Elegido en el gimnasio.

var db: GameData = DataDB.data


func before_each() -> void:
	var cls: Dictionary = db.classes()[0]
	GameState.new_game(StringName(cls["id"]), &"f", StringName(cls["starters"][0]))


func test_sign_rent_now_even_without_money() -> void:
	GameState.player.money = 0
	assert_true(GameState.debug_sign_rent())
	assert_not_null(GameState.player.rent)
	assert_true(GameState.world.has_flag("gym_rented"))
	assert_false(GameState.debug_sign_rent(), "ya firmado")


func test_open_gym_quick_uses_starter_type_and_valid_team() -> void:
	var r: Dictionary = GameState.debug_open_gym()
	assert_true(bool(r["ok"]), str(r))
	var g: GymState = GameState.player.gym
	assert_true(g.open)
	assert_true(db.species(GameState.player.party[0].species_id).get("types", []).has(String(g.type)))
	assert_true(bool(GymRules.validate_player(db, GameState.player)["ok"]))
	assert_true(bool(GameState.gym_availability()["open"]) or GameState.gym_availability()["reason"] != "team")
	assert_eq(String(GameState.debug_open_gym()["reason"]), "already_open")


func test_open_gym_quick_with_a_type_the_gym_lacks_falls_back() -> void:
	GameState.player.party[0].species_id = GymFixtures.species_of(db, &"fire")
	var r: Dictionary = GameState.debug_open_gym()
	assert_true(bool(r["ok"]))
	assert_eq(GameState.player.gym.type, &"fire")


func test_jump_to_elegido_day_in_the_gym() -> void:
	var cday: int = GameState.debug_jump_elegido_gym()
	assert_true(GameState.player.gym.open, "lo abre si falta")
	var sched: Dictionary = db.elegidos_schedule()
	assert_eq(ElegidoSchedule.visit_kind_at(sched, "gym", cday), "elegido")
	assert_eq(ElegidoSchedule.cday_of(sched, GameState.player.calendar.day_index), cday)
	assert_eq(GameState.player.calendar.slot, 0)
	var d: GymDay = GameState.open_gym_day()
	assert_not_null(d)
	assert_eq(d.leader_queue.back()["kind"], &"mc", "el Elegido llega a tu gimnasio")


func test_day_summary_gym_lines() -> void:
	GameState.debug_open_gym()
	var g: GymState = GameState.player.gym
	var summary: Dictionary = {"to_day": g.opened_day + 1, "gym": [{"kind": &"wage", "uid": 99, "amount": 100, "paid": true},
		{"kind": &"medal_given", "visit_id": "c0:gym:14", "rep": -3}]}
	var lines: Array[String] = DaySummary.gym_lines(summary)
	var joined: String = "\n".join(lines)
	assert_true(joined.contains("100"), joined)
	assert_true(joined.contains("medalla 8"), joined)
	assert_true(joined.contains(g.name), "noticia de la apertura")
