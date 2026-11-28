extends SceneTree
## Capturas de la fase 4 (Elegidos/MC). Necesita render:
##   xvfb-run -a godot --path . -s tools/screenshot_fase4.gd -- <escenario> <salida.png>
## Escenarios: reto | combate | tv | tablon_actual | tablon_historial | pausa | resumen | ayuntamiento
## Prepara una partida nueva en el dia del ciclo adecuado y deja la escena unos segundos antes de capturar.

var gs: Node
var db: GameData


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_run.call_deferred(args[0], args[1])


func _day(cycle: int, cday: int, slot: int = 0) -> void:
	var sched: Dictionary = db.elegidos_schedule()
	gs.player.calendar.day_index = ElegidoSchedule.day_of(sched, cycle, cday)
	gs.player.calendar.slot = slot
	gs.player.calendar.points = 0


func _spot() -> Vector2i:
	var c: Array = db.elegidos_schedule()["visits"]["ruta3"]["spot"]["cell"]
	return Vector2i(int(c[0]), int(c[1]))


func _overworld(map_id: StringName, cell: Vector2i, facing: String = "up") -> Node:
	gs.world.map_id = map_id
	gs.world.cell = cell
	gs.world.facing = Dir.from_name(facing)
	var n: Node = (load(String(root.get_node("SceneRouter").SCENES[&"overworld"])) as PackedScene).instantiate()
	root.add_child(n)
	return n


func _wait(frames: int) -> void:
	for i: int in frames:
		await process_frame


func _run(kind: String, out: String) -> void:
	await process_frame
	gs = root.get_node("GameState")
	db = root.get_node("DataDB").data
	var cls: Dictionary = db.classes()[0]
	gs.new_game(StringName(cls["id"]), &"f", StringName(cls["starters"][0]))
	var router: Node = root.get_node("SceneRouter")
	TouchControls.force_visible = true  # controles forzados: comprobar que no tapan nada
	for p: PokemonInstance in gs.player.party:  # nivel suficiente para un reto creible
		p.level = 14
		p.hp = p.max_hp()
	var s: McState = gs.player.mc
	match kind:
		"reto":
			_day(0, 6)
			var n: Node = _overworld(&"ruta3", _spot() + Vector2i(0, 4))
			await _wait(20)
			n.controller.try_step(Dir.D.UP, false)
			await create_timer(3.2).timeout
		"combate":
			_day(0, 6)
			router.set_args({"mode": "mc", "visit": "c0:ruta3:6", "picked": [0]})
			var b: Node = (load(String(router.SCENES[&"battle"])) as PackedScene).instantiate()
			b.message_delay = 0.2
			root.add_child(b)
			await create_timer(4.0).timeout
		"tv":
			_day(0, 6)
			var n2: Node = _overworld(&"casa", Vector2i(6, 3))
			await _wait(20)
			n2.run_script("tv")
			await create_timer(1.5).timeout
		"tablon_actual", "tablon_historial":
			_day(1, 9)
			for d: int in range(1, gs.player.calendar.day_index + 1):
				McSimulation.on_new_day(s, db, d)
			s.results["c1:ruta3:2"] = "win"
			s.results["c1:ruta3:4"] = "loss"
			s.results["c1:ruta3:6"] = "missed"
			s.history[0]["results"] = {"c0:ruta3:2": "win", "c0:ruta3:4": "win", "c0:ruta3:6": "loss", "c0:ruta3:10": "missed"}
			var n3: Node = _overworld(&"centro", Vector2i(12, 2))
			await _wait(20)
			n3.run_script("pokenews_board")
			await _wait(20)
			if kind == "tablon_historial":
				for c: Node in n3.get_children():
					if c.has_method("_select"):  # el overlay del tablon
						c._select(1)
				await _wait(5)
		"pausa":
			_day(0, 6)
			var n4: Node = _overworld(&"pueblo", Vector2i(10, 10))
			await _wait(20)
			n4.open_pause()
			await _wait(10)
		"resumen":
			_day(0, 0)
			var n5: Node = _overworld(&"casa", Vector2i(4, 6))
			await _wait(20)
			var sm: Dictionary = gs.sleep()
			n5.transitioning = true  # como do_sleep: el overworld esta ocupado
			var ds: Control = load("res://src/ui/day_summary.gd").new()
			n5.ui.add_child(ds)
			ds.show_summary(sm)
			await _wait(15)
		"ayuntamiento":
			_day(0, 14)
			gs.debug_unlock_civil_service()
			var n6: Node = _overworld(&"ayuntamiento_sala", Vector2i(6, 8))
			await _wait(20)
			gs.begin_shift()
			n6.show_aspirant(String(gs.shift.aspirants[0]["sprite"]))
			await _wait(10)
	root.get_texture().get_image().save_png(out)
	print("guardado ", out)
	quit()
