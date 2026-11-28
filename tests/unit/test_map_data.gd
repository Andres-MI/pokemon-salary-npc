extends GutTest
## MapData: parseo, solidos (incluidos sellos), puerta transitable, hierba alta, errores.


func test_parses_size_and_no_errors() -> void:
	var m: MapData = MapFixtures.map()
	assert_eq(m.errors.size(), 0, str(m.errors))
	assert_eq(m.size, Vector2i(10, 6))


func test_stamp_covers_all_its_cells_as_solid_except_open() -> void:
	var m: MapData = MapFixtures.map()
	assert_true(m.is_solid(Vector2i(0, 0)))
	assert_true(m.is_solid(Vector2i(1, 1)), "casilla cubierta por el arbol 2x2")
	assert_false(m.is_solid(Vector2i(2, 0)))
	assert_true(m.is_solid(Vector2i(3, 3)))
	assert_true(m.is_solid(Vector2i(6, 5)))
	assert_false(m.is_solid(Vector2i(4, 5)), "la puerta del sello es transitable")


func test_outside_is_solid_and_water_blocks() -> void:
	var m: MapData = MapFixtures.map()
	assert_true(m.is_solid(Vector2i(-1, 0)))
	assert_true(m.is_solid(Vector2i(10, 0)))
	assert_true(m.is_solid(Vector2i(8, 3)))


func test_tall_grass_and_tile_at() -> void:
	var m: MapData = MapFixtures.map()
	assert_true(m.is_tall_grass(Vector2i(2, 1)))
	assert_false(m.is_tall_grass(Vector2i(3, 1)))
	assert_true(bool(m.tile_at(&"ground", Vector2i(2, 1)).get("tall_grass", false)))
	assert_eq(m.tile_at(&"ground", Vector2i(0, 0)), MapFixtures.LEGEND["chars"][","], "vacio = fill")
	assert_eq(m.tile_at(&"over", Vector2i(5, 5)), {}, "casilla cubierta por un sello: sin entrada propia")


func test_warps_signs_triggers() -> void:
	var m: MapData = MapFixtures.map()
	assert_eq(String(m.warp_at(Vector2i(4, 5)).get("to")), "otro")
	assert_true(m.warp_at(Vector2i(0, 5)).is_empty())
	assert_eq(String(m.sign_at(Vector2i(8, 0)).get("text")), "cartel")
	assert_eq(m.triggers_at(Vector2i(7, 2)).size(), 1)
	assert_eq(m.triggers_at(Vector2i(8, 2)).size(), 0)


func test_errors_uneven_rows_unknown_char_bad_warp() -> void:
	var m: MapData = MapData.parse({"id": "x", "fill": ",", "layers": {"ground": ["...", ".."]}}, MapFixtures.LEGEND)
	assert_gt(m.errors.size(), 0)
	m = MapData.parse({"id": "x", "fill": ",", "layers": {"ground": ["?.."]}}, MapFixtures.LEGEND)
	assert_gt(m.errors.size(), 0, "caracter sin leyenda")
	m = MapFixtures.map({"warps": [{"at": [99, 0], "to": "a", "to_at": [0, 0]}]})
	assert_gt(m.errors.size(), 0, "warp fuera")
	m = MapFixtures.map({"warps": [{"at": [0, 0], "to": "a", "to_at": [0, 0]}]})
	assert_gt(m.errors.size(), 0, "warp en solido")
	m = MapData.parse({"id": "x", "layers": {}}, MapFixtures.LEGEND)
	assert_gt(m.errors.size(), 0, "sin ground")


func test_stamp_out_of_map_is_error() -> void:
	var m: MapData = MapData.parse({"id": "x", "fill": ",", "layers": {"ground": ["..."], "over": ["..T"]}}, MapFixtures.LEGEND)
	assert_gt(m.errors.size(), 0)


func test_warp_open_by_flag() -> void:
	var w := WorldState.new()
	assert_true(MapData.warp_open({"at": [1, 1]}, w))
	assert_false(MapData.warp_open({"if_flag": "f", "locked_text": "x"}, w))
	w.set_flag("f")
	assert_true(MapData.warp_open({"if_flag": "f"}, w))
