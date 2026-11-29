extends GutTest
## MapGrid.path_letters: camino mas corto por casillas libres.

func _grid() -> MapGrid:
	return MapGrid.new(MapFixtures.map())


func test_straight_path() -> void:
	assert_eq(_grid().path_letters(Vector2i(3, 0), Vector2i(6, 0)), "RRR")


func test_same_cell_is_empty() -> void:
	assert_eq(_grid().path_letters(Vector2i(1, 1), Vector2i(1, 1)), "")


func test_goes_around_solid_and_occupied_cells() -> void:
	var g: MapGrid = _grid()
	g.place(&"x", Vector2i(4, 0))
	var p: String = g.path_letters(Vector2i(3, 0), Vector2i(5, 0))
	assert_ne(p, "")
	assert_gt(p.length(), 2)
	var c: Vector2i = Vector2i(3, 0)
	for ch: String in p:
		c += Dir.vec(Dir.from_letter(ch))
		assert_true(g.can_enter(c) or c == Vector2i(5, 0))


func test_no_path_returns_empty() -> void:
	var g: MapGrid = _grid()
	for c: Vector2i in [Vector2i(0, 1), Vector2i(1, 0)]:
		g.place(StringName("b%d_%d" % [c.x, c.y]), c)
	assert_eq(g.path_letters(Vector2i(0, 0), Vector2i(5, 5)), "")
