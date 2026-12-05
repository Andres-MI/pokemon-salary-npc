class_name PlayerController
extends Node
## Convierte la entrada (acciones move_*, run, b) en pasos del Actor del jugador.
## Reglas: pulsar una direccion distinta primero gira; solo avanza si se mantiene `turn_s`.
## Entrada mantenida en la direccion en que ya mira encadena casillas sin pausa.

signal bumped(d: Dir.D)

const ACTIONS: Array[StringName] = [&"move_down", &"move_up", &"move_left", &"move_right"]  # orden de Dir.D

var actor: Actor
var grid: MapGrid
var locked: bool = false
var allow_run: bool = true
var turn_s: float = 0.1

var _turn_wait: float = 0.0
var _order: Array[int] = []  # direcciones mantenidas, la ultima pulsada al final


func setup(actor_value: Actor, grid_value: MapGrid, cfg: Dictionary) -> void:
	actor = actor_value
	grid = grid_value
	turn_s = float(cfg.get("turn_s", turn_s))


func _process(delta: float) -> void:
	if actor == null:
		return
	for i: int in 4:
		var pressed: bool = Input.is_action_pressed(ACTIONS[i])
		if pressed and not _order.has(i):
			_order.append(i)
		elif not pressed:
			_order.erase(i)
	var run: bool = allow_run and (Input.is_action_pressed(&"run") or Input.is_action_pressed(&"b"))
	tick(_order.back() if not _order.is_empty() else -1, run, delta)


## Un paso de logica con la direccion mantenida (-1 = ninguna). Devuelve true si empieza una casilla.
func tick(dir: int, run: bool, delta: float, carry: float = 0.0) -> bool:
	if dir < 0:
		_turn_wait = 0.0
		return false
	if actor.moving or locked:
		return false
	var d: Dir.D = dir as Dir.D
	if d != actor.facing:
		actor.face(d)
		_turn_wait = turn_s
		return false
	if _turn_wait > 0.0:
		_turn_wait -= delta
		if _turn_wait > 0.0:
			return false
	return try_step(d, run and allow_run, carry)


## Avanza una casilla en `d` (mirando ya hacia `d`). false si hay un obstaculo o ya se mueve.
func try_step(d: Dir.D, run: bool, carry: float = 0.0) -> bool:
	if actor.moving or locked:
		return false
	actor.facing = d
	if not grid.move(actor.actor_id, actor.cell + Dir.vec(d)):
		actor.face(d)
		bumped.emit(d)
		return false
	actor.step(d, run, carry)
	return true


## Llamar desde step_finished (despues de resolver la casilla) para encadenar sin tirones.
func continue_chain() -> void:
	if _order.is_empty() or locked:
		return
	var run: bool = allow_run and (Input.is_action_pressed(&"run") or Input.is_action_pressed(&"b"))
	tick(_order.back(), run, 0.0, actor.leftover)
