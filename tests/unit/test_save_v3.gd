extends GutTest
## Save v3: elegidos en el round-trip, migracion v2 -> v3 (incl. elegido_beaten), validacion.

var db: GameData = GameData.from_disk()


func _player() -> PlayerState:
	return PlayerState.new_game(db, &"bug_catcher", &"f", &"caterpie", TestFixtures.rng(1))


func _as_v2(p: PlayerState, saved_at: int = 1000) -> Dictionary:
	var d: Dictionary = JSON.parse_string(JSON.stringify(SaveCodec.encode(p, saved_at)))
	d["version"] = 2
	(d["player"] as Dictionary).erase("elegidos")
	return d


func test_version_is_current_and_new_game_has_seed() -> void:
	assert_eq(SaveCodec.VERSION, 4)
	var a: PlayerState = PlayerState.new_game(db, &"bug_catcher", &"f", &"caterpie", TestFixtures.rng(1))
	var b: PlayerState = PlayerState.new_game(db, &"bug_catcher", &"f", &"caterpie", TestFixtures.rng(1))
	var c: PlayerState = PlayerState.new_game(db, &"bug_catcher", &"f", &"caterpie", TestFixtures.rng(2))
	assert_eq(a.mc.rng_seed, b.mc.rng_seed)
	assert_ne(a.mc.rng_seed, c.mc.rng_seed)


func test_v3_round_trip_keeps_elegidos() -> void:
	var p: PlayerState = _player()
	McSimulation.record_visit(p.mc, db, "c0:ruta3:2", false)
	for d: int in range(1, 25):
		McSimulation.on_new_day(p.mc, db, d)
	var text: String = JSON.stringify(SaveCodec.encode(p, 5))
	var d: Dictionary = SaveCodec.migrate(JSON.parse_string(text))
	assert_eq(SaveCodec.validate(d).size(), 0, str(SaveCodec.validate(d)))
	var r: PlayerState = SaveCodec.decode(d, db)
	assert_eq(JSON.stringify(r.mc.to_dict()), JSON.stringify(p.mc.to_dict()))
	assert_eq(r.mc.history.size(), 1)
	assert_eq(r.mc.losses_streak, 1)


func test_migrate_v2_adds_deterministic_seed() -> void:
	var p: PlayerState = _player()
	var m1: Dictionary = SaveCodec.migrate(_as_v2(p))
	var m2: Dictionary = SaveCodec.migrate(_as_v2(p))
	assert_eq(int(m1["version"]), SaveCodec.VERSION)
	assert_eq(SaveCodec.validate(m1).size(), 0, str(SaveCodec.validate(m1)))
	assert_eq(m1["player"]["elegidos"]["seed"], m2["player"]["elegidos"]["seed"])
	assert_ne(SaveCodec.migrate(_as_v2(p, 2000))["player"]["elegidos"]["seed"], m1["player"]["elegidos"]["seed"])
	var r: PlayerState = SaveCodec.decode(m1, db)
	assert_true(r.mc.history.is_empty())
	assert_true(r.mc.visits_done.is_empty())
	assert_eq(r.reputation, p.reputation)


func test_migrate_v2_elegido_beaten_counts_as_cycle0_first_win() -> void:
	var p: PlayerState = _player()
	p.world.set_flag("elegido_beaten")
	var r: PlayerState = SaveCodec.decode(SaveCodec.migrate(_as_v2(p)), db)
	assert_true(r.mc.is_done("c0:ruta3:2"))
	assert_eq(r.mc.results["c0:ruta3:2"], "win")
	# el +8 no se repite: un Elegido posterior del ciclo 0 da +4
	assert_eq(McSimulation.record_visit(r.mc, db, "c0:ruta3:6", true)["rep"], 4)


func test_migrate_chain_from_v1_reaches_current() -> void:
	var d: Dictionary = _as_v2(_player())
	d["version"] = 1
	var m: Dictionary = SaveCodec.migrate(d, db.balance(&"calendar"))
	assert_eq(int(m["version"]), SaveCodec.VERSION)
	assert_true(m["player"].has("elegidos"))


func test_validate_requires_elegidos() -> void:
	var d: Dictionary = JSON.parse_string(JSON.stringify(SaveCodec.encode(_player(), 1)))
	(d["player"] as Dictionary).erase("elegidos")
	assert_gt(SaveCodec.validate(d).size(), 0)
