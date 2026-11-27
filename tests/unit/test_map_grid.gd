extends GutTest
## MapGrid: bordes, solidos, ocupacion y puerta transitable.

var grid: MapGrid


func before_each() -> void:
	grid = MapGrid.new(MapFixtures.map())


func test_borders_and_solids_block() -> void:
	assert_false(grid.can_enter(Vector2i(-1, 2)))
	assert_false(grid.can_enter(Vector2i(10, 2)))
	assert_false(grid.can_enter(Vector2i(0, 0)))
	assert_false(grid.can_enter(Vector2i(8, 3)))
	assert_true(grid.can_enter(Vector2i(4, 2)))


func test_door_cell_is_enterable() -> void:
	assert_true(grid.can_enter(Vector2i(4, 5)))


func test_occupancy_blocks_and_move_reserves_destination() -> void:
	grid.place(&"a", Vector2i(2, 2))
	assert_false(grid.can_enter(Vector2i(2, 2)))
	assert_eq(grid.occupant(Vector2i(2, 2)), &"a")
	assert_true(grid.move(&"a", Vector2i(3, 2)))
	assert_true(grid.can_enter(Vector2i(2, 2)), "la casilla vieja queda libre")
	assert_eq(grid.occupant(Vector2i(3, 2)), &"a")
	grid.place(&"b", Vector2i(4, 2))
	assert_false(grid.move(&"a", Vector2i(4, 2)))
	assert_eq(grid.cell_of(&"a"), Vector2i(3, 2))
	grid.remove(&"a")
	assert_true(grid.can_enter(Vector2i(3, 2)))
	assert_false(grid.has(&"a"))
