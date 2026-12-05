extends GutTest
## SaveCodec: round-trip, version, migracion, validacion de corruptos.

var db: GameData = GameData.from_disk()


func _player() -> PlayerState:
	var p: PlayerState = PlayerState.new_game(db, &"bug_catcher", &"f", &"caterpie", TestFixtures.rng(1))
	p.money = 777
	p.reputation = 9
	p.bag["potion"] = 3
	p.party[0].hp = 3
	p.party[0].status = &"psn"
	p.world.map_id = &"pueblo"
	p.world.cell = Vector2i(5, 6)
	p.world.facing = Dir.D.UP
	p.world.set_flag("free_movement")
	p.world.set_flag(WorldState.defeated_flag("t_1"))
	p.add_pokemon(PokemonInstance.create(db, &"weedle", 4, TestFixtures.rng(2)), 1)
	return p


func test_round_trip_through_json_is_identical() -> void:
	var p: PlayerState = _player()
	var text: String = JSON.stringify(SaveCodec.encode(p, 123))
	var d: Dictionary = SaveCodec.migrate(JSON.parse_string(text))
	assert_eq(SaveCodec.validate(d).size(), 0, str(SaveCodec.validate(d)))
	var r: PlayerState = SaveCodec.decode(d, db)
	assert_eq(JSON.stringify(r.to_dict()), JSON.stringify(p.to_dict()))
	assert_eq(r.money, 777)
	assert_eq(r.party[0].hp, 3)
	assert_eq(r.party[0].status, &"psn")
	assert_eq(r.box.size(), 1)
	assert_eq(r.world.cell, Vector2i(5, 6))
	assert_true(r.world.has_flag("defeated:t_1"))
	assert_eq(d["saved_at"], 123)


func test_unknown_or_missing_version_is_rejected() -> void:
	var d: Dictionary = SaveCodec.encode(_player())
	d["version"] = SaveCodec.VERSION + 1
	assert_gt(SaveCodec.validate(SaveCodec.migrate(d)).size(), 0)
	d.erase("version")
	assert_gt(SaveCodec.validate(SaveCodec.migrate(d)).size(), 0)
	assert_gt(SaveCodec.validate({}).size(), 0)


func test_corrupt_player_is_rejected() -> void:
	var d: Dictionary = SaveCodec.encode(_player())
	var bad: Dictionary = d.duplicate(true)
	bad["player"].erase("world")
	assert_gt(SaveCodec.validate(bad).size(), 0)
	bad = d.duplicate(true)
	bad["player"]["party"] = []
	assert_gt(SaveCodec.validate(bad).size(), 0)
	bad = d.duplicate(true)
	bad["player"] = "basura"
	assert_gt(SaveCodec.validate(bad).size(), 0)


func test_migrate_does_not_mutate_input_and_keeps_current() -> void:
	var d: Dictionary = SaveCodec.encode(_player())
	var m: Dictionary = SaveCodec.migrate(d)
	assert_eq(JSON.stringify(m), JSON.stringify(d))
	m["version"] = 99
	assert_eq(d["version"], SaveCodec.VERSION)


func test_v1_save_migrates_to_v2_with_initial_calendar() -> void:
	var d: Dictionary = SaveCodec.encode(_player())
	d["version"] = 1
	for k: String in ["calendar", "ledger", "rent", "counters"]:
		d["player"].erase(k)
	var m: Dictionary = SaveCodec.migrate(JSON.parse_string(JSON.stringify(d)), db.balance(&"calendar"))
	assert_eq(int(m["version"]), SaveCodec.VERSION)
	assert_eq(SaveCodec.validate(m).size(), 0, str(SaveCodec.validate(m)))
	var r: PlayerState = SaveCodec.decode(m, db)
	assert_eq(r.calendar.to_dict(), {"day_index": 0, "slot": 0, "points": 0})
	assert_true(r.ledger.entries.is_empty())
	assert_null(r.rent)
	assert_eq(r.money, 777)
	assert_eq(r.reputation, 9)


func test_v2_round_trip_calendar_ledger_rent_counters() -> void:
	var p: PlayerState = _player()
	p.calendar.day_index = 12
	p.calendar.slot = 2
	p.calendar.points = 5
	p.add_money(-10, &"shop", "potion")
	p.rent = RentContract.sign(&"almazara", db.buildings()["almazara"], 3)
	p.rent.debt = 600
	p.counters["work_done_day"] = 11
	var d: Dictionary = SaveCodec.migrate(JSON.parse_string(JSON.stringify(SaveCodec.encode(p))), db.balance(&"calendar"))
	assert_eq(SaveCodec.validate(d).size(), 0)
	var r: PlayerState = SaveCodec.decode(d, db)
	assert_eq(JSON.stringify(r.to_dict()), JSON.stringify(p.to_dict()))
	assert_eq(r.rent.debt, 600)
	assert_eq(r.counter("work_done_day"), 11)
	var bad: Dictionary = d.duplicate(true)
	bad["player"].erase("calendar")
	assert_gt(SaveCodec.validate(bad).size(), 0, "v2 exige calendar")
