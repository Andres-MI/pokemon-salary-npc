extends GutTest
## LegendEntry: formas de describir casillas en la leyenda (atlas, tile, tiles).


func test_from_index_uses_16_columns() -> void:
	assert_eq(LegendEntry.from_index(0), Vector2i(0, 0))
	assert_eq(LegendEntry.from_index(17), Vector2i(1, 1))
	assert_eq(LegendEntry.from_index(662), Vector2i(6, 41))


func test_atlas_entry_with_size() -> void:
	var e: Dictionary = {"ts": "a", "atlas": [3, 4], "size": [2, 2]}
	assert_true(LegendEntry.paints(e))
	assert_eq(LegendEntry.size_of(e), Vector2i(2, 2))
	assert_eq(LegendEntry.atlas_at(e, 1, 1), Vector2i(4, 5))


func test_single_tile_entry() -> void:
	var e: Dictionary = {"ts": "a", "tile": 33}
	assert_eq(LegendEntry.size_of(e), Vector2i.ONE)
	assert_eq(LegendEntry.atlas_at(e, 0, 0), Vector2i(1, 2))


func test_stamp_entry_with_arbitrary_tiles_and_holes() -> void:
	var e: Dictionary = {"ts": "a", "tiles": [[1, 40, 5], [-1, 17, 31]]}
	assert_eq(LegendEntry.size_of(e), Vector2i(3, 2))
	assert_eq(LegendEntry.atlas_at(e, 1, 0), Vector2i(8, 2))
	assert_eq(LegendEntry.atlas_at(e, 0, 1), Vector2i(-1, -1), "hueco")
	assert_eq(LegendEntry.atlas_at(e, 2, 1), Vector2i(15, 1))


func test_entry_without_sheet_does_not_paint() -> void:
	assert_false(LegendEntry.paints({"solid": true}))
	assert_false(LegendEntry.paints({"ts": "a"}))
