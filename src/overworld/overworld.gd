class_name OverworldScene
extends Node2D
## Escena del overworld: construye el mapa desde GameState.world, mueve al jugador por casillas,
## resuelve warps y encuentros. No guarda estado propio: todo lo persistente vive en WorldState.

signal map_loaded(map_id: StringName)
## Resultados de StepResolver que gestiona el bloque de contenido (SCRIPT, TRAINER).
signal step_resolved(result: Dictionary)


const VIEW := Vector2(256, 192)  # lo que se ve con zoom 2 sobre 512x384
const PLAYER_ID: StringName = &"player"

var cfg: Dictionary = {}
var legend: Dictionary = {}
var map: MapData
var grid: MapGrid
var player: Actor
var controller: PlayerController
var camera: Camera2D
var map_root: Node2D
var actors: Node2D
var ui: CanvasLayer
var fade: ColorRect
var dialogue: DialogueBox
var pause: PauseMenu
var touch: TouchControls
var runner: CutsceneRunner
var day_tint: DayTint
var npc_actors: Dictionary = {}  # id -> Actor
var trainer_actors: Dictionary = {}  # id -> Actor
var item_nodes: Dictionary = {}  # id -> ItemMarker
var rng := RandomNumberGenerator.new()
var menu_queued: bool = false
var transitioning: bool = false
var grace: bool = true  # sin encuentro en la primera casilla tras un warp o un combate
var fade_enabled: bool = true
var navigate_on_encounter: bool = true
var _notice: StringName = &""  # franja recien empezada: aviso breve cuando haya control
var _sleeping: bool = false
var mc_id: String = ""  # id ("mc:<visita>") del Elegido/MC presente en este mapa, "" si no hay
var gym_dirty: bool = false  # el gimnasio cambio (mejoras, ayudantes, tipo) desde la pausa: recargar el interior al cerrarla
var gym_show_all: bool = false  # recien abierta la jornada: todos los retadores que llegaron esperan en la sala


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color.BLACK)
	rng.randomize()
	cfg = DataDB.balance(&"overworld")
	legend = MapData.load_legend()
	SceneRouter.take_args()
	map_root = Node2D.new()
	map_root.name = "Map"
	add_child(map_root)
	actors = Node2D.new()
	actors.name = "Actors"
	actors.z_index = 1
	actors.y_sort_enabled = true  # los sprites altos se solapan bien: el de abajo tapa al de arriba
	add_child(actors)
	ui = CanvasLayer.new()
	ui.name = "UI"
	add_child(ui)
	dialogue = DialogueBox.new()
	dialogue.name = "Dialogue"
	ui.add_child(dialogue)
	pause = PauseMenu.new()
	pause.name = "PauseMenu"
	pause.dialogue = dialogue
	pause.closed.connect(_on_pause_closed)
	ui.add_child(pause)
	fade = ColorRect.new()
	fade.color = Color.BLACK
	fade.modulate.a = 0.0
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(fade)
	touch = TouchControls.new()
	touch.name = "TouchControls"
	add_child(touch)
	runner = CutsceneRunner.new()
	runner.name = "CutsceneRunner"
	runner.scene = self
	add_child(runner)
	day_tint = DayTint.new()
	day_tint.name = "DayTint"
	add_child(day_tint)
	GameState.slot_changed.connect(_on_slot_changed)
	GameState.gym_changed.connect(_on_gym_changed)
	_make_player()
	var w: WorldState = GameState.world
	load_map(w.map_id, w.cell, w.facing as Dir.D)
	_resume.call_deferred()


func _make_player() -> void:
	player = Actor.new()
	player.name = "Player"
	actors.add_child(player)
	player.setup(PLAYER_ID, player_sprite_path(), Vector2i.ZERO, Dir.D.DOWN, cfg)
	camera = Camera2D.new()
	camera.zoom = Vector2(2, 2)
	camera.position = Vector2(Actor.TILE / 2.0, Actor.TILE / 2.0)  # centro de la casilla (offset ignora los limites)
	camera.position_smoothing_enabled = false
	player.add_child(camera)
	controller = PlayerController.new()
	controller.name = "PlayerController"
	add_child(controller)
	player.step_finished.connect(_on_step_finished)


## Sprite del jugador segun su clase y genero (classes.json -> sprite.m/f).
func player_sprite_path() -> String:
	var pl: PlayerState = GameState.player
	var fallback: String = ""
	for c: Dictionary in DataDB.classes():
		var sp: Dictionary = c.get("sprite", {})
		if fallback == "":
			fallback = String(sp.get("m", ""))
		if StringName(c["id"]) == pl.class_id and sp.has(String(pl.gender)):
			return CharFrames.sprite_path(String(sp[String(pl.gender)]))
	return CharFrames.sprite_path(fallback)


## (Re)construye el mapa y coloca al jugador. Quita lo anterior.
func load_map(map_id: StringName, cell: Vector2i, facing: Dir.D) -> void:
	for c: Node in map_root.get_children():
		map_root.remove_child(c)
		c.queue_free()
	for c: Node in actors.get_children():
		if c != player:
			actors.remove_child(c)
			c.queue_free()
	npc_actors.clear()
	trainer_actors.clear()
	item_nodes.clear()
	mc_id = ""
	gym_dirty = false
	map = MapData.load_map(map_id, GameState.gym_map_patches(map_id))
	if not map.errors.is_empty():
		push_error("mapa %s: %s" % [map_id, "; ".join(map.errors)])
	MapBuilder.build(map, legend, map_root)
	grid = MapGrid.new(map)
	grid.place(PLAYER_ID, cell)
	_block_signs()
	_block_locks()
	if not map.gym_spots.is_empty():  # interior del gimnasio: ayudantes y cola de la jornada
		map.npcs.append_array(GymScript.map_npcs(DataDB.data, GameState.player, map,
			GameState.current_gym_day() if GameState.player.gym.open else null, gym_show_all))
	_spawn_npcs()
	_spawn_trainers_and_items()
	_refresh_mc()
	player.teleport(cell, facing)
	controller.setup(player, grid, cfg)
	controller.allow_run = map.outdoor
	var w: WorldState = GameState.world
	w.map_id = map_id
	w.cell = cell
	w.facing = facing
	_setup_camera()
	day_tint.apply(GameState.calendar_cfg(), GameState.player.calendar.slot_id(GameState.calendar_cfg()), map.outdoor, true)
	grace = true
	map_loaded.emit(map_id)


## Limites de camara = tamano del mapa; si el mapa es menor que la vista, se centra (limites = vista).
func _setup_camera() -> void:
	var px := Vector2(map.size * Actor.TILE)
	var lim := Rect2(Vector2.ZERO, px)
	for axis: int in 2:
		if px[axis] < VIEW[axis]:
			lim.position[axis] = (px[axis] - VIEW[axis]) / 2.0
			lim.size[axis] = VIEW[axis]
	camera.limit_left = floori(lim.position.x)
	camera.limit_top = floori(lim.position.y)
	camera.limit_right = ceili(lim.end.x)
	camera.limit_bottom = ceili(lim.end.y)
	camera.reset_smoothing()
	camera.force_update_scroll()


func _on_step_finished(cell: Vector2i) -> void:
	var w: WorldState = GameState.world
	w.cell = cell
	w.facing = player.facing
	w.steps += 1
	if runner.running:
		return  # paso de una cutscene: sin warps ni encuentros
	var was_grace: bool = grace
	grace = false
	var party_ok: bool = GameState.player.has_able_pokemon()
	var res: Dictionary = StepResolver.resolve(map, grid, w, cell, cfg, rng, player.running, was_grace or not party_ok,
			GameState.player.calendar.slot_id(GameState.calendar_cfg()))
	match int(res["kind"]):
		StepResolver.Kind.WARP:
			controller.locked = true
			GameState.advance_time(&"warp")  # puertas y bordes cuentan; los warps de script no
			warp_to(res["warp"])
		StepResolver.Kind.ENCOUNTER:
			controller.locked = true
			start_wild_battle(StringName(res["zone"]), StringName(res.get("slot", "")))
		StepResolver.Kind.SCRIPT:
			step_resolved.emit(res)
			run_script(String(res["script"]))
		StepResolver.Kind.TRAINER:
			step_resolved.emit(res)
			run_trainer(res["trainer"], int(res["distance"]) - 1, true)
		_:
			if _mc_seen():
				return
			if menu_queued:
				menu_queued = false
				open_pause()
			else:
				controller.continue_chain()


## Warp {to, to_at, facing}: fundido, cambia de mapa y vuelve a dar control.
func warp_to(warp: Dictionary) -> void:
	transitioning = true
	controller.locked = true
	menu_queued = false
	var to: StringName = StringName(warp["to"])
	var at: Vector2i = MapData.cell_of(warp.get("to_at", []))
	var f: Dir.D = Dir.from_variant(warp.get("facing", "down"))
	var t: float = float(cfg.get("fade_s", 0.2)) if fade_enabled else 0.0
	if t > 0.0:
		await _fade(1.0, t)
	load_map(to, at, f)
	if t > 0.0:
		await _fade(0.0, t)
	transitioning = false
	_refresh_lock()
	if not runner.running:
		_idle_checks()


func _fade(target: float, seconds: float) -> void:
	var tw: Tween = create_tween()
	tw.tween_property(fade, "modulate:a", target, seconds)
	await tw.finished


func start_wild_battle(zone: StringName, slot_id: StringName = &"") -> void:
	if not navigate_on_encounter:
		return
	SceneRouter.goto(&"battle", {"mode": "wild", "zone": zone, "slot": slot_id, "return_to": &"overworld"})


# ---------------------------------------------------------------- tiempo: franjas, sueno, candados

func _on_slot_changed(slot_id: StringName) -> void:
	day_tint.apply(GameState.calendar_cfg(), slot_id, map.outdoor, false)
	if not _sleeping:
		_notice = slot_id


## Tras volver el control: sueno forzado > aviso de franja > entrenadores a la vista.
func _idle_checks() -> void:
	if busy():
		return
	_refresh_mc()
	if GameState.player.calendar.forced_sleep_due(GameState.calendar_cfg()):
		_notice = &""
		run_cmds([{"cmd": "sleep", "forced": true}])
		return
	var id: String = "dlg_franja_" + String(_notice)
	if _notice != &"" and DataDB.data.world_text().has(id):
		_notice = &""
		run_cmds([{"cmd": "say", "text": id}])
		return
	_notice = &""
	if not _mc_seen():
		_check_sight()


## Dormir: fundido, GameState.sleep(), despiertas en casa con el resumen del dia. Devuelve el resumen.
func do_sleep() -> Dictionary:
	_sleeping = true
	transitioning = true
	controller.locked = true
	var t: float = float(cfg.get("fade_s", 0.2)) if fade_enabled else 0.0
	if t > 0.0:
		await _fade(1.0, t)
	var summary: Dictionary = GameState.sleep()
	var home: Dictionary = GameState.home_spot()
	load_map(home["map"], home["cell"], home["facing"])
	var ds := DaySummary.new()
	ui.add_child(ds)
	ui.move_child(ds, fade.get_index())  # por debajo del fundido a negro, por encima del resto
	_set_touch(false)
	await ds.show_summary(summary)
	if is_instance_valid(ds):
		ds.queue_free()
	_set_touch(true)
	if t > 0.0:
		await _fade(0.0, t)
	transitioning = false
	_sleeping = false
	_refresh_lock()
	return summary


## Ocupa con `lock:<i>` la casilla de cada warp cerrado (if_flag sin cumplir): no se pisa, A dice locked_text.
func _block_locks() -> void:
	for i: int in map.warps.size():
		var id := StringName("%s%d" % [Interaction.LOCK_PREFIX, i])
		var at: Vector2i = MapData.cell_of(map.warps[i].get("at", []))
		if not MapData.warp_open(map.warps[i], GameState.world):
			if grid.occupant(at) == &"":
				grid.place(id, at)
		elif grid.has(id):
			grid.remove(id)


# ---------------------------------------------------------------- entidades del mapa

func _npc_visible(e: Dictionary) -> bool:
	var w: WorldState = GameState.world
	var hide_flag: String = String(e.get("hide_if_flag", ""))
	if hide_flag != "" and w.has_flag(hide_flag):
		return false
	var show_flag: String = String(e.get("show_if_flag", ""))
	return show_flag == "" or w.has_flag(show_flag)


func _make_actor(id: String, sprite: String, at: Vector2i, facing: Dir.D) -> Actor:
	var a := Actor.new()
	a.name = id
	actors.add_child(a)
	a.setup(StringName(id), CharFrames.sprite_path(sprite), at, facing, cfg)
	grid.place(StringName(id), at)
	return a


func _spawn_npcs() -> void:
	for e: Dictionary in map.npcs:
		if _npc_visible(e):
			var id: String = String(e["id"])
			npc_actors[id] = _make_actor(id, String(e.get("sprite", "")), MapData.cell_of(e["at"]), Dir.from_variant(e.get("facing", "down")))


func _spawn_trainers_and_items() -> void:
	for e: Dictionary in map.trainers:
		var id: String = String(e["id"])
		trainer_actors[id] = _make_actor(id, String(e.get("sprite", "")), MapData.cell_of(e["at"]), Dir.from_variant(e.get("facing", "down")))
	for e: Dictionary in map.items:
		if GameState.world.has_flag(WorldState.item_flag(String(map.id), String(e["id"]))):
			continue
		var m := ItemMarker.new()
		m.item_type = String(DataDB.item(StringName(e.get("item", ""))).get("type", ""))
		m.position = Vector2(MapData.cell_of(e["at"]) * Actor.TILE)
		map_root.add_child(m)
		item_nodes[String(e["id"])] = m
		grid.place(StringName(Interaction.ITEM_PREFIX + String(e["id"])), MapData.cell_of(e["at"]))


## Los carteles no se pisan.
func _block_signs() -> void:
	for i: int in map.signs.size():
		var at: Vector2i = MapData.cell_of(map.signs[i]["at"])
		if grid.occupant(at) == &"":
			grid.place(StringName("sign:%d" % i), at)


## Vuelve a crear los NPC (tras un cambio de flags que los muestra u oculta).
func refresh_npcs() -> void:
	for id: Variant in npc_actors:
		var a: Actor = npc_actors[id]
		grid.remove(a.actor_id)
		a.queue_free()
	npc_actors.clear()
	_spawn_npcs()


func _npc_signature() -> String:
	var ids: Array[String] = []
	for e: Dictionary in map.npcs:
		if _npc_visible(e):
			ids.append(String(e["id"]))
	return ",".join(ids)


func npc_entry(id: String) -> Dictionary:
	for e: Dictionary in map.npcs:
		if String(e["id"]) == id:
			return e
	return {}


func trainer_entry(id: String) -> Dictionary:
	for e: Dictionary in map.trainers:
		if String(e["id"]) == id:
			return e
	return {}


func actor_of(id: StringName) -> Actor:
	if id == PLAYER_ID:
		return player
	if npc_actors.has(String(id)):
		return npc_actors[String(id)]
	if trainer_actors.has(String(id)):
		return trainer_actors[String(id)]
	return null


func hide_actor(id: StringName) -> void:
	var a: Actor = actor_of(id)
	if a == null or a == player:
		return
	grid.remove(a.actor_id)
	npc_actors.erase(String(id))
	trainer_actors.erase(String(id))
	a.queue_free()


func face_actor(id: StringName, d: Dir.D) -> void:
	var a: Actor = actor_of(id)
	if a != null:
		a.face(d)


## Gira a `id` hacia el jugador (eje dominante).
func face_towards_player(id: StringName) -> void:
	var a: Actor = actor_of(id)
	if a == null or a == player:
		return
	var d: Vector2i = player.cell - a.cell
	if d == Vector2i.ZERO:
		return
	var v: Vector2i = Vector2i(signi(d.x), 0) if absi(d.x) > absi(d.y) else Vector2i(0, signi(d.y))
	a.face(Dir.from_vec(v))


## Camina una cadena "UULL" respetando la colision y esperando cada casilla.
func walk_actor(id: StringName, path: String) -> void:
	var a: Actor = actor_of(id)
	if a == null:
		return
	for ch: String in path.to_upper():
		var d: Dir.D = Dir.from_letter(ch)
		a.face(d)
		if not grid.move(a.actor_id, a.cell + Dir.vec(d)):
			break
		a.step(d, false)
		await a.step_finished


## Signo "!" sobre el personaje durante 0,5 s.
func show_alert(id: StringName) -> void:
	var a: Actor = actor_of(id)
	if a == null:
		return
	var l := Label.new()
	l.text = "!"
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color(1, 0.25, 0.2))
	l.add_theme_color_override("font_outline_color", Color.WHITE)
	l.add_theme_constant_override("outline_size", 4)
	l.position = Vector2(5, -16)
	a.add_child(l)
	await get_tree().create_timer(0.5 if fade_enabled else 0.0).timeout
	l.queue_free()


func set_respawn_here() -> void:
	var at: Vector2i = map.respawn_at if map.respawn_at.x > -9000 else player.cell
	GameState.world.respawn = {"map": String(map.id), "cell": [at.x, at.y]}


func start_trainer_battle(trainer_id: StringName) -> void:
	if navigate_on_encounter:
		SceneRouter.goto(&"team_picker", {"trainer_id": trainer_id, "return_to": &"overworld"})


func start_mc_battle(visit: StringName) -> void:
	if navigate_on_encounter:
		SceneRouter.goto(&"team_picker", {"mc_visit": visit, "return_to": &"overworld"})


# ---------------------------------------------------------------- Elegido / MC de la agenda

func _mc_spot() -> Dictionary:
	return DataDB.data.elegidos_schedule().get("visits", {}).get("ruta3", {}).get("spot", {})


## Entrada de entrenador de una visita (resuelta o no) en el mapa de la agenda; {} si no hay.
func _mc_entry_for(visit_id: String) -> Dictionary:
	var app: Dictionary = GameState.mc_app_of(StringName(visit_id))
	if app.is_empty():
		return {}
	return McScript.entry(GameState.player.mc, app, _mc_spot(), DataDB.data)


## Quien debe estar ahora en este mapa segun la agenda (dia y franja actuales): entrada o {}.
func _mc_wanted() -> Dictionary:
	if String(_mc_spot().get("map", "")) != String(map.id):
		return {}
	var app: Dictionary = GameState.mc_appearance(&"ruta3")
	return {} if app.is_empty() else McScript.entry(GameState.player.mc, app, _mc_spot(), DataDB.data)


## Pone o quita al Elegido/MC para que el mapa coincida con la agenda (al cargar el mapa y al volver el control).
func _refresh_mc() -> void:
	var want: Dictionary = _mc_wanted()
	if String(want.get("id", "")) == mc_id:
		return
	_remove_mc()
	if not want.is_empty():
		_add_mc(want, false)


func _remove_mc() -> void:
	if mc_id == "":
		return
	hide_actor(StringName(mc_id))
	for i: int in range(map.trainers.size() - 1, -1, -1):
		if String(map.trainers[i].get("id", "")) == mc_id:
			map.trainers.remove_at(i)
	mc_id = ""


## Crea al MC. `near_player`: al reanudar tras el combate se coloca pegado al jugador, del lado del puesto.
func _add_mc(e: Dictionary, near_player: bool) -> void:
	if e.is_empty():
		return
	var at: Vector2i = MapData.cell_of(e["at"])
	if near_player:
		var c: Vector2i = McScript.resume_cell(at, player.cell)
		at = c if grid.can_enter(c) else at
	if grid.occupant(at) != &"" or map.is_solid(at):
		return
	var shown: Dictionary = e.duplicate()
	shown["at"] = [at.x, at.y]
	map.trainers.append(shown)
	mc_id = String(e["id"])
	trainer_actors[mc_id] = _make_actor(mc_id, String(e.get("sprite", "")), at, Dir.from_variant(e.get("facing", "down")))


## El MC de este mapa ve al jugador a `trigger_dist` casillas: lanza el reto. true si empezo.
func _mc_seen() -> bool:
	if busy() or mc_id == "" or not trainer_actors.has(mc_id) or not GameState.mc_challengeable():
		return false
	var e: Dictionary = trainer_entry(mc_id)
	var a: Actor = trainer_actors[mc_id]
	var r: Dictionary = McScript.spot_check(a.cell, int(e.get("trigger_dist", 3)), player.cell)
	if r.is_empty():
		return false
	run_mc(e, int(r["steps"]), String(r["dir"]), true)
	return true


func run_mc(entry: Dictionary, steps: int, dir: String, alert: bool) -> void:
	var cmds: Array = McScript.build(entry, maxi(0, steps), dir, alert)
	var v: Dictionary = McScript.vars_for(entry.get("app", {}), DataDB.data)
	run_cmds(cmds, {"script": String(entry["id"]), "steps": maxi(0, steps), "alert": alert, "vars": v})


## Tablon Pokenews (pestanas Actual / Historial).
func open_mc_board() -> void:
	if Dialogs.auto_mode:
		return  # tests: sin pantalla que cerrar
	var o := McBoard.new()
	o.open(self)
	_set_touch(false)
	await o.closed
	_set_touch(true)


func open_shop(shop_id: StringName) -> void:
	var m := ShopMenu.new()
	ui.add_child(m)
	ui.move_child(m, dialogue.get_index())
	_set_touch(false)
	await m.run(shop_id)
	_set_touch(true)


func _set_touch(show_it: bool) -> void:
	touch.visible = show_it and TouchControls.should_show()


# ---------------------------------------------------------------- interaccion y scripts

func busy() -> bool:
	return transitioning or runner.running or pause.is_open


func _refresh_lock() -> void:
	controller.locked = busy()


func _unhandled_input(event: InputEvent) -> void:
	if busy():
		return
	if event.is_action_pressed(&"menu"):
		if player.moving:
			menu_queued = true
		else:
			open_pause()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"a") and not player.moving:
		interact()
		get_viewport().set_input_as_handled()


func open_pause() -> void:
	if busy():
		return
	pause.open()
	_set_touch(false)
	_refresh_lock()


func _on_pause_closed() -> void:
	_set_touch(true)
	_refresh_lock()
	if gym_dirty and not map.gym_spots.is_empty() and not busy():
		reload_map()


func _on_gym_changed() -> void:
	if pause != null and pause.is_open:
		gym_dirty = true


## A: actua sobre lo que hay delante (cartel, NPC, entrenador, objeto, NPC tras un mostrador).
func interact() -> void:
	if busy() or player.moving:
		return
	var r: Dictionary = Interaction.resolve(map, grid, player.cell, player.facing)
	match String(r["kind"]):
		"sign":
			var sg: Dictionary = r["sign"]
			if String(sg.get("script", "")) != "":
				run_script(String(sg["script"]))
			else:
				run_cmds([{"cmd": "say", "text": String(sg.get("text", ""))}])
		"occupant":
			var id: String = String(r["id"])
			if id.begins_with(Interaction.LOCK_PREFIX):
				var w: Dictionary = map.warps[int(id.trim_prefix(Interaction.LOCK_PREFIX))]
				run_cmds([{"cmd": "say", "text": String(w.get("locked_text", ""))}])
			elif id.begins_with(Interaction.ITEM_PREFIX):
				collect_item(id.trim_prefix(Interaction.ITEM_PREFIX))
			elif npc_actors.has(id):
				var e: Dictionary = npc_entry(id)
				face_towards_player(StringName(id))
				if String(e.get("script", "")) != "":
					run_script(String(e["script"]), id)
				else:
					run_cmds([{"cmd": "say", "text": String(e.get("talk", "")), "who": id}])
			elif trainer_actors.has(id):
				var t: Dictionary = trainer_entry(id)
				face_towards_player(StringName(id))
				if McScript.is_mc_id(id):
					if GameState.mc_challengeable():
						run_mc(t, 0, Dir.name_of(Dir.opposite(player.facing)), false)
					else:
						run_cmds([{"cmd": "say", "text": String(t.get("after", "")), "who": id}])
				elif GameState.world.has_flag(WorldState.defeated_flag(id)):
					run_cmds([{"cmd": "say", "text": String(t.get("after", "")), "who": id}])
				else:
					run_trainer(t, 0, false)


func collect_item(id: String) -> void:
	for e: Dictionary in map.items:
		if String(e["id"]) != id:
			continue
		var item_id: StringName = StringName(e.get("item", ""))
		GameState.add_item(item_id, int(e.get("qty", 1)))
		GameState.world.set_flag(WorldState.item_flag(String(map.id), id))
		grid.remove(StringName(Interaction.ITEM_PREFIX + id))
		if item_nodes.has(id):
			(item_nodes[id] as Node).queue_free()
			item_nodes.erase(id)
		var name: String = String(DataDB.item(item_id).get("name_es", String(item_id)))
		run_cmds([{"cmd": "say", "text": "dlg_objeto_encontrado"}], {"vars": {"item": name}})
		return


func run_script(script_name: String, who: String = "") -> void:
	if script_name.begins_with(ExamNpcScript.PREFIX):
		run_cmds(exam_cmds(who, false), {"script": script_name})
		return
	if GymScript.is_gym(script_name):
		run_cmds(gym_cmds(script_name), {"script": script_name})
		return
	run_cmds(map.scripts.get(script_name, []), {"script": script_name})


## Cutscene del NPC de los turnos de examen. En el primer intento sortea el turno (si esta abierto);
## al reanudar tras un combate reutiliza GameState.shift y regenera exactamente la misma lista.
func exam_cmds(who: String, resuming: bool) -> Array:
	var cfg_exam: Dictionary = DataDB.data.exam()
	var avail: Dictionary = {"open": true, "reason": ""} if resuming else GameState.shift_availability(StringName(cfg_exam.get("shift_id", "")))
	var shift: ExamShift = null
	if bool(avail["open"]):
		shift = GameState.shift if resuming else GameState.begin_shift(rng)
	return ExamNpcScript.build(avail, cfg_exam, shift, who)


## Aspirante sentado frente a la mesa (sprite del sorteo; el Elegido lleva el suyo).
func show_aspirant(sprite: String) -> void:
	clear_aspirant()
	var room: Dictionary = DataDB.data.exam().get("room", {})
	var at: Vector2i = MapData.cell_of(room.get("aspirant_at", []))
	if map.in_bounds(at):
		npc_actors["aspirante"] = _make_actor("aspirante", sprite, at, Dir.from_variant(room.get("aspirant_facing", "up")))


func clear_aspirant() -> void:
	hide_actor(&"aspirante")


## Pantalla de preguntas del aspirante n: devuelve las marcas del jugador.
func open_exam_quiz(shift: ExamShift, n: int, aspirant_name: String) -> Array[bool]:
	var o := ExamOverlay.new()
	ui.add_child(o)
	ui.move_child(o, dialogue.get_index())
	_set_touch(false)
	var verdicts: Array[bool] = await o.run_quiz(shift, n, aspirant_name)
	_set_touch(true)
	if is_instance_valid(o):
		o.queue_free()
	return verdicts


func open_receipt(breakdown: Dictionary) -> void:
	var o := ExamOverlay.new()
	ui.add_child(o)
	ui.move_child(o, dialogue.get_index())
	_set_touch(false)
	await o.show_receipt(breakdown)
	_set_touch(true)
	if is_instance_valid(o):
		o.queue_free()


func run_trainer(entry: Dictionary, steps: int, alert: bool) -> void:
	var cmds: Array = TrainerScript.build(entry, maxi(0, steps), alert)
	run_cmds(cmds, {"script": "trainer:" + String(entry["id"]), "steps": maxi(0, steps), "alert": alert})


## Ejecuta una cutscene bloqueando el control. Al acabar re-crea los NPC si cambio su visibilidad.
func run_cmds(cmds: Array, meta: Dictionary = {}, start: int = 0) -> void:
	if runner.running:
		return
	var sig: String = _npc_signature()
	runner.running = true
	_refresh_lock()
	await runner.run(cmds, start, meta)
	if runner.left_scene:
		return
	if _npc_signature() != sig:
		refresh_npcs()
	_block_locks()
	_refresh_lock()
	if menu_queued:
		menu_queued = false
		open_pause()
	else:
		_idle_checks()


## Entrenador sin derrotar que ya ve al jugador (al cargar el mapa o tras una cutscene).
func _check_sight() -> void:
	if busy():
		return
	var seen: Dictionary = Sight.spotter(grid, map.trainers, player.cell, GameState.world)
	if not seen.is_empty():
		run_trainer(seen["trainer"], int(seen["distance"]) - 1, true)


## Al entrar en la escena: aplica el resultado de un combate, reanuda la cutscene pendiente y,
## si se perdio, vuelve al ultimo Centro curado.
func _resume() -> void:
	var w: WorldState = GameState.world
	var lb: Dictionary = w.last_battle
	var pend: Dictionary = w.pending
	var lost: bool = bool(lb.get("lost", false))
	var rental: bool = bool(lb.get("rental", false)) or bool(lb.get("gym", false))  # alquiler y gimnasio: sin derrota ni regreso al Centro
	if not lb.is_empty() and not pend.is_empty():
		var cmd: Dictionary = pend.get("cmd", {})
		if not cmd.is_empty() and String(cmd.get("kind", "")) != "gym":
			GameState.apply_overworld_result(cmd, bool(lb.get("won", false)))
	if not pend.is_empty() and String(pend.get("map", "")) == String(map.id):
		w.pending = {}
		var meta: Dictionary = {"script": pend.get("script", ""), "steps": pend.get("steps", 0), "alert": pend.get("alert", true)}
		if McScript.is_mc_id(String(pend.get("script", ""))):
			var me: Dictionary = _mc_entry_for(McScript.visit_of(String(pend["script"])))
			_add_mc(me, true)
			meta["vars"] = McScript.vars_for(me.get("app", {}), DataDB.data)
		var cmds: Array = _pending_cmds(pend)
		var resume_at: int = 0 if String(pend.get("script", "")) == GymScript.DAY else int(pend.get("index", 0))  # la jornada se regenera entera
		await run_cmds(cmds, meta, resume_at)
		if runner.left_scene:  # otro combate seguido (cola del lider): su `pending` ya esta puesto
			return
	w.pending = {}
	w.last_battle = {}
	if not rental and (lost or not GameState.player.has_able_pokemon()):
		await defeat_respawn()
	elif map.scripts.has("orphan") and GameState.shift == null:
		await run_cmds(map.scripts["orphan"], {"script": "orphan"})  # recargaste dentro de la sala: no hay turno vivo
	else:
		_idle_checks()


func _pending_cmds(pend: Dictionary) -> Array:
	var script_name: String = String(pend.get("script", ""))
	if script_name == GymScript.DAY:
		var d: GymDay = GameState.current_gym_day()
		return [] if d == null else GymScript.day(DataDB.data, GameState.player, d, int(pend.get("cmd", {}).get("n", -1)))
	if script_name.begins_with("trainer:"):
		var e: Dictionary = trainer_entry(script_name.trim_prefix("trainer:"))
		return TrainerScript.build(e, int(pend.get("steps", 0)), bool(pend.get("alert", true)))
	if script_name.begins_with(ExamNpcScript.PREFIX):
		return exam_cmds("", true)
	if McScript.is_mc_id(script_name):
		var e: Dictionary = _mc_entry_for(McScript.visit_of(script_name))
		return McScript.build(e, int(pend.get("steps", 0)), "down", bool(pend.get("alert", true))) if not e.is_empty() else []
	return map.scripts.get(script_name, [])


## Derrota: despiertas en el ultimo Centro (o la casa) con el equipo curado y sin cobrar (la multa ya se aplico).
func defeat_respawn() -> void:
	GameState.heal_party_free()
	var t: Dictionary = OverworldRules.respawn_target(GameState.world, cfg)
	var at: Vector2i = t["cell"]
	await warp_to({"to": t["map"], "to_at": [at.x, at.y], "facing": "up"})


func _process(delta: float) -> void:
	touch.visible = TouchControls.visible_for(busy(), dialogue.active)
	GameState.world.play_time_s += delta
	if not busy():
		_look_around(delta)


var _look_t: float = 2.0


## NPC con behavior "look_around": giran de vez en cuando.
func _look_around(delta: float) -> void:
	_look_t -= delta
	if _look_t > 0.0:
		return
	_look_t = rng.randf_range(1.5, 4.0)
	for e: Dictionary in map.npcs:
		if String(e.get("behavior", "")) == "look_around" and npc_actors.has(String(e["id"])):
			var a: Actor = npc_actors[String(e["id"])]
			if not a.moving and rng.randf() < 0.6:
				a.face(rng.randi_range(0, 3) as Dir.D)


# ---------------------------------------------------------------- gimnasio

## Comandos de un script "gym:*" (mostrador, cartel exterior, ayudantes).
func gym_cmds(script_name: String) -> Array:
	var p: PlayerState = GameState.player
	if script_name == GymScript.DESK:
		return GymScript.desk(p)
	if script_name == GymScript.SIGN:
		return GymScript.sign_cmds(p)
	if script_name.begins_with("gym:helper:"):
		return GymScript.helper_cmds(p, int(script_name.trim_prefix("gym:helper:")))
	return []


## Un retador/ayudante visible esta en `npcs`; los que se van se quitan tambien de ahi (el mapa se vuelve a crear solo).
func _drop_npc_entry(id: String) -> void:
	for i: int in range(map.npcs.size() - 1, -1, -1):
		if String(map.npcs[i].get("id", "")) == id:
			map.npcs.remove_at(i)


## Retador `n` de la cola del lider: sale de la sala de espera (o de la puerta) y camina hasta la arena.
func gym_show(n: int, instant: bool = false) -> void:
	var d: GymDay = GameState.current_gym_day()
	if d == null or n < 0 or n >= d.leader_queue.size():
		return
	gym_clear_shown()
	var e: Dictionary = d.leader_queue[n]
	var from: Vector2i = map.spot("door")
	var wait_id: String = GymScript.WAIT_ID % String(e["id"])
	if npc_actors.has(wait_id):
		from = (npc_actors[wait_id] as Actor).cell
		hide_actor(StringName(wait_id))
		_drop_npc_entry(wait_id)
	if not grid.can_enter(from):
		from = map.spot("door")
	var a: Actor = _make_actor(GymScript.SHOWN_ID, String(e.get("sprite", "")), from, Dir.D.UP)
	npc_actors[GymScript.SHOWN_ID] = a
	var duel: Vector2i = map.spot("challenger")
	var path: String = grid.path_letters(from, duel)
	if path != "" and fade_enabled and not instant:
		await walk_actor(GymScript.SHOWN_ID, path)
	elif path != "":
		grid.move(a.actor_id, duel)
		a.teleport(duel, Dir.D.UP)
	a.face(Dir.D.UP)
	face_actor(PLAYER_ID, Dir.D.DOWN)


## El retador de la arena se marcha por la puerta.
func gym_leave() -> void:
	var a: Actor = actor_of(GymScript.SHOWN_ID)
	if a == null:
		return
	var path: String = grid.path_letters(a.cell, map.spot("door"))
	if path != "" and fade_enabled:
		await walk_actor(GymScript.SHOWN_ID, path)
	gym_clear_shown()


func gym_clear_shown() -> void:
	hide_actor(GymScript.SHOWN_ID)


## Quita retadores (sala de espera y arena) al cerrar la jornada.
func gym_clear_actors() -> void:
	gym_show_all = false
	gym_clear_shown()
	for id: Variant in npc_actors.keys():
		if String(id).begins_with("gch:"):
			hide_actor(StringName(id))
			_drop_npc_entry(String(id))


func start_gym_battle(n: int) -> void:
	if navigate_on_encounter:
		SceneRouter.goto(&"battle", {"mode": "gym", "n": n, "return_to": &"overworld"})


## Vuelve a crear el mapa donde estas (fundido): cambios visuales tras comprar mejoras o cambiar el tipo.
func reload_map() -> void:
	await warp_to({"to": String(map.id), "to_at": [player.cell.x, player.cell.y], "facing": Dir.name_of(player.facing)})


## Registro del gimnasio (tipo, equipo, nombre). true si se firmo.
func open_gym_found() -> bool:
	if Dialogs.auto_mode:
		return GameState.player.gym.open
	var o := GymFound.new()
	ui.add_child(o)
	ui.move_child(o, dialogue.get_index())
	_set_touch(false)
	o.open_screen()
	var ok: bool = await o.finished
	_set_touch(true)
	if is_instance_valid(o):
		o.queue_free()
	return ok


## Gestion del gimnasio. {open: bool, purchased: [ids], hired: [...], fired: [...], type_changed: bool}.
func open_gym_menu(tab: int = 0) -> Dictionary:
	if Dialogs.auto_mode:
		return {"open": GymMenu.auto_open}
	var o := GymMenu.new()
	ui.add_child(o)
	ui.move_child(o, dialogue.get_index())
	_set_touch(false)
	o.open_screen(tab)
	var res: Dictionary = await o.finished
	_set_touch(true)
	if is_instance_valid(o):
		o.queue_free()
	return res


## Resumen de ayudantes: una linea por combate simulado. Los retadores resueltos por ayudantes se van.
func open_gym_summary(d: GymDay) -> void:
	if d == null:
		return
	if not Dialogs.auto_mode:
		var o := GymReport.new()
		ui.add_child(o)
		ui.move_child(o, dialogue.get_index())
		_set_touch(false)
		o.show_summary(d)
		await o.finished
		_set_touch(true)
		if is_instance_valid(o):
			o.queue_free()
	var keep: Array[String] = []
	for e: Dictionary in d.leader_queue:
		keep.append(String(e["id"]))
	for ch: Dictionary in d.arrivals:
		if not keep.has(String(ch["id"])):
			var id: String = GymScript.WAIT_ID % String(ch["id"])
			hide_actor(StringName(id))
			_drop_npc_entry(id)
	gym_show_all = false


## Informe de la jornada (ingresos, rep, resultados).
func open_gym_report(report: Dictionary) -> void:
	if Dialogs.auto_mode:
		return
	var o := GymReport.new()
	ui.add_child(o)
	ui.move_child(o, dialogue.get_index())
	_set_touch(false)
	o.show_report(report)
	await o.finished
	_set_touch(true)
	if is_instance_valid(o):
		o.queue_free()
