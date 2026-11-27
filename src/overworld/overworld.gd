class_name OverworldScene
extends Node2D
## Escena del overworld: construye el mapa desde GameState.world, mueve al jugador por casillas,
## resuelve warps y encuentros. No guarda estado propio: todo lo persistente vive en WorldState.

signal map_loaded(map_id: StringName)
## Resultados de StepResolver que gestiona el bloque de contenido (SCRIPT, TRAINER).
signal step_resolved(result: Dictionary)

const CHAR_ROOT := "res://assets/third_party/ninja_adventure/characters/"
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
var rng := RandomNumberGenerator.new()
var transitioning: bool = false
var grace: bool = true  # sin encuentro en la primera casilla tras un warp o un combate
var fade_enabled: bool = true
var navigate_on_encounter: bool = true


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
	add_child(actors)
	ui = CanvasLayer.new()
	ui.name = "UI"
	add_child(ui)
	fade = ColorRect.new()
	fade.color = Color.BLACK
	fade.modulate.a = 0.0
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(fade)
	_make_player()
	var w: WorldState = GameState.world
	_respawn_if_defeated(w)
	load_map(w.map_id, w.cell, w.facing as Dir.D)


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
			return CHAR_ROOT + String(sp[String(pl.gender)]) + ".png"
	return CHAR_ROOT + fallback + ".png"


## (Re)construye el mapa y coloca al jugador. Quita lo anterior.
func load_map(map_id: StringName, cell: Vector2i, facing: Dir.D) -> void:
	for c: Node in map_root.get_children():
		map_root.remove_child(c)
		c.queue_free()
	map = MapData.load_map(map_id)
	if not map.errors.is_empty():
		push_error("mapa %s: %s" % [map_id, "; ".join(map.errors)])
	MapBuilder.build(map, legend, map_root)
	grid = MapGrid.new(map)
	grid.place(PLAYER_ID, cell)
	player.teleport(cell, facing)
	controller.setup(player, grid, cfg)
	controller.allow_run = map.outdoor
	var w: WorldState = GameState.world
	w.map_id = map_id
	w.cell = cell
	w.facing = facing
	_setup_camera()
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
	var was_grace: bool = grace
	grace = false
	var party_ok: bool = GameState.player.has_able_pokemon()
	var res: Dictionary = StepResolver.resolve(map, grid, w, cell, cfg, rng, player.running, was_grace or not party_ok)
	match int(res["kind"]):
		StepResolver.Kind.WARP:
			controller.locked = true
			warp_to(res["warp"])
		StepResolver.Kind.ENCOUNTER:
			controller.locked = true
			start_wild_battle(StringName(res["zone"]))
		StepResolver.Kind.NONE:
			controller.continue_chain()
		_:
			step_resolved.emit(res)


## Warp {to, to_at, facing}: fundido, cambia de mapa y vuelve a dar control.
func warp_to(warp: Dictionary) -> void:
	transitioning = true
	controller.locked = true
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
	controller.locked = false


func _fade(target: float, seconds: float) -> void:
	var tw: Tween = create_tween()
	tw.tween_property(fade, "modulate:a", target, seconds)
	await tw.finished


func start_wild_battle(zone: StringName) -> void:
	if not navigate_on_encounter:
		return
	SceneRouter.goto(&"battle", {"mode": "wild", "zone": zone, "return_to": &"overworld"})


## Tras perder un combate (sin Pokemon aptos) vuelve al ultimo Centro o, si no hay, al inicio, curado.
func _respawn_if_defeated(w: WorldState) -> void:
	if GameState.player.has_able_pokemon():
		return
	var st: Dictionary = w.respawn if not w.respawn.is_empty() else cfg.get("start", {})
	var c: Array = st.get("cell", [0, 0])
	w.map_id = StringName(st.get("map", w.map_id))
	w.cell = Vector2i(int(c[0]), int(c[1]))
	GameState.heal_party_free()


func _process(delta: float) -> void:
	GameState.world.play_time_s += delta
