class_name MapGrid
extends RefCounted
## Colision + ocupacion de un mapa (puro). Las celdas sirven a MapData.is_solid y a los actores.

var map: MapData
var _occupants: Dictionary = {}  # Vector2i -> StringName
var _cells: Dictionary = {}  # StringName -> Vector2i


func _init(map_value: MapData) -> void:
	map = map_value


## Dentro del mapa, no solida y sin ocupante.
func can_enter(cell: Vector2i) -> bool:
	return map.in_bounds(cell) and not map.is_solid(cell) and not _occupants.has(cell)


func occupant(cell: Vector2i) -> StringName:
	return _occupants.get(cell, &"")


func cell_of(id: StringName) -> Vector2i:
	return _cells.get(id, Vector2i(-9999, -9999))


func has(id: StringName) -> bool:
	return _cells.has(id)


## Coloca (o recoloca) un actor sin comprobar colision.
func place(id: StringName, cell: Vector2i) -> void:
	remove(id)
	_occupants[cell] = id
	_cells[id] = cell


## Mueve un actor reservando el destino de inmediato. false si no se puede entrar.
func move(id: StringName, to: Vector2i) -> bool:
	if not can_enter(to):
		return false
	place(id, to)
	return true


func remove(id: StringName) -> void:
	if _cells.has(id):
		var c: Vector2i = _cells[id]
		if _occupants.get(c, &"") == id:
			_occupants.erase(c)
		_cells.erase(id)


## Camino mas corto (BFS) de `from` a `to` por casillas libres, como cadena de letras "DULR" para Actor/walk_actor.
## "" si ya esta o no hay camino.
func path_letters(from: Vector2i, to: Vector2i) -> String:
	if from == to:
		return ""
	var prev: Dictionary = {from: from}
	var queue: Array[Vector2i] = [from]
	var head: int = 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		for i: int in 4:
			var n: Vector2i = c + Dir.vec(i as Dir.D)
			if prev.has(n) or not can_enter(n):
				continue
			prev[n] = c
			if n == to:
				var out: String = ""
				var k: Vector2i = n
				while k != from:
					out = Dir.letter(Dir.from_vec(k - (prev[k] as Vector2i))) + out
					k = prev[k]
				return out
			queue.append(n)
	return ""
