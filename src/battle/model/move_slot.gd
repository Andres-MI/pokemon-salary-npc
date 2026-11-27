class_name MoveSlot
extends RefCounted
## Movimiento conocido con sus PP.

var id: StringName = &""
var pp: int = 0
var max_pp: int = 0


static func create(move_id: StringName, max_pp_value: int) -> MoveSlot:
	var s := MoveSlot.new()
	s.id = move_id
	s.max_pp = max_pp_value
	s.pp = max_pp_value
	return s


func to_dict() -> Dictionary:
	return {"id": String(id), "pp": pp, "max_pp": max_pp}


static func from_dict(d: Dictionary) -> MoveSlot:
	var s := MoveSlot.new()
	s.id = StringName(d.get("id", ""))
	s.pp = int(d.get("pp", 0))
	s.max_pp = int(d.get("max_pp", 0))
	return s
