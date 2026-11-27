class_name Actor
extends Node2D
## Personaje del mapa: se mueve por casillas de 16 px con interpolacion lineal y anima el sprite.
## No decide reglas: quien lo maneja comprueba la colision (MapGrid) antes de llamar a step().

signal step_finished(cell: Vector2i)
signal turned(d: Dir.D)

const TILE := 16

var actor_id: StringName = &""
var cell: Vector2i = Vector2i.ZERO
var facing: Dir.D = Dir.D.DOWN
var moving: bool = false
var running: bool = false
var leftover: float = 0.0  # tiempo sobrante del ultimo paso, para encadenar sin tirones
var walk_s: float = 0.25
var run_s: float = 0.125
var sprite: AnimatedSprite2D

var _from: Vector2 = Vector2.ZERO
var _to: Vector2 = Vector2.ZERO
var _t: float = 0.0
var _dur: float = 0.25
var _path: Array[Dir.D] = []


func setup(id: StringName, sprite_path: String, start_cell: Vector2i, start_facing: Dir.D, cfg: Dictionary = {}) -> void:
	actor_id = id
	walk_s = float(cfg.get("walk_s", walk_s))
	run_s = float(cfg.get("run_s", run_s))
	if sprite == null:
		sprite = AnimatedSprite2D.new()
		sprite.centered = false
		add_child(sprite)
	sprite.sprite_frames = CharFrames.build(sprite_path)
	sprite.position = sprite.sprite_frames.get_meta("offset", Vector2.ZERO) as Vector2  # pies en la casilla
	teleport(start_cell, start_facing)


func teleport(c: Vector2i, f: Dir.D) -> void:
	cell = c
	moving = false
	position = Vector2(c * TILE)
	face(f)


func face(d: Dir.D) -> void:
	var changed: bool = d != facing
	facing = d
	if not moving:
		_play("idle_")
	if changed:
		turned.emit(d)


## Inicia un paso hacia `d`. El destino ya debe estar validado y reservado. `carry` = tiempo sobrante.
func step(d: Dir.D, run: bool = false, carry: float = 0.0) -> void:
	facing = d
	running = run
	moving = true
	_from = Vector2(cell * TILE)
	_to = _from + Vector2(Dir.vec(d) * TILE)
	_dur = run_s if run else walk_s
	_t = 0.0
	_play("walk_")
	sprite.speed_scale = 1.5 if run else 1.0
	if carry > 0.0:
		_advance(carry)


## Camina una cadena de pasos "UULL" sin comprobar colision (cutscenes).
func walk_path(path: String) -> void:
	_path.clear()
	for ch: String in path.to_upper():
		match ch:
			"U":
				_path.append(Dir.D.UP)
			"D":
				_path.append(Dir.D.DOWN)
			"L":
				_path.append(Dir.D.LEFT)
			"R":
				_path.append(Dir.D.RIGHT)
	_next_path_step()


func _next_path_step() -> void:
	if _path.is_empty() or moving:
		return
	step(_path.pop_front(), false)


func _process(delta: float) -> void:
	if moving:
		_advance(delta)


func _advance(delta: float) -> void:
	_t += delta
	if _t < _dur:
		position = _from.lerp(_to, _t / _dur)
		return
	leftover = _t - _dur
	position = _to
	cell += Dir.vec(facing)
	moving = false
	_play("idle_")
	step_finished.emit(cell)
	if not _path.is_empty() and not moving:
		step(_path.pop_front(), false, leftover)


func _play(prefix: String) -> void:
	if sprite != null and sprite.sprite_frames != null:
		sprite.play(prefix + Dir.name_of(facing))
