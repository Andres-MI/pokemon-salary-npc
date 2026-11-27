extends GutTest
## Sight: alcance, bloqueo, espalda, derrotado.

var grid: MapGrid
var world := WorldState.new()


func before_each() -> void:
	grid = MapGrid.new(MapFixtures.map())
	world = WorldState.new()


func _tr(at: Array, facing: String, sight: int, id: String = "t1") -> Dictionary:
	return {"id": id, "at": at, "facing": facing, "sight": sight}


func test_sees_up_to_sight() -> void:
	var t: Array[Dictionary] = [_tr([2, 2], "right", 4)]
	assert_eq(Sight.spotter(grid, t, Vector2i(6, 2), world)["distance"], 4)
	assert_true(Sight.spotter(grid, t, Vector2i(7, 2), world).is_empty(), "fuera de alcance")


func test_does_not_see_behind_or_sideways() -> void:
	var t: Array[Dictionary] = [_tr([5, 2], "right", 4)]
	assert_true(Sight.spotter(grid, t, Vector2i(3, 2), world).is_empty())
	assert_true(Sight.spotter(grid, t, Vector2i(5, 4), world).is_empty())


func test_solid_blocks_sight() -> void:
	var blocked: Array[Dictionary] = [_tr([2, 3], "right", 9)]  # la casa ocupa x 3..6 en y 3
	assert_true(Sight.spotter(grid, blocked, Vector2i(9, 3), world).is_empty())
	var open: Array[Dictionary] = [_tr([2, 2], "right", 9)]
	assert_eq(Sight.spotter(grid, open, Vector2i(9, 2), world)["distance"], 7, "misma fila sin obstaculos")


func test_occupant_blocks_sight() -> void:
	var t: Array[Dictionary] = [_tr([1, 2], "right", 5)]
	grid.place(&"npc", Vector2i(3, 2))
	assert_true(Sight.spotter(grid, t, Vector2i(5, 2), world).is_empty())


func test_defeated_does_not_see() -> void:
	var t: Array[Dictionary] = [_tr([2, 2], "right", 4)]
	world.set_flag(WorldState.defeated_flag("t1"))
	assert_true(Sight.spotter(grid, t, Vector2i(4, 2), world).is_empty())


func test_nearest_first() -> void:
	var t: Array[Dictionary] = [_tr([5, 2], "left", 5, "b"), _tr([2, 0], "down", 5, "a")]
	var s: Dictionary = Sight.spotter(grid, t, Vector2i(2, 2), world)
	assert_eq(String(s["trainer"]["id"]), "a", "a ve a 2 casillas, b a 3")
	assert_eq(s["distance"], 2)
