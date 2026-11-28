extends GutTest
## Constructor de equipos MC: filtros, tamano, sin repetidos, tipos, relleno, determinismo.

var db: GameData = GameData.from_disk()


func _arch(id: String) -> Dictionary:
	return db.mc(StringName(id))


func _types_of(id: StringName) -> Array:
	return db.species(id).get("types", [])


func test_filters_match_ands_and_or() -> void:
	var sp: Dictionary = {"in_base_game": true, "bst": 400, "base_stats": {"spe": 90}, "types": ["fire"], "evolutions": []}
	assert_true(McTeamBuilder.matches(sp, {"min_spe": 85, "max_bst": 455}))
	assert_false(McTeamBuilder.matches(sp, {"min_spe": 95}))
	assert_false(McTeamBuilder.matches(sp, {"min_bst": 480}))
	assert_true(McTeamBuilder.matches(sp, {"types": ["water", "fire"]}))
	assert_false(McTeamBuilder.matches(sp, {"types": ["water"]}))
	assert_true(McTeamBuilder.matches(sp, {"final_only": true}))
	sp["evolutions"] = [{"to": "x"}]
	assert_false(McTeamBuilder.matches(sp, {"final_only": true}))
	sp["in_base_game"] = false
	assert_false(McTeamBuilder.matches(sp, {}))
	assert_true(McTeamBuilder.matches(sp, {"base_game": false}))


func test_candidates_stable_order_and_or() -> void:
	var a: Array[StringName] = McTeamBuilder.candidates(db, [{"types": ["grass"], "max_bst": 420}, {"types": ["fire"], "max_bst": 500}])
	var b: Array[StringName] = McTeamBuilder.candidates(db, [{"types": ["grass"], "max_bst": 420}, {"types": ["fire"], "max_bst": 500}])
	assert_eq(a, b)
	var names: Array[String] = []
	for id: StringName in a:
		names.append(String(id))
	var sorted: Array[String] = names.duplicate()
	sorted.sort()
	assert_eq(names, sorted)
	assert_gt(a.size(), McTeamBuilder.candidates(db, [{"types": ["fire"], "max_bst": 500}]).size())


func test_build_size_no_repeats_level_and_determinism() -> void:
	for id: String in db.mc_ids():
		for size: int in [1, 3, 4]:
			var specs: Array[Dictionary] = McTeamBuilder.build(db, _arch(id)["pool"], size, 17, TestFixtures.rng(3))
			assert_eq(specs.size(), size, id)
			var seen: Dictionary = {}
			for sp: Dictionary in specs:
				assert_false(seen.has(sp["species"]), "repetido en %s" % id)
				seen[sp["species"]] = true
				assert_eq(sp["level"], 17)
			assert_eq(specs, McTeamBuilder.build(db, _arch(id)["pool"], size, 17, TestFixtures.rng(3)), "determinista")


func test_every_slot_respects_its_filter() -> void:
	var pool: Dictionary = _arch("speedrunner")["pool"]
	var ok: Array[StringName] = McTeamBuilder.candidates(db, pool["filters"])
	for i: int in 20:
		for sp: Dictionary in McTeamBuilder.build(db, pool, 4, 10, TestFixtures.rng(i)):
			assert_true(ok.has(sp["species"]))


func test_slot_per_filter_gives_type_triangle() -> void:
	var pool: Dictionary = _arch("elegido")["pool"]
	for i: int in 20:
		var specs: Array[Dictionary] = McTeamBuilder.build(db, pool, 4, 10, TestFixtures.rng(i))
		assert_true(_types_of(specs[0]["species"]).has("grass"))
		assert_true(_types_of(specs[1]["species"]).has("fire"))
		assert_true(_types_of(specs[2]["species"]).has("water"))
		var t3: Array = _types_of(specs[3]["species"])
		assert_true(t3.has("normal") or t3.has("flying"))


func test_distinct_types_share_no_type() -> void:
	var pool: Dictionary = _arch("coleccionista")["pool"]
	assert_true(bool(pool["distinct_types"]))
	for i: int in 20:
		var used: Array = []
		for sp: Dictionary in McTeamBuilder.build(db, pool, 4, 10, TestFixtures.rng(i)):
			for t: Variant in _types_of(sp["species"]):
				assert_false(used.has(t), "tipo repetido")
				used.append(t)


func test_small_pool_is_filled_without_max_bst() -> void:
	var pool: Dictionary = {"filters": [{"max_bst": 300, "types": ["dragon"]}]}
	var n_strict: int = McTeamBuilder.candidates(db, pool["filters"]).size()
	var specs: Array[Dictionary] = McTeamBuilder.build(db, pool, n_strict + 2, 10, TestFixtures.rng(1))
	assert_eq(specs.size(), n_strict + 2, "rellena con el pool sin max_bst")


func test_empty_filters_fall_back_to_base_roster_and_empty_roster_is_empty() -> void:
	var specs: Array[Dictionary] = McTeamBuilder.build(db, {"filters": [{"min_bst": 99999}]}, 3, 5, TestFixtures.rng(1))
	assert_eq(specs.size(), 3)
	var empty: GameData = GameData.from_dicts({"species": {}})
	assert_true(McTeamBuilder.build(empty, {"filters": [{}]}, 3, 5, TestFixtures.rng(1)).is_empty())


func test_instantiate_creates_instances_with_levels() -> void:
	var specs: Array[Dictionary] = McTeamBuilder.build(db, _arch("nuzlocker")["pool"], 3, 12, TestFixtures.rng(1))
	var team: Array[PokemonInstance] = McTeamBuilder.instantiate(db, specs, TestFixtures.rng(2))
	assert_eq(team.size(), 3)
	for p: PokemonInstance in team:
		assert_eq(p.level, 12)
		assert_false(p.moves.is_empty())


func test_validate_reports_small_filters() -> void:
	assert_eq(McTeamBuilder.validate(db, _arch("speedrunner")).size(), 0)
	var bad: Dictionary = {"id": "x", "pool": {"filters": [{"min_bst": 99999}]}}
	assert_eq(McTeamBuilder.validate(db, bad).size(), 1)


func test_factory_enemy_side_sizes_and_levels() -> void:
	var cfg: Dictionary = db.elegidos_cfg()
	for id: String in db.mc_ids():
		var arch: Dictionary = _arch(id)
		for limit: int in [1, 3]:
			var p: Dictionary = {"m": 5, "base_level": 22, "avg": 20, "limit": limit, "name": "x"}
			var side: BattleSide = BattleFactory.mc_enemy_side(db, arch, p, TestFixtures.rng(1))
			assert_eq(side.party.size(), DifficultyModel.team_size(arch["team"], limit, 5), id)
			for mon: PokemonInstance in side.party:
				assert_eq(mon.level, DifficultyModel.mon_level(cfg, 22, int(arch["team"]["level_mod"]), 20))
				assert_lte(mon.level, 25, "avg+5")
			assert_eq(JSON.stringify(side.bag), JSON.stringify(arch["ai"]["items"]).replace(".0", ""))
