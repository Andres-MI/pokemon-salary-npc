extends SceneTree
## Captura de pantalla de una escena (necesita render: xvfb-run -a godot --path . -s tools/screenshot.gd -- <escena> <salida.png>)
## Escenas: battle | hub | overworld | team | any ruta res://...tscn


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_run.call_deferred(args[0], args[1])


func _run(kind: String, out: String) -> void:
	await process_frame
	var gs: Node = root.get_node("GameState")
	var db: GameData = root.get_node("DataDB").data
	var cls: Dictionary = db.classes()[0]
	gs.new_game(StringName(cls["id"]), &"f", StringName(cls["starters"][0]))
	var router: Node = root.get_node("SceneRouter")
	var path: String = kind
	match kind:
		"battle":
			path = String(router.SCENES[&"battle"])
			router.set_args({"mode": "wild", "zone": &"ruta3_prueba"})
		"overworld":
			path = String(router.SCENES[&"overworld"])
		_:
			if router.SCENES.has(StringName(kind)):
				path = String(router.SCENES[StringName(kind)])
	var n: Node = (load(path) as PackedScene).instantiate()
	if kind == "battle":
		n.message_delay = 0.2
	root.add_child(n)
	for i: int in 30:
		await process_frame
	if kind == "battle":
		await create_timer(4.0).timeout
	root.get_texture().get_image().save_png(out)
	print("guardado ", out)
	quit()
