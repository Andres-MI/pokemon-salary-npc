class_name Interaction
extends RefCounted
## Que hay delante del jugador al pulsar A (puro): cartel, ocupante (NPC/entrenador/objeto) o un NPC
## tras un mostrador (casilla solida vacia y ocupante a 2 casillas).

const ITEM_PREFIX := "item:"
const LOCK_PREFIX := "lock:"  # warp cerrado (if_flag sin cumplir): se lee locked_text


## {"kind": "sign"|"occupant"|"none", "sign": Dictionary, "id": StringName, "cell": Vector2i}
static func resolve(map: MapData, grid: MapGrid, cell: Vector2i, facing: Dir.D) -> Dictionary:
	var v: Vector2i = Dir.vec(facing)
	var front: Vector2i = cell + v
	var sign_entry: Dictionary = map.sign_at(front)
	if not sign_entry.is_empty():
		return {"kind": "sign", "sign": sign_entry, "cell": front}
	var occ: StringName = grid.occupant(front)
	if occ != &"":
		return {"kind": "occupant", "id": occ, "cell": front}
	if map.is_solid(front):
		var far: Vector2i = front + v
		var occ2: StringName = grid.occupant(far)
		if occ2 != &"" and not String(occ2).begins_with(ITEM_PREFIX) and not String(occ2).begins_with(LOCK_PREFIX):
			return {"kind": "occupant", "id": occ2, "cell": far}
	return {"kind": "none"}
