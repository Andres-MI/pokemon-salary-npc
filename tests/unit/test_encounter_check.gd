extends GutTest
## EncounterCheck: probabilidad 10% (10000 tiradas +-1%), semilla fija.

var cfg: Dictionary = DataDB.balance(&"overworld")


func test_rate_is_ten_percent() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var hits: int = 0
	for i: int in 10000:
		if EncounterCheck.roll(cfg, rng):
			hits += 1
	assert_almost_eq(float(hits) / 10000.0, 0.10, 0.01)


func test_running_uses_run_chance_and_zero_cfg_never_hits() -> void:
	assert_eq(EncounterCheck.chance(cfg, true), 0.10)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for i: int in 200:
		assert_false(EncounterCheck.roll({}, rng))


func test_same_seed_same_result() -> void:
	var a := RandomNumberGenerator.new()
	var b := RandomNumberGenerator.new()
	a.seed = 7
	b.seed = 7
	for i: int in 50:
		assert_eq(EncounterCheck.roll(cfg, a), EncounterCheck.roll(cfg, b))


func test_slot_multiplier_optional() -> void:
	var cfg: Dictionary = {"encounter_chance_walk": 0.1, "encounter_slot_mult": {"noche": 2.0}}
	assert_eq(EncounterCheck.chance(cfg, false, &"noche"), 0.2)
	assert_eq(EncounterCheck.chance(cfg, false, &"tarde"), 0.1)
	assert_eq(EncounterCheck.chance(cfg), 0.1)


func test_night_table_only_night_species_and_all_exist() -> void:
	var db: GameData = GameData.from_disk()
	var night: Array = db.encounters(&"ruta3_prueba")["slots"]["noche"]["entries"]
	var ids: Array[String] = []
	for e: Dictionary in night:
		ids.append(String(e["species"]))
		assert_false(db.species(StringName(e["species"])).is_empty(), e["species"])
	assert_eq(BattleFactory.entries_for(db, &"ruta3_prueba", &"noche"), night)
	var r := TestFixtures.rng(3)
	for i: int in 300:
		assert_has(ids, String(BattleFactory.roll_wild(db, &"ruta3_prueba", r, &"noche").species_id))
	var base: Array = db.encounters(&"ruta3_prueba")["entries"]
	for s: StringName in [&"manana", &"tarde", &""]:
		assert_eq(BattleFactory.entries_for(db, &"ruta3_prueba", s), base)


func test_step_resolver_passes_slot_and_skips_locked_warp() -> void:
	var map: MapData = MapFixtures.map()
	var grid := MapGrid.new(map)
	var w := WorldState.new()
	var always: Dictionary = {"encounter_chance_walk": 1.0}
	var r: Dictionary = StepResolver.resolve(map, grid, w, Vector2i(2, 1), always, TestFixtures.rng(1), false, false, &"noche")
	assert_eq(r["kind"], StepResolver.Kind.ENCOUNTER)
	assert_eq(r["slot"], &"noche")
	map.warps[0]["if_flag"] = "f"
	assert_ne(StepResolver.resolve(map, grid, w, Vector2i(4, 5), always, TestFixtures.rng(1))["kind"], StepResolver.Kind.WARP)
	w.set_flag("f")
	assert_eq(StepResolver.resolve(map, grid, w, Vector2i(4, 5), always, TestFixtures.rng(1))["kind"], StepResolver.Kind.WARP)
