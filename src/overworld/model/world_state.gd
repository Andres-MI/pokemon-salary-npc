class_name WorldState
extends RefCounted
## Estado persistente del mundo (puro, serializable): donde esta el jugador y que ha pasado.

var map_id: StringName = &""
var cell: Vector2i = Vector2i.ZERO
var facing: int = Dir.D.DOWN
var flags: Dictionary = {}  # String -> true
var respawn: Dictionary = {}  # {"map": String, "cell": [x, y]} ultimo Centro
var steps: int = 0
var play_time_s: float = 0.0
var pending: Dictionary = {}  # {"map", "script", "index", ...} cutscene a reanudar (no se guarda)
var last_battle: Dictionary = {}  # {"won", "lost", "wild"} resultado del ultimo combate (no se guarda)


func has_flag(f: String) -> bool:
	return flags.has(f)


func set_flag(f: String) -> void:
	flags[f] = true


static func defeated_flag(trainer_id: String) -> String:
	return "defeated:" + trainer_id


static func item_flag(map_id_value: String, item_id: String) -> String:
	return "item:%s:%s" % [map_id_value, item_id]


func to_dict() -> Dictionary:
	return {"map_id": String(map_id), "cell": [cell.x, cell.y], "facing": facing, "flags": flags.duplicate(),
		"respawn": respawn.duplicate(true), "steps": steps, "play_time_s": play_time_s}


static func from_dict(d: Dictionary) -> WorldState:
	var w := WorldState.new()
	w.map_id = StringName(d.get("map_id", ""))
	var c: Array = d.get("cell", [0, 0])
	w.cell = Vector2i(int(c[0]), int(c[1])) if c.size() >= 2 else Vector2i.ZERO
	w.facing = clampi(int(d.get("facing", Dir.D.DOWN)), 0, 3)
	for k: Variant in d.get("flags", {}):
		w.flags[String(k)] = true
	w.respawn = (d.get("respawn", {}) as Dictionary).duplicate(true)
	w.steps = int(d.get("steps", 0))
	w.play_time_s = float(d.get("play_time_s", 0.0))
	return w
