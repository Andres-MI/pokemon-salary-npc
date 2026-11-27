class_name Sight
extends RefCounted
## Linea de vision de los entrenadores (puro).


## Entrenador que ve al jugador (el mas cercano) o {}. Devuelve {"trainer": Dictionary, "distance": int, "dir": Dir.D}.
## Cada entrenador: {"id", "at": [x, y], "facing": "left"|Dir.D, "sight": int}. Derrotado (flag) no ve.
static func spotter(grid: MapGrid, trainers: Array[Dictionary], player: Vector2i, world: WorldState) -> Dictionary:
	var best: Dictionary = {}
	for t: Dictionary in trainers:
		if world.has_flag(WorldState.defeated_flag(String(t.get("id", "")))):
			continue
		var d: int = distance_seen(grid, MapData.cell_of(t.get("at", [])), Dir.from_variant(t.get("facing", "down")),
			int(t.get("sight", 0)), player)
		if d > 0 and (best.is_empty() or d < int(best["distance"])):
			best = {"trainer": t, "distance": d, "dir": Dir.from_variant(t.get("facing", "down"))}
	return best


## Casillas hasta el objetivo si `from` lo ve mirando a `facing` con alcance `sight`; 0 si no lo ve.
## Bloquean los solidos y los otros ocupantes entre ambos.
static func distance_seen(grid: MapGrid, from: Vector2i, facing: Dir.D, sight: int, target: Vector2i) -> int:
	var v: Vector2i = Dir.vec(facing)
	for i: int in range(1, sight + 1):
		var c: Vector2i = from + v * i
		if c == target:
			return i
		if grid.map.is_solid(c) or grid.occupant(c) != &"":
			return 0
	return 0
