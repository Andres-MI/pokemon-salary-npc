extends GutTest
## Humo del overworld: carga la escena desde GameState, mueve al jugador por codigo, warp y encuentro.

var _scene: OverworldScene


func before_each() -> void:
	SceneRouter.dry_run = true
	var cls: Dictionary = DataDB.data.classes()[0]
	GameState.new_game(StringName(cls["id"]), &"f", StringName(cls["starters"][0]))


func after_each() -> void:
	SceneRouter.dry_run = false


func _spawn() -> OverworldScene:
	_scene = (load(String(SceneRouter.SCENES[&"overworld"])) as PackedScene).instantiate() as OverworldScene
	_scene.fade_enabled = false
	add_child_autofree(_scene)
	await get_tree().process_frame
	return _scene


func _walk(sc: OverworldScene, d: Dir.D, run: bool = false) -> void:
	# Gira si hace falta (como una pulsacion corta) y luego avanza.
	sc.controller.try_step(d, run)
	var guard: int = 0
	while sc.player.moving and guard < 100:
		guard += 1
		await get_tree().process_frame


func test_builds_map_layers_and_places_player_from_world_state() -> void:
	var sc: OverworldScene = await _spawn()
	assert_eq(sc.map.errors.size(), 0)
	assert_eq(String(sc.map.id), String(GameState.world.map_id))
	for n: String in ["ground", "deco", "over"]:
		assert_true(sc.map_root.get_node_or_null(n) is TileMapLayer, n)
	assert_gt((sc.map_root.get_node("ground") as TileMapLayer).get_used_cells().size(), 0)
	assert_eq(sc.player.cell, GameState.world.cell)
	assert_eq(sc.camera.zoom, Vector2(2, 2))
	assert_false(sc.controller.allow_run, "interior: sin correr")


func test_walking_moves_one_tile_and_blocks_on_walls() -> void:
	var sc: OverworldScene = await _spawn()
	var start: Vector2i = sc.player.cell
	await _walk(sc, Dir.D.LEFT)
	assert_eq(sc.player.cell, start + Vector2i(-1, 0))
	assert_eq(GameState.world.cell, sc.player.cell)
	assert_eq(GameState.world.steps, 1)
	# Contra la pared superior no avanza.
	var guard: int = 0
	while sc.controller.try_step(Dir.D.UP, false) and guard < 20:
		guard += 1
		while sc.player.moving:
			await get_tree().process_frame
	var top: Vector2i = sc.player.cell
	assert_false(sc.controller.try_step(Dir.D.UP, false))
	assert_eq(sc.player.cell, top)


func test_turn_first_then_walk_via_tick() -> void:
	var sc: OverworldScene = await _spawn()
	var start: Vector2i = sc.player.cell
	var other: Dir.D = Dir.D.LEFT if sc.player.facing != Dir.D.LEFT else Dir.D.RIGHT
	assert_false(sc.controller.tick(other, false, 0.02), "primer toque: solo gira")
	assert_eq(sc.player.facing, other)
	assert_eq(sc.player.cell, start)
	assert_false(sc.controller.tick(other, false, 0.05), "aun no pasan 0,1 s")
	assert_true(sc.controller.tick(other, false, 0.06), "mantenido: avanza")


func test_walk_and_run_durations() -> void:
	var sc: OverworldScene = await _spawn()
	sc.controller.allow_run = true
	sc.player.facing = Dir.D.LEFT
	assert_true(sc.controller.try_step(Dir.D.LEFT, false))
	sc.player._advance(0.24)
	assert_true(sc.player.moving, "andar: 0,25 s por casilla")
	sc.player._advance(0.02)
	assert_false(sc.player.moving)
	assert_true(sc.controller.try_step(Dir.D.RIGHT, true), "vuelve por donde vino (la cama bloquea mas a la izquierda)")
	sc.player._advance(0.124)
	assert_true(sc.player.moving, "correr: 0,125 s por casilla")
	sc.player._advance(0.002)
	assert_false(sc.player.moving)


func test_door_warps_to_other_map_and_back() -> void:
	var sc: OverworldScene = await _spawn()
	var door: Dictionary = sc.map.warps[0]
	var at: Vector2i = MapData.cell_of(door["at"])
	# Coloca al jugador junto a la puerta y entra en ella.
	var from: Vector2i = at - Vector2i(0, 1)
	sc.grid.place(OverworldScene.PLAYER_ID, from)
	sc.player.teleport(from, Dir.D.DOWN)
	var first_map: StringName = sc.map.id
	assert_true(sc.controller.try_step(Dir.D.DOWN, false))
	while sc.player.moving:
		await get_tree().process_frame
	await get_tree().process_frame
	assert_ne(sc.map.id, first_map, "cambia de mapa")
	assert_eq(String(GameState.world.map_id), String(sc.map.id))
	assert_eq(sc.player.cell, MapData.cell_of(door["to_at"]))
	assert_true(sc.grace)
	assert_false(sc.controller.locked)


func test_encounter_goes_to_battle_with_return_to_overworld() -> void:
	var sc: OverworldScene = await _spawn()
	sc.cfg = {"encounter_chance_walk": 1.0, "encounter_chance_run": 1.0}
	# Busca un mapa con hierba alta en los reales y se coloca en ella.
	var found: bool = false
	for id: String in MapData.map_ids():
		var m: MapData = MapData.load_map(StringName(id))
		if m.encounter_zone == &"":
			continue
		for y: int in m.size.y:
			for x: int in m.size.x:
				if not found and m.is_tall_grass(Vector2i(x, y)) and not m.is_solid(Vector2i(x - 1, y)) and m.triggers_at(Vector2i(x, y)).is_empty():
					found = true
					for t: Dictionary in m.trainers:  # sin entrenadores que vean al jugador
						GameState.world.set_flag(WorldState.defeated_flag(String(t["id"])))
					sc.load_map(m.id, Vector2i(x - 1, y), Dir.D.RIGHT)
					sc.grace = false
	assert_true(found, "hay hierba alta en algun mapa con zona")
	assert_true(sc.controller.try_step(Dir.D.RIGHT, false))
	while sc.player.moving:
		await get_tree().process_frame
	assert_eq(SceneRouter.last_scene, &"battle")
	assert_eq(SceneRouter.last_args["return_to"], &"overworld")
	assert_eq(SceneRouter.last_args["mode"], "wild")
