extends GutTest
## MapPatch (puro): "_" conserva, "." vacia, orden de parches, capas nuevas, carteles y NPC, copia profunda.

func _map() -> Dictionary:
	return {"id": "m", "battle_bg": "cave", "layers": {"ground": ["abc", "def"], "over": ["...", "..."]},
		"signs": [{"at": [0, 0], "text": "a"}, {"at": [2, 1], "text": "b"}], "npcs": []}


func _apply(patches: Array[Dictionary]) -> Dictionary:
	return MapPatch.apply(_map(), patches)


func test_keep_char_preserves_cells() -> void:
	var r: Dictionary = _apply([{"layers": {"ground": {"at": [0, 0], "rows": ["_X_", "Y__"]}}}])
	assert_eq(r["layers"]["ground"], ["aXc", "Yef"])


func test_later_patch_wins_on_overlap() -> void:
	var r: Dictionary = _apply([{"layers": {"ground": {"at": [0, 0], "rows": ["XX"]}}}, {"layers": {"ground": {"at": [1, 0], "rows": ["Y"]}}}])
	assert_eq(r["layers"]["ground"][0], "XYc")


func test_offset_rect_and_out_of_range_is_ignored() -> void:
	var r: Dictionary = _apply([{"layers": {"ground": {"at": [2, 1], "rows": ["ZZ", "ZZ"]}}}])
	assert_eq(r["layers"]["ground"], ["abc", "deZ"])


func test_new_layer_is_created_empty() -> void:
	var r: Dictionary = _apply([{"layers": {"deco": {"at": [1, 1], "rows": ["Q"]}}}])
	assert_eq(r["layers"]["deco"], ["...", ".Q."])


func test_list_of_rects_in_one_layer() -> void:
	var r: Dictionary = _apply([{"layers": {"over": [{"at": [0, 0], "rows": ["A"]}, {"at": [2, 1], "rows": ["B"]}]}}])
	assert_eq(r["layers"]["over"], ["A..", "..B"])


func test_signs_npcs_and_battle_bg() -> void:
	var r: Dictionary = _apply([{"signs_remove": [[0, 0]], "signs_add": [{"at": [1, 0], "text": "c"}],
		"npcs_add": [{"id": "n", "at": [1, 1]}], "battle_bg": "indoor"}])
	assert_eq(r["signs"].size(), 2)
	assert_eq(r["signs"][0]["text"], "b")
	assert_eq(r["signs"][1]["text"], "c")
	assert_eq(r["npcs"][0]["id"], "n")
	assert_eq(r["battle_bg"], "indoor")


func test_does_not_mutate_the_original() -> void:
	var orig: Dictionary = _map()
	MapPatch.apply(orig, [{"layers": {"ground": {"at": [0, 0], "rows": ["XXX"]}}, "signs_remove": [[0, 0]]}])
	assert_eq(orig["layers"]["ground"][0], "abc")
	assert_eq(orig["signs"].size(), 2)


func test_no_patches_is_a_plain_copy() -> void:
	assert_eq(_apply([]), _map())


func test_resolve_by_family() -> void:
	var entry: Dictionary = {"by_family": {"x": {"battle_bg": "a"}, "y": {"battle_bg": "b"}}}
	assert_eq(MapPatch.resolve(entry, "y")["battle_bg"], "b")
	assert_eq(MapPatch.resolve(entry, "zzz"), {})
	assert_eq(MapPatch.resolve({"battle_bg": "c"}, "x")["battle_bg"], "c")


func test_map_data_applies_patches_and_exposes_spots() -> void:
	var base: MapData = MapData.load_map(&"almazara")
	var patched: MapData = MapData.load_map(&"almazara", [{"layers": {"ground": {"at": [1, 2], "rows": ["_"]}}, "battle_bg": "indoor"}])
	assert_eq(base.errors.size(), 0)
	assert_eq(patched.battle_bg, "indoor")
	assert_eq(patched.char_at(&"ground", Vector2i(1, 2)), base.char_at(&"ground", Vector2i(1, 2)), "'_' conserva")
	assert_eq(base.spots("helpers").size(), 3)
	assert_ne(base.spot("leader"), Vector2i(-9999, -9999))
