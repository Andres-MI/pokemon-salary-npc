extends GutTest
## Gimnasio en la escena real del overworld: actores (mostrador, ayudantes, cola), flujo completo de la jornada
## (mostrador -> abrir -> resumen -> combates del lider uno tras otro con reanudacion -> informe), Elegido, cerrado de noche,
## mejora visible tras comprarla y cambio de tipo.

var db: GameData = DataDB.data
var _sc: OverworldScene
var p: PlayerState


func before_each() -> void:
	SceneRouter.dry_run = true
	SceneRouter.last_scene = &""
	Dialogs.auto_mode = true
	GymMenu.auto_open = true
	GameState.new_game(&"bug_catcher", &"f", GymFixtures.species_of(db, &"fire"))
	p = GymFixtures.player(db, &"fire", 2, 12, 5000, 25)
	p.gym.upgrades = [&"goteras", &"palomas"]
	p.calendar.day_index = 8
	p.calendar.slot = 0
	GameState.player = p
	_put(Vector2i(7, 7))


func after_each() -> void:
	SceneRouter.dry_run = false
	Dialogs.auto_mode = false
	GymMenu.auto_open = false
	GameState.gym_day = null


func _put(cell: Vector2i, facing: Dir.D = Dir.D.UP) -> void:
	GameState.world.map_id = &"almazara"
	GameState.world.cell = cell
	GameState.world.facing = facing
	GameState.world.pending = {}


func _spawn() -> OverworldScene:
	if is_instance_valid(_sc):
		_sc.free()
	_sc = (load(String(SceneRouter.SCENES[&"overworld"])) as PackedScene).instantiate() as OverworldScene
	_sc.fade_enabled = false
	add_child(_sc)
	await get_tree().process_frame
	await _idle()
	return _sc


func _idle() -> void:
	var guard: int = 0
	while guard < 900 and (_sc.runner.running or _sc.transitioning or _sc.player.moving):
		guard += 1
		await get_tree().process_frame
	await get_tree().process_frame


func _outcome(n: int, won: bool) -> void:
	var st := BattleState.new()
	st.is_wild = false
	st.gym_n = n
	var e: Dictionary = GameState.gym_day.leader_queue[n]
	if e["kind"] == &"mc":
		st.mc_app = StringName(e["visit_id"])
	st.outcome = BattleState.Outcome.WIN if won else BattleState.Outcome.LOSE
	GameState.apply_battle_outcome(st)


func after_all() -> void:
	if is_instance_valid(_sc):
		_sc.free()


# ---------------------------------------------------------------- actores

func test_scene_has_desk_helpers_and_no_errors() -> void:
	GymFixtures.hire(p, db, "becario")
	await _spawn()
	assert_eq(_sc.map.errors.size(), 0)
	assert_true(_sc.npc_actors.has("mostrador"))
	assert_true(_sc.npc_actors.has("gym_helper_0"))
	assert_eq((_sc.npc_actors["gym_helper_0"] as Actor).cell, _sc.map.spots("helpers")[0])
	assert_false(_sc.npc_actors.has("gym_helper_1"))


func test_desk_interaction_over_the_counter() -> void:
	_put(_sc_desk_front(), Dir.D.UP)
	await _spawn()
	var r: Dictionary = Interaction.resolve(_sc.map, _sc.grid, _sc.player.cell, _sc.player.facing)
	assert_eq(r["kind"], "occupant")
	assert_eq(String(r["id"]), "mostrador")


func _sc_desk_front() -> Vector2i:
	var m: MapData = MapData.load_map(&"almazara")
	return m.spot("desk") + Vector2i(0, 2)


func test_upgrade_changes_what_the_scene_draws() -> void:
	await _spawn()
	var cell: Vector2i = Vector2i(2, 3)
	var before: String = _sc.map.char_at(&"ground", Vector2i(3, 2))
	p.gym.upgrades.append(&"suelo")
	await _sc.runner._gym_after_menu({"purchased": ["suelo"]})
	assert_ne(_sc.map.char_at(&"ground", Vector2i(3, 2)), before, "el suelo cambia al comprar la mejora")
	assert_gt(cell.x, 0)


func test_change_type_reloads_with_new_family() -> void:
	p.gym.upgrades = [&"goteras", &"palomas", &"suelo", &"decoracion"]
	await _spawn()
	var fire_char: String = _sc.map.char_at(&"ground", Vector2i(6, 7))
	p.gym.type = &"water"
	await _sc.runner._gym_after_menu({"type_changed": true})
	assert_ne(_sc.map.char_at(&"ground", Vector2i(6, 7)), fire_char)


# ---------------------------------------------------------------- jornada completa

func test_full_day_flow_with_resumption_and_report() -> void:
	await _spawn()
	_sc.run_script(GymScript.DESK)
	await _idle()
	var d: GymDay = GameState.gym_day
	assert_not_null(d)
	assert_eq(p.calendar.slot, 1, "la jornada consume la franja")
	assert_eq(_sc.player.cell, _sc.map.spot("leader"), "te coloca en tu puesto")
	assert_gt(d.leader_queue.size(), 0)
	var money: int = p.money
	var seen: int = 0
	while GameState.gym_day != null and seen < 10:
		print("DBG seen=", seen, " scene=", SceneRouter.last_scene, " args=", SceneRouter.last_args, " done=", GameState.gym_day.leader_done, " q=", GameState.gym_day.leader_queue.size(), " running=", _sc.runner.running)
		assert_eq(SceneRouter.last_scene, &"battle")
		assert_eq(SceneRouter.last_args["mode"], "gym")
		var n: int = int(SceneRouter.last_args["n"])
		assert_eq(n, seen, "los combates van uno tras otro")
		assert_true(_sc.npc_actors.has(GymScript.SHOWN_ID), "el retador espera en la arena")
		assert_eq((_sc.npc_actors[GymScript.SHOWN_ID] as Actor).cell, _sc.map.spot("challenger"))
		_outcome(n, seen % 2 == 0)
		seen += 1
		SceneRouter.last_scene = &""
		print("DBG pre-spawn pending=", GameState.world.pending, " lb=", GameState.world.last_battle)
		await _spawn()  # el combate cambio de escena: se reanuda desde el estado guardado
	assert_eq(seen, d.leader_queue.size())
	assert_null(GameState.gym_day, "la jornada se cierra sola tras el ultimo combate")
	assert_eq(p.gym.history.size(), 1)
	assert_eq(p.gym.jornada_done_day, 8)
	assert_true(p.gym.today.is_empty())
	var rep: Dictionary = p.gym.history[0]
	assert_eq(p.money, money + int(rep["income"]))
	assert_eq(int(rep["leader_wins"]) + int(rep["leader_losses"]), seen)
	assert_false(_sc.npc_actors.has(GymScript.SHOWN_ID))
	for id: Variant in _sc.npc_actors:
		assert_false(String(id).begins_with("gch:"), "sin retadores tras cerrar")


func test_day_with_helpers_sends_defended_challengers_away() -> void:
	GymFixtures.hire(p, db, "jubilado")
	await _spawn()
	_sc.run_script(GymScript.DESK)
	await _idle()
	var d: GymDay = GameState.gym_day
	var waiting: int = 0
	for id: Variant in _sc.npc_actors:
		if String(id).begins_with("gch:"):
			waiting += 1
	var pending_npc: int = d.leader_queue.size()
	if SceneRouter.last_scene == &"battle":
		pending_npc -= 1  # el que esta en la arena ya salio de la cola de espera
	assert_eq(waiting, pending_npc, "solo esperan los que no vencio el ayudante")
	assert_eq(GymScript.map_npcs(db, p, _sc.map, d, false).size(), 1 + d.leader_queue.size())


func test_elegido_day_goes_last_and_gives_rep() -> void:
	p.calendar.day_index = 14
	p.reputation = 25
	await _spawn()
	_sc.run_script(GymScript.DESK)
	await _idle()
	var d: GymDay = GameState.gym_day
	var last: int = d.leader_queue.size() - 1
	assert_eq(d.leader_queue[last]["kind"], &"mc")
	var guard: int = 0
	while GameState.gym_day != null and guard < 12:
		guard += 1
		_outcome(int(SceneRouter.last_args["n"]), true)
		await _spawn()
	assert_true(p.mc.is_done(String(d.leader_queue[last]["visit_id"])))
	assert_gt(p.reputation, 25)


func test_closed_at_night_says_reason_and_opens_nothing() -> void:
	p.calendar.slot = 2
	await _spawn()
	_sc.run_script(GymScript.DESK)
	await _idle()
	assert_null(GameState.gym_day)
	assert_eq(p.gym.jornada_done_day, -1)
	assert_ne(SceneRouter.last_scene, &"battle")


func test_invalid_team_blocks_the_day() -> void:
	p.gym.team_uids.clear()
	await _spawn()
	_sc.run_script(GymScript.DESK)
	await _idle()
	assert_null(GameState.gym_day)
	assert_eq(p.calendar.slot, 0, "no se pierde la franja")


func test_unfounded_desk_cancels_cleanly() -> void:
	p.gym = GymState.new()
	p.world.flags.erase("gym_open")
	await _spawn()
	_sc.run_script(GymScript.DESK)
	await _idle()
	assert_false(p.gym.open)
	assert_false(_sc.runner.running)


func test_battle_bg_of_the_gym_scene_follows_repairs() -> void:
	await _spawn()
	assert_eq(_sc.map.battle_bg, "indoor", "con goteras arregladas")
	p.gym.upgrades = []
	await _spawn()
	assert_eq(_sc.map.battle_bg, "cave")
