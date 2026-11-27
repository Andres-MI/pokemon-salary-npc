extends GutTest
## Todos los data/maps reales: cargan sin errores, warps validos y simetricos, sprites existentes.

const CHAR_ROOT := "res://assets/third_party/ninja_adventure/characters/"
const TS_ROOT := "res://assets/third_party/ninja_adventure/tilesets/"


func test_legend_entries_point_inside_their_png() -> void:
	var legend: Dictionary = MapData.load_legend()
	for c: String in legend["chars"]:
		var e: Dictionary = legend["chars"][c]
		if not e.has("ts"):
			continue
		assert_true(legend["tilesets"].has(e["ts"]), "tileset de '%s'" % c)
		var tex: Texture2D = load(TS_ROOT + String(legend["tilesets"][e["ts"]])) as Texture2D
		var sz: Array = e.get("size", [1, 1])
		var end := Vector2i((int(e["atlas"][0]) + int(sz[0])) * 16, (int(e["atlas"][1]) + int(sz[1])) * 16)
		assert_true(end.x <= tex.get_width() and end.y <= tex.get_height(), "atlas de '%s' dentro del PNG" % c)
		if e.has("under"):
			assert_true(legend["chars"].has(e["under"]), "under de '%s'" % c)


func test_start_map_exists_and_spawn_is_walkable() -> void:
	var st: Dictionary = DataDB.balance(&"overworld")["start"]
	var m: MapData = MapData.load_map(StringName(st["map"]))
	assert_eq(m.errors.size(), 0, str(m.errors))
	assert_false(m.is_solid(Vector2i(int(st["cell"][0]), int(st["cell"][1]))))


func test_all_maps_load_and_warps_are_valid_and_symmetric() -> void:
	var ids: Array[String] = MapData.map_ids()
	assert_gt(ids.size(), 0)
	for id: String in ids:
		var m: MapData = MapData.load_map(StringName(id))
		assert_eq(m.errors.size(), 0, "%s: %s" % [id, m.errors])
		assert_eq(String(m.id), id, "el id coincide con el fichero")
		if m.encounter_zone != &"":
			assert_false(DataDB.encounters(m.encounter_zone).is_empty(), "%s: zona de encuentros" % id)
		for w: Dictionary in m.warps:
			var to: String = String(w["to"])
			assert_true(MapData.map_exists(StringName(to)), "%s: warp a mapa inexistente %s" % [id, to])
			var dest: MapData = MapData.load_map(StringName(to))
			var at: Vector2i = MapData.cell_of(w["to_at"])
			assert_true(dest.in_bounds(at) and not dest.is_solid(at), "%s -> %s: casilla destino transitable" % [id, to])
			var back: bool = false
			for dw: Dictionary in dest.warps:
				if String(dw["to"]) == id:
					back = true
			assert_true(back, "%s -> %s: falta el regreso" % [id, to])
		for group: Array in [m.npcs, m.trainers, m.items]:
			for e: Dictionary in group:
				var at: Vector2i = MapData.cell_of(e["at"])
				assert_false(m.is_solid(at), "%s/%s: spawn en solido" % [id, e.get("id", "?")])
				if e.has("sprite"):
					assert_true(ResourceLoader.exists("%s%s.png" % [CHAR_ROOT, e["sprite"]]), "%s: sprite %s" % [id, e["sprite"]])


func test_all_classes_have_existing_sprites() -> void:
	for c: Dictionary in DataDB.classes():
		for g: String in ["m", "f"]:
			var n: String = String(c.get("sprite", {}).get(g, ""))
			assert_true(n != "" and ResourceLoader.exists("%s%s.png" % [CHAR_ROOT, n]), "%s %s" % [c["id"], g])
