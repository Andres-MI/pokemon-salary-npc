extends GutTest
## Flujo del overworld con la escena real: casa -> pueblo -> ruta, tutorial, entrenadores, Elegido,
## objetos, derrota, menu de pausa, tienda, guardado y controles tactiles. Los dialogos van en auto_mode.

const SAVE_TMP := "user://test_flow_save.json"
var _old_path: String
var _sc: OverworldScene


func before_each() -> void:
	SceneRouter.dry_run = true
	Dialogs.auto_mode = true
	_old_path = SaveSystem.path
	SaveSystem.path = SAVE_TMP
	SaveSystem.delete_save()
	var cls: Dictionary = DataDB.data.classes()[0]
	GameState.new_game(StringName(cls["id"]), &"f", StringName(cls["starters"][0]))


func after_each() -> void:
	SaveSystem.delete_save()
	SaveSystem.path = _old_path
	SceneRouter.dry_run = false
	Dialogs.auto_mode = false
	TouchControls.force_visible = false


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


func _step(d: Dir.D) -> void:
	_sc.controller.locked = false if not _sc.busy() else _sc.controller.locked
	_sc.controller.try_step(d, false)
	await _idle()


## Camina por BFS hasta `target` (los warps solo si son el destino). false si no hay camino.
func _goto(target: Vector2i) -> bool:
	var start: Vector2i = _sc.player.cell
	var prev: Dictionary = {start: start}
	var q: Array[Vector2i] = [start]
	var found: bool = false
	while not q.is_empty() and not found:
		var c: Vector2i = q.pop_front()
		for v: Vector2i in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
			var n: Vector2i = c + v
			if prev.has(n) or not _sc.grid.can_enter(n):
				continue
			if n != target and not _sc.map.warp_at(n).is_empty():
				continue
			prev[n] = c
			if n == target:
				found = true
			q.append(n)
	if not found:
		return false
	var path: Array[Vector2i] = []
	var c2: Vector2i = target
	while c2 != start:
		path.push_front(c2)
		c2 = prev[c2]
	var map_before: StringName = _sc.map.id
	for cell: Vector2i in path:
		if _sc.map.id != map_before or _sc.runner.running:
			break
		await _step(Dir.from_vec(cell - _sc.player.cell))
		if _sc.player.cell != cell and _sc.map.id == map_before:
			break  # algo lo interrumpio (cutscene)
	return true


func _put(map_id: StringName, cell: Vector2i, facing: Dir.D = Dir.D.DOWN) -> void:
	GameState.world.map_id = map_id
	GameState.world.cell = cell
	GameState.world.facing = facing
	GameState.world.pending = {}


func test_full_walk_casa_pueblo_gate_and_route() -> void:
	await _spawn()
	assert_eq(String(_sc.map.id), "casa")
	assert_eq(GameState.player.money, 0, "sin kit hasta hablar con la madre")
	# Camina hacia la puerta: la madre te para, da el kit y sigues.
	await _goto(Vector2i(4, 8))
	assert_true(GameState.world.has_flag("got_start_kit"))
	assert_eq(GameState.player.money, 1000)
	assert_eq(GameState.player.item_count(&"poke_ball"), 8)
	assert_eq(GameState.player.item_count(&"potion"), 5)
	await _idle()
	assert_eq(String(_sc.map.id), "pueblo", "la puerta lleva al pueblo")
	assert_eq(_sc.player.cell, Vector2i(6, 9))
	# Casilla del tutorial: sin licencia te devuelve.
	await _goto(Vector2i(14, 2))
	assert_false(GameState.world.has_flag("free_movement"))
	assert_ne(_sc.player.cell, Vector2i(14, 2), "el agente te empuja hacia atras")
	assert_eq(String(_sc.map.id), "pueblo")
	assert_true(_sc.npc_actors.has("agente"))
	# Habla con el sindicalista y vuelve.
	_sc.player.teleport(Vector2i(13, 12), Dir.D.DOWN)
	_sc.grid.move(OverworldScene.PLAYER_ID, Vector2i(13, 12))
	_sc.interact()
	await _idle()
	assert_true(GameState.world.has_flag("met_union"))
	await _goto(Vector2i(14, 2))
	await _idle()
	assert_true(GameState.world.has_flag("free_movement"), "licencia entregada")
	assert_false(_sc.npc_actors.has("agente"), "el agente se retira")
	# Sale a la Ruta 3 por el pasillo norte.
	await _goto(Vector2i(14, 0))
	await _idle()
	assert_eq(String(_sc.map.id), "ruta3")
	assert_eq(_sc.player.cell, Vector2i(10, 38))


func test_trainer_sees_player_approaches_and_goes_to_picker() -> void:
	_put(&"ruta3", Vector2i(7, 24), Dir.D.LEFT)
	await _spawn()
	var t: Actor = _sc.trainer_actors["t_ruta3_2"]
	await _step(Dir.D.LEFT)  # (6,24): a 3 casillas del Child que mira a la derecha
	assert_eq(SceneRouter.last_scene, &"team_picker")
	assert_eq(SceneRouter.last_args["trainer_id"], &"t_ruta3_2")
	assert_eq(SceneRouter.last_args["return_to"], &"overworld")
	assert_eq(t.cell, Vector2i(5, 24), "se acerca hasta quedar adyacente")
	assert_eq(String(GameState.world.pending["script"]), "trainer:t_ruta3_2")
	assert_false(GameState.world.has_flag("defeated:t_ruta3_2"))


func test_trainer_win_marks_defeated_reputation_once_and_does_not_see_again() -> void:
	_put(&"ruta3", Vector2i(7, 24), Dir.D.LEFT)
	await _spawn()
	await _step(Dir.D.LEFT)
	# Vuelve del combate ganado: escena nueva leyendo GameState.
	GameState.world.last_battle = {"won": true, "lost": false, "wild": false}
	await _spawn()
	assert_true(GameState.world.has_flag("defeated:t_ruta3_2"))
	assert_eq(GameState.player.reputation, 4)
	assert_true(GameState.world.pending.is_empty())
	SceneRouter.last_scene = &""
	await _step(Dir.D.RIGHT)
	await _step(Dir.D.LEFT)
	assert_eq(SceneRouter.last_scene, &"", "derrotado no repite")
	assert_eq(GameState.player.reputation, 4)


func test_trainer_loss_respawns_healed_at_last_center_without_marking_defeated() -> void:
	GameState.world.respawn = {"map": "centro", "cell": [7, 7]}
	_put(&"ruta3", Vector2i(7, 24), Dir.D.LEFT)
	await _spawn()
	await _step(Dir.D.LEFT)
	for p: PokemonInstance in GameState.player.party:
		p.hp = 0
	GameState.world.last_battle = {"won": false, "lost": true, "wild": false}
	await _spawn()
	await _idle()
	assert_eq(String(_sc.map.id), "centro")
	assert_eq(_sc.player.cell, Vector2i(7, 7))
	assert_true(GameState.player.has_able_pokemon())
	assert_eq(GameState.player.party[0].hp, GameState.player.party[0].max_hp())
	assert_false(GameState.world.has_flag("defeated:t_ruta3_2"), "quien te derrota no se marca")
	assert_eq(GameState.player.reputation, 0)


func test_wild_loss_without_center_returns_home() -> void:
	_put(&"ruta3", Vector2i(10, 30), Dir.D.UP)
	for p: PokemonInstance in GameState.player.party:
		p.hp = 0
	GameState.world.last_battle = {"won": false, "lost": true, "wild": true}
	await _spawn()
	await _idle()
	var st: Dictionary = DataDB.balance(&"overworld")["start"]
	assert_eq(String(_sc.map.id), String(st["map"]))
	assert_true(GameState.player.has_able_pokemon())


func _visit_day(cday: int, slot: int = 0) -> String:
	var sched: Dictionary = DataDB.data.elegidos_schedule()
	GameState.player.calendar.day_index = ElegidoSchedule.day_of(sched, 0, cday)
	GameState.player.calendar.slot = slot
	return ElegidoSchedule.visit_id(0, "ruta3", cday)


func _mc_spot_cell() -> Vector2i:
	var c: Array = DataDB.data.elegidos_schedule()["visits"]["ruta3"]["spot"]["cell"]
	return Vector2i(int(c[0]), int(c[1]))


func test_mc_visit_challenges_at_trigger_distance_and_loss_frees_the_pass() -> void:
	var vid: String = _visit_day(2)
	var spot: Vector2i = _mc_spot_cell()
	_put(&"ruta3", spot + Vector2i(0, 4), Dir.D.UP)
	await _spawn()
	assert_true(_sc.mc_id.ends_with(vid), "el Elegido de la agenda esta en el puente")
	assert_eq(_sc.actor_of(StringName(_sc.mc_id)).cell, spot)
	await _step(Dir.D.UP)  # a 3 casillas: reta
	assert_eq(SceneRouter.last_scene, &"team_picker")
	assert_eq(SceneRouter.last_args["mc_visit"], StringName(vid))
	assert_eq(String(GameState.world.pending["script"]), "mc:" + vid)
	for p: PokemonInstance in GameState.player.party:
		p.hp = 0
	GameState.mc_record(StringName(vid), false)  # lo que hace apply_battle_outcome al acabar
	GameState.world.last_battle = {"won": false, "lost": true, "wild": false}
	await _spawn()
	await _idle()
	assert_true(GameState.world.has_flag("elegido_met"))
	assert_eq(GameState.player.reputation, int(DataDB.data.elegidos_cfg()["reputation"]["loss"]), "aguantar una vez")
	assert_true(GameState.player.has_able_pokemon())
	# La visita esta resuelta: el puente queda libre y no hay mas retos.
	_put(&"ruta3", spot + Vector2i(0, 4), Dir.D.UP)
	await _spawn()
	assert_eq(_sc.mc_id, "")
	for t: Dictionary in _sc.map.trainers:
		GameState.world.set_flag(WorldState.defeated_flag(String(t["id"])))
	SceneRouter.last_scene = &""
	await _goto(Vector2i(10, 3))
	assert_eq(SceneRouter.last_scene, &"", "sin retos")


func test_mc_win_gives_first_of_cycle_reputation_and_stays_on_route() -> void:
	var vid: String = _visit_day(2)
	_put(&"ruta3", _mc_spot_cell() + Vector2i(0, 4), Dir.D.UP)
	await _spawn()
	await _step(Dir.D.UP)
	GameState.mc_record(StringName(vid), true)
	GameState.world.last_battle = {"won": true, "lost": false, "wild": false}
	await _spawn()
	await _idle()
	var rep: Dictionary = DataDB.data.elegidos_cfg()["reputation"]
	assert_eq(GameState.player.reputation, mini(int(rep["win_first_of_cycle"]), int(rep["cycle_cap"])))
	assert_eq(String(_sc.map.id), "ruta3", "ganar no te manda al Centro")
	assert_eq(_sc.mc_id, "", "se marcha")


func test_mc_absent_at_night_on_other_days_and_when_resolved() -> void:
	var spot: Vector2i = _mc_spot_cell()
	_visit_day(2, 2)  # noche
	_put(&"ruta3", spot + Vector2i(0, 8), Dir.D.UP)
	await _spawn()
	assert_eq(_sc.mc_id, "")
	_visit_day(3)  # sin visita
	_put(&"ruta3", spot + Vector2i(0, 8), Dir.D.UP)
	await _spawn()
	assert_eq(_sc.mc_id, "")
	var vid: String = _visit_day(6)
	GameState.player.mc.visits_done.append(vid)
	_put(&"ruta3", spot + Vector2i(0, 8), Dir.D.UP)
	await _spawn()
	assert_eq(_sc.mc_id, "")


func test_mc_not_challenging_without_able_pokemon_and_other_maps_have_none() -> void:
	_visit_day(2)
	for p: PokemonInstance in GameState.player.party:
		p.hp = 0
	_put(&"ruta3", _mc_spot_cell() + Vector2i(0, 4), Dir.D.UP)
	await _spawn()
	SceneRouter.last_scene = &""
	await _step(Dir.D.UP)
	assert_ne(SceneRouter.last_scene, &"team_picker", "sin aptos no hay reto")
	_put(&"pueblo", Vector2i(10, 10), Dir.D.UP)
	await _spawn()
	assert_eq(_sc.mc_id, "")


func test_mc_dialogue_gets_real_level_and_news_commands_run() -> void:
	await _spawn()
	GameState.world.last_battle = {"won": true, "lost": false, "enemy_level": 17}
	var pages: PackedStringArray = _sc.runner.pages("dlg_mc_monotematico_derrota")
	var text: String = "\n".join(pages)
	assert_true(text.contains("17"), "el nivel real sustituye a {level}: " + text)
	assert_false(text.contains("{level}"))
	GameState.world.last_battle = {}
	for kind: String in ["news", "rumor", "mother"]:
		_sc.run_cmds([{"cmd": "mc_say", "kind": kind}])
		await _idle()
		assert_false(_sc.runner.running, kind)
	_sc.run_cmds([{"cmd": "mc_board"}])
	await _idle()
	assert_false(_sc.runner.running)


func test_exam_aspirant_name_is_the_elegidos_on_agenda_days() -> void:
	await _spawn()
	_visit_day(14)
	GameState.debug_unlock_civil_service()
	var sh: ExamShift = GameState.begin_shift(TestFixtures.rng(1))
	if sh == null:
		pending("turno cerrado ese dia (festivo)")
		return
	assert_true(sh.aspirants[0].has("mc_app"))
	assert_eq(_sc.runner._aspirant_name(0), String(sh.aspirants[0]["mc_app"]["name"]))


func test_pickup_item_once_and_it_survives_save_and_load() -> void:
	_put(&"ruta3", Vector2i(18, 15), Dir.D.UP)
	await _spawn()
	var marker: Node = _sc.item_nodes["r3_ball"]
	assert_true(is_instance_valid(marker))
	var before: int = GameState.player.item_count(&"poke_ball")
	_sc.interact()
	await _idle()
	assert_eq(GameState.player.item_count(&"poke_ball"), before + 1)
	assert_true(GameState.world.has_flag("item:ruta3:r3_ball"))
	assert_false(_sc.item_nodes.has("r3_ball"))
	_sc.interact()
	await _idle()
	assert_eq(GameState.player.item_count(&"poke_ball"), before + 1, "una sola vez")
	# Guardar / cargar: objeto, entrenador derrotado y posicion.
	GameState.world.set_flag("defeated:t_ruta3_1")
	assert_true(SaveSystem.save_game())
	var snapshot: String = JSON.stringify(GameState.to_dict())
	GameState.player.money = 5
	GameState.world.cell = Vector2i.ZERO
	assert_true(SaveSystem.load_game())
	assert_eq(JSON.stringify(GameState.to_dict()), snapshot, "round-trip identico")
	await _spawn()
	assert_eq(_sc.player.cell, Vector2i(18, 15))
	assert_false(_sc.item_nodes.has("r3_ball"), "objeto recogido no reaparece")
	assert_true(GameState.world.has_flag("defeated:t_ruta3_1"))


func test_nurse_heals_for_a_fee_and_sets_respawn() -> void:
	_put(&"centro", Vector2i(7, 4), Dir.D.UP)
	GameState.player.money = 500
	GameState.player.party[0].hp = 1
	await _spawn()
	var cost: int = PokeCenter.cost(GameState.player.party, DataDB.data.battle_cfg())
	_sc.interact()  # Enfermera a 2 casillas tras el mostrador
	await _idle()
	assert_eq(GameState.player.money, 500 - cost)
	assert_eq(GameState.player.party[0].hp, GameState.player.party[0].max_hp())
	assert_eq(String(GameState.world.respawn["map"]), "centro")
	# Sin dinero: cura igual y deja 0.
	GameState.player.money = 3
	GameState.player.party[0].hp = 1
	_sc.interact()
	await _idle()
	assert_eq(GameState.player.money, 0)
	assert_eq(GameState.player.party[0].hp, GameState.player.party[0].max_hp())


func test_pc_terminal_opens_pc_screen_only_in_center() -> void:
	_put(&"centro", Vector2i(11, 3), Dir.D.UP)
	await _spawn()
	_sc.interact()
	await _idle()
	assert_eq(SceneRouter.last_scene, &"pc")
	assert_eq(SceneRouter.last_args["return_to"], &"overworld")
	for id: String in MapData.map_ids():
		if id == "centro":
			continue
		for s: Dictionary in MapData.load_map(StringName(id)).signs:
			assert_ne(String(s.get("script", "")), "pc", "PC solo en el Centro (%s)" % id)


func test_shop_menu_buys_with_quantity_and_refuses_without_money() -> void:
	GameState.player.money = 450
	var m := ShopMenu.new()
	add_child_autofree(m)
	m.run(&"tienda_pueblo")
	await get_tree().process_frame
	m._pick({"id": "potion", "price": 100})
	m._add_qty(3)  # 1 + 3 = 4
	assert_eq(m.qty, 4)
	m._buy()
	assert_eq(GameState.player.money, 50)
	assert_eq(GameState.player.item_count(&"potion"), 4)
	m._add_qty(1)
	m._buy()  # 2 x 100 > 50
	assert_eq(GameState.player.money, 50, "sin dinero no compra")
	assert_eq(GameState.player.item_count(&"potion"), 4)
	assert_true(m.message.text.contains("50"), "avisa de la falta de dinero: %s" % m.message.text)
	m._add_qty(500)
	assert_eq(m.qty, 99, "maximo 99")
	m._done = true
	await get_tree().process_frame


func test_pause_menu_opens_locks_control_and_saves_with_confirmation() -> void:
	await _spawn()
	_sc.open_pause()
	assert_true(_sc.pause.is_open)
	assert_true(_sc.controller.locked)
	assert_false(_sc.controller.try_step(Dir.D.UP, false), "sin mover con el menu abierto")
	await _sc.pause._save()  # auto_mode: confirma
	assert_true(SaveSystem.has_save())
	_sc.pause.close()
	assert_false(_sc.pause.is_open)
	assert_false(_sc.controller.locked)
	# Salir al titulo
	_sc.open_pause()
	await _sc.pause._exit_to_title()
	assert_eq(SceneRouter.last_scene, &"title")


func test_pause_menu_has_the_required_entries() -> void:
	await _spawn()
	var texts: Array[String] = []
	for c: Node in _sc.pause.menu_list.get_children():
		if c is Button:
			texts.append((c as Button).text)
	for t: String in ["Pokémon", "Mochila", "Guardar", "Opciones de prueba", "Salir al título"]:
		assert_true(texts.has(t), t)
	_sc.open_pause()
	assert_false(_sc.pause.gym_button.visible, "sin gimnasio no hay entrada")
	_sc.pause.close()


func test_touch_controls_buttons_and_visibility_option() -> void:
	await _spawn()
	for action: StringName in [&"move_up", &"move_down", &"move_left", &"move_right", &"a", &"b", &"menu"]:
		var b: TouchScreenButton = _sc.touch.buttons[action]
		assert_not_null(b, String(action))
		assert_eq(b.action, String(action))
		assert_gte(b.texture_normal.get_width(), 48, "%s >= 48 px" % action)
		assert_gte(b.texture_normal.get_height(), 48)
	TouchControls.force_visible = false
	assert_eq(TouchControls.should_show(), DisplayServer.is_touchscreen_available())
	TouchControls.force_visible = true
	_sc.touch.refresh()
	assert_true(_sc.touch.visible, "la opcion de prueba fuerza la visibilidad")


func test_player_uses_class_sprite_by_gender() -> void:
	await _spawn()
	for c: Dictionary in DataDB.classes():
		for g: String in ["m", "f"]:
			GameState.player.class_id = StringName(c["id"])
			GameState.player.gender = StringName(g)
			assert_eq(_sc.player_sprite_path(), CharFrames.sprite_path(String(c["sprite"][g])))


func test_look_at_counter_npc_two_cells_away_in_shop() -> void:
	_put(&"tienda", Vector2i(1, 5), Dir.D.UP)
	GameState.player.money = 0
	await _spawn()
	var r: Dictionary = Interaction.resolve(_sc.map, _sc.grid, _sc.player.cell, _sc.player.facing)
	assert_eq(r["id"], &"dependiente")


func test_touch_controls_only_visible_when_player_controls_movement() -> void:
	TouchControls.force_visible = true
	await _spawn()
	await get_tree().process_frame
	assert_true(_sc.touch.visible, "libre en el overworld")
	_sc.pause.open()
	await get_tree().process_frame
	assert_false(_sc.touch.visible, "pausa")
	_sc.pause.close()
	await get_tree().process_frame
	assert_true(_sc.touch.visible)
	_sc.dialogue.active = true
	await get_tree().process_frame
	assert_false(_sc.touch.visible, "dialogo")
	_sc.dialogue.active = false
	_sc.runner.running = true
	await get_tree().process_frame
	assert_false(_sc.touch.visible, "cutscene")
	_sc.runner.running = false
	_sc.transitioning = true
	await get_tree().process_frame
	assert_false(_sc.touch.visible, "transicion (resumen al dormir)")
	_sc.transitioning = false
	assert_true(TouchControls.visible_for(false, false))
	assert_false(TouchControls.visible_for(true, false))
	assert_false(TouchControls.visible_for(false, true))
