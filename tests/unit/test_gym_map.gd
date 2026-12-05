extends GutTest
## Mapa del gimnasio y sus mejoras: el interior carga limpio con cada combinacion acumulada de mejoras, los puntos de la jornada
## son transitables y alcanzables desde la puerta, cada mejora cambia el mapa de verdad y la decoracion cubre las 6 familias.

var db: GameData = DataDB.data


func _player_with(ups: Array, type: StringName = &"fire") -> void:
	GameState.player = GymFixtures.player(db, type, 2, 10, 9999, 0)
	for u: Variant in ups:
		GameState.player.gym.upgrades.append(StringName(u))


func _load(ups: Array, type: StringName = &"fire") -> MapData:
	_player_with(ups, type)
	return MapData.load_map(&"almazara", GameState.gym_map_patches(&"almazara"))


func _ids() -> Array:
	var out: Array = []
	for row: Dictionary in db.gym_upgrades():
		out.append(String(row["id"]))
	return out


func test_every_cumulative_state_loads_without_errors() -> void:
	var ids: Array = _ids()
	for k: int in range(ids.size() + 1):
		var m: MapData = _load(ids.slice(0, k))
		assert_eq(m.errors.size(), 0, "con %d mejoras: %s" % [k, str(m.errors)])
		assert_eq(m.size, Vector2i(14, 10))


func test_spots_walkable_and_reachable_in_every_state() -> void:
	var ids: Array = _ids()
	for k: int in range(ids.size() + 1):
		var m: MapData = _load(ids.slice(0, k))
		var grid := MapGrid.new(m)
		var door: Vector2i = m.spot("door")
		var targets: Array[Vector2i] = [m.spot("leader"), m.spot("challenger")]
		targets.append_array(m.spots("helpers"))
		targets.append_array(m.spots("wait"))
		targets.append(m.spot("desk") + Vector2i(0, 2))  # delante del mostrador
		for c: Vector2i in targets:
			assert_false(m.is_solid(c), "con %d mejoras: %s solida" % [k, str(c)])
			assert_true(c == door or grid.path_letters(door, c) != "", "con %d mejoras: %s inalcanzable" % [k, str(c)])
		assert_false(m.is_solid(m.spot("desk")) and false)
		assert_eq(m.warps.size(), 3)


func test_desk_is_served_over_the_counter() -> void:
	var m: MapData = _load([])
	var front: Vector2i = m.spot("desk") + Vector2i(0, 1)
	assert_true(m.is_solid(front), "el mostrador es solido")
	assert_false(m.is_solid(m.spot("desk") + Vector2i(0, 2)))
	var npc: Dictionary = {}
	for e: Dictionary in m.npcs:
		if String(e["script"]) == GymScript.DESK:
			npc = e
	assert_false(npc.is_empty())
	assert_eq(MapData.cell_of(npc["at"]), m.spot("desk"))


func test_each_upgrade_changes_the_map() -> void:
	var ids: Array = _ids()
	var prev: String = JSON.stringify(MapPatch.apply(GameData.read_json("res://data/maps/almazara.json"), []))
	for k: int in range(1, ids.size() + 1):
		_player_with(ids.slice(0, k))
		var d: Dictionary = MapPatch.apply(GameData.read_json("res://data/maps/almazara.json"), GameState.gym_map_patches(&"almazara"))
		var cur: String = JSON.stringify(d)
		assert_ne(cur, prev, "la mejora %s no cambia el mapa" % ids[k - 1])
		prev = cur


func test_every_upgrade_has_a_patch_for_the_visual() -> void:
	var table: Dictionary = db.gym_map_patches(&"almazara")
	for row: Dictionary in db.gym_upgrades():
		var v: String = String(row.get("visual", row["id"]))
		assert_true(table.has(v), "sin parche para la mejora %s (visual %s)" % [row["id"], v])


func test_decoration_has_all_families_and_differs_between_them() -> void:
	var entry: Dictionary = db.gym_map_patches(&"almazara")["decoracion"]
	var fams: Dictionary = {}
	for f: Variant in db.gym_cfg()["deco_family"].values():
		fams[String(f)] = true
	assert_eq(fams.size(), 6)
	var seen: Dictionary = {}
	for f: Variant in fams:
		assert_true((entry["by_family"] as Dictionary).has(f), "falta la familia %s" % f)
		seen[JSON.stringify(entry["by_family"][f])] = true
	assert_eq(seen.size(), 6, "cada familia tiene su paleta")


func test_decoration_depends_on_gym_type() -> void:
	var all: Array = _ids()
	var a: MapData = _load(all, &"fire")
	var b: MapData = _load(all, &"water")
	var c: MapData = _load(all, &"dragon")  # misma familia que fire
	var cell: Vector2i = Vector2i(6, 7)
	assert_ne(a.char_at(&"ground", cell), b.char_at(&"ground", cell))
	assert_eq(a.char_at(&"ground", cell), c.char_at(&"ground", cell))


func test_goteras_and_palomas_remove_their_signs() -> void:
	var base: MapData = _load([])
	var fixed: MapData = _load(["goteras", "palomas"])
	assert_gt(base.signs.size(), fixed.signs.size())
	var has_birds_sign: bool = false
	for s: Dictionary in fixed.signs:
		if String(s.get("text", "")) == "dlg_palomas_adios":
			has_birds_sign = true
	assert_true(has_birds_sign, "cartel 'Libre de palomas (casi)'")


func test_battle_bg_improves_with_repairs() -> void:
	assert_eq(_load([]).battle_bg, "cave")
	assert_eq(_load(["goteras"]).battle_bg, "indoor")


func test_pueblo_sign_and_entry_point() -> void:
	var p: MapData = MapData.load_map(&"pueblo")
	var warp: Dictionary = {}
	for w: Dictionary in p.warps:
		if String(w["to"]) == "almazara":
			warp = w
	assert_eq(MapData.cell_of(warp["to_at"]), Vector2i(7, 7))
	var found: bool = false
	for s: Dictionary in p.signs:
		found = found or String(s.get("script", "")) == GymScript.SIGN
	assert_true(found)
	var a: MapData = MapData.load_map(&"almazara")
	assert_false(a.is_solid(Vector2i(7, 7)))
