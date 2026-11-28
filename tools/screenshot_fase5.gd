extends SceneTree
## Capturas de la fase 5 (gimnasio). Necesita render:
##   xvfb-run -a godot --path . -s tools/screenshot_fase5.gd -- <escenario> <salida.png>
## Escenarios: ruinas | abrir_tipo | abrir_equipo | gimnasio | combate | informe | mejoras | completo | pausa | resumen

var gs: Node
var db: GameData


func _init() -> void:
	create_timer(60.0).timeout.connect(quit)  # por si un error en una corrutina deja la captura colgada
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_run.call_deferred(args[0], args[1])


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame


func _overworld(cell: Vector2i, facing: String = "up", show_all: bool = false) -> Node:
	gs.world.map_id = &"almazara"
	gs.world.cell = cell
	gs.world.facing = Dir.from_name(facing)
	var n: Node = (load(String(root.get_node("SceneRouter").SCENES[&"overworld"])) as PackedScene).instantiate()
	n.gym_show_all = show_all
	root.add_child(n)
	return n


func _setup_gym(type: StringName, upgrades: Array, helpers: Array, rep: int = 25) -> void:
	gs.player = GymFixtures.player(db, type, 3, 14, 6000, rep)
	gs.player.calendar.slot = 0
	gs.player.calendar.day_index = 8
	for u: Variant in upgrades:
		gs.player.gym.upgrades.append(StringName(u))
	for h: Variant in helpers:
		GymFixtures.hire(gs.player, db, String(h))


func _run(kind: String, out: String) -> void:
	await process_frame
	gs = root.get_node("GameState")
	db = root.get_node("DataDB").data
	var cls: Dictionary = db.classes()[0]
	gs.new_game(StringName(cls["id"]), &"f", StringName(cls["starters"][0]))
	var router: Node = root.get_node("SceneRouter")
	var all: Array = ["goteras", "palomas", "suelo", "decoracion", "ayudantes_1", "ayudantes_2", "sala_1", "sala_2", "sala_3"]
	match kind:
		"ruinas":
			gs.player.rent = RentContract.sign(&"almazara", db.buildings()["almazara"], 0)
			gs.player.world.set_flag("gym_rented")
			_overworld(Vector2i(7, 6))
			await _wait(25)
		"abrir_tipo", "abrir_equipo":
			gs.player = GymFixtures.player(db, &"fire", 3, 14, 6000, 25)
			gs.player.gym = GymState.new()
			gs.player.world.flags.erase("gym_open")
			var o: Node = (load("res://src/ui/gym_found.gd") as GDScript).new()
			root.add_child(o)
			o.open_screen()
			if kind == "abrir_equipo":
				o.type = &"fire"
				o._show_step(1)
				await _wait(3)
				for i: int in 2:  # dos Pokemon de otro tipo: el equipo no cumple la mayoria
					gs.player.add_pokemon(PokemonInstance.create(db, GymFixtures.species_of(db, &"water", i), 14, RandomNumberGenerator.new()))
				var pt: Array[PokemonInstance] = gs.player.party
				var u: Array[int] = [pt[0].uid, pt[pt.size() - 2].uid, pt[pt.size() - 1].uid]
				o.editor.uids = u
				o.editor._rebuild()
				await _wait(2)
			await _wait(15)
		"gimnasio":
			_setup_gym(&"fire", ["goteras", "palomas", "ayudantes_1", "sala_1"], ["becario", "cunado"])
			gs.player.calendar.day_index = 8
			gs.open_gym_day()
			_overworld(Vector2i(6, 3), "down", true)
			await _wait(30)
		"combate":
			_setup_gym(&"fire", ["goteras", "palomas", "suelo"], ["becario"])
			gs.open_gym_day()
			gs.world.map_id = &"almazara"
			router.set_args({"mode": "gym", "n": 0})
			var b: Node = (load(String(router.SCENES[&"battle"])) as PackedScene).instantiate()
			b.message_delay = 0.2
			root.add_child(b)
			await create_timer(4.0).timeout
		"informe", "resumen":
			_setup_gym(&"water", ["goteras"], ["becario"])
			var d: Variant = gs.open_gym_day()
			var o2: Node = (load("res://src/ui/gym_report.gd") as GDScript).new()
			root.add_child(o2)
			if kind == "informe":
				o2.show_report(gs.close_gym_day())
			else:
				o2.show_summary(d)
			await _wait(15)
		"mejoras":
			_setup_gym(&"fire", ["goteras", "palomas"], ["becario"])
			var m: Node = (load("res://src/ui/gym_menu.gd") as GDScript).new()
			root.add_child(m)
			m.open_screen(2)
			await _wait(15)
		"pausa":
			_setup_gym(&"fire", ["goteras"], ["becario"])
			var n3: Node = _overworld(Vector2i(6, 3), "down")
			await _wait(20)
			n3.open_pause()
			await _wait(10)
		"completo":
			_setup_gym(&"fire", all, ["becario", "cunado", "jubilado"], 60)
			gs.open_gym_day()
			_overworld(Vector2i(6, 3), "down", true)
			await _wait(30)
	for c: Node in root.get_children():
		if c.has_method("open_pause") and c.get("touch") != null:
			c.set_process(false)
			c.touch.visible = false
	await _wait(2)
	root.get_texture().get_image().save_png(out)
	print("guardado ", out)
	quit()
