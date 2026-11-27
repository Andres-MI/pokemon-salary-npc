extends GutTest
## Humo de UI: cada escena se instancia y vive un frame; flujo titulo -> combate salvaje.

const WILD_ZONE: StringName = &"ruta3_prueba"
const TRAINER_ID: StringName = &"elegido_prueba"

var _starter: StringName = &""


func before_each() -> void:
	SceneRouter.dry_run = true
	Dialogs.auto_mode = true
	var cls: Dictionary = DataDB.data.classes()[0]
	_starter = StringName(cls["starters"][0])
	GameState.new_game(StringName(cls["id"]), &"f", _starter)


func after_each() -> void:
	SceneRouter.dry_run = false
	Dialogs.auto_mode = false


func _spawn(path: String, args: Dictionary = {}) -> Node:
	SceneRouter.set_args(args)
	var n: Node = (load(path) as PackedScene).instantiate()
	add_child_autofree(n)
	await get_tree().process_frame
	await get_tree().process_frame
	return n


func test_every_non_battle_scene_instantiates() -> void:
	for id: StringName in SceneRouter.SCENES:
		if id == &"battle":
			continue
		var args: Dictionary = {}
		if id == &"starter_select":
			args = {"class_id": DataDB.data.classes()[0]["id"], "gender": &"m"}
		var n: Node = await _spawn(String(SceneRouter.SCENES[id]), args)
		assert_true(is_instance_valid(n), String(id))
		assert_gt(n.get_child_count(), 0, String(id))


func test_battle_scene_instantiates_wild_and_trainer() -> void:
	var w: BattleScene = await _spawn(String(SceneRouter.SCENES[&"battle"]), {"mode": "wild", "zone": WILD_ZONE})
	w.message_delay = 0.0
	assert_not_null(w.eng)
	var t: BattleScene = await _spawn(String(SceneRouter.SCENES[&"battle"]),
		{"mode": "trainer", "trainer_id": TRAINER_ID, "picked": [0]})
	assert_false(t.eng.state.is_wild)


func test_title_to_overworld_to_wild_battle_flow() -> void:
	# Titulo -> clase (si hubiera un guardado, pide confirmar: auto_mode acepta)
	var title: TitleScreen = await _spawn("res://src/ui/title.tscn") as TitleScreen
	title.start_button.pressed.emit()
	assert_eq(SceneRouter.last_scene, &"class_select")
	# Clase (chica) -> inicial
	var cs: ClassSelectScreen = await _spawn("res://src/ui/class_select.tscn") as ClassSelectScreen
	cs._set_gender(&"f")
	var cid := StringName(DataDB.data.classes()[3]["id"])
	cs._choose_class(cid)
	assert_eq(SceneRouter.last_scene, &"starter_select")
	assert_eq(SceneRouter.last_args["gender"], &"f")
	# Inicial -> overworld (casa del jugador)
	var ss: StarterSelectScreen = await _spawn("res://src/ui/starter_select.tscn", SceneRouter.last_args) as StarterSelectScreen
	assert_eq(ss.starters.size(), 3)
	await ss._choose(StringName(ss.starters[1]))
	assert_eq(SceneRouter.last_scene, &"overworld")
	assert_eq(GameState.player.party.size(), 1)
	assert_eq(GameState.player.party[0].species_id, StringName(ss.starters[1]))
	assert_eq(GameState.player.class_id, cid)
	# Overworld (casa) -> combate salvaje por encuentro
	SceneRouter.goto(&"battle", {"mode": "wild", "zone": WILD_ZONE, "return_to": &"overworld"})
	assert_eq(SceneRouter.last_scene, &"battle")
	# Combate: resolver turnos por codigo hasta BATTLE_END
	var args: Dictionary = SceneRouter.last_args
	var eng: BattleEngine = BattleFactory.wild(DataDB.data, args["zone"], GameState.player.party, GameState.player.bag, TestFixtures.rng(5))
	eng.start()
	var ended: bool = false
	var guard: int = 0
	while not eng.is_over() and guard < 300:
		guard += 1
		var evs: Array[BattleEvent]
		if eng.state.side(0).pending_switch:
			evs = eng.resolve_forced_switch(0, eng.state.side(0).first_alive())
		else:
			evs = eng.resolve_turn_auto(eng.legal_actions(0)[0])
		for e: BattleEvent in evs:
			if e.type == BattleEvent.Type.BATTLE_END:
				ended = true
	assert_true(ended, "BATTLE_END emitido")
	var res: Dictionary = GameState.apply_battle_outcome(eng.state)
	assert_true(res.has("money_delta"))


func test_battle_scene_plays_to_the_end_by_itself() -> void:
	var eng: BattleEngine = BattleFactory.wild(DataDB.data, WILD_ZONE, GameState.player.party, GameState.player.bag, TestFixtures.rng(11))
	var sc: BattleScene = (load(String(SceneRouter.SCENES[&"battle"])) as PackedScene).instantiate() as BattleScene
	sc.message_delay = 0.0
	sc.auto_play = true
	SceneRouter.set_args({"engine": eng})
	add_child_autofree(sc)
	var guard: int = 0
	while not sc.finished and guard < 3000:
		guard += 1
		await get_tree().process_frame
	assert_true(sc.finished, "el combate termina solo")
	assert_eq(SceneRouter.last_scene, &"overworld")


func test_trainer_battle_scene_plays_to_the_end() -> void:
	var pl: PlayerState = GameState.player
	var picked: Array[PokemonInstance] = BattleFactory.pick_team(pl.party, [0], 2)
	var eng: BattleEngine = BattleFactory.trainer(DataDB.data, TRAINER_ID, pl.party, picked, pl.bag, TestFixtures.rng(3))
	var sc: BattleScene = (load(String(SceneRouter.SCENES[&"battle"])) as PackedScene).instantiate() as BattleScene
	sc.message_delay = 0.0
	sc.auto_play = true
	SceneRouter.set_args({"engine": eng})
	add_child_autofree(sc)
	var guard: int = 0
	while not sc.finished and guard < 3000:
		guard += 1
		await get_tree().process_frame
	assert_true(sc.finished)


func test_debug_level_up_and_team_picker_limit() -> void:
	var dbg: DebugOptionsScreen = await _spawn("res://src/ui/debug_options.tscn") as DebugOptionsScreen
	var lv: int = GameState.player.party[0].level
	await dbg._level_up()
	assert_eq(GameState.player.party[0].level, lv + 5)
	assert_eq(GameState.trainer_team_limit(), 2)
	dbg._add_rep(20)
	assert_eq(GameState.trainer_team_limit(), 3)
	dbg._add_rep(60)
	assert_eq(GameState.trainer_team_limit(), 6)
	var before: int = GameState.player.money
	dbg._add_money(1000)
	assert_eq(GameState.player.money, before + 1000)


func test_pc_screen_moves_between_party_and_box() -> void:
	GameState.player.party.append(PokemonInstance.create(DataDB.data, _starter, 4, TestFixtures.rng(1)))
	var pc: PCScreen = await _spawn("res://src/ui/pc.tscn") as PCScreen
	pc._tap("party", 1)
	pc._move_selected()
	assert_eq(GameState.player.box.size(), 1)
	pc._tap("box", 0)
	pc._move_selected()
	assert_eq(GameState.player.party.size(), 2)
