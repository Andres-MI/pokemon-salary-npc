extends GutTest
## Save v4: uid de Pokemon, gym en el round-trip, migracion v3 -> v4.

var db: GameData = GameData.from_disk()


func _player() -> PlayerState:
	return PlayerState.new_game(db, &"bug_catcher", &"f", &"caterpie", TestFixtures.rng(1))


func _as_v3(p: PlayerState) -> Dictionary:
	var d: Dictionary = JSON.parse_string(JSON.stringify(SaveCodec.encode(p, 1000)))
	d["version"] = 3
	var pl: Dictionary = d["player"]
	pl.erase("gym")
	pl.erase("next_uid")
	for key: String in ["party", "box"]:
		for m: Dictionary in pl[key]:
			m.erase("uid")
	return d


func test_new_game_party_has_uid_and_next_uid() -> void:
	var p: PlayerState = _player()
	assert_eq(p.party[0].uid, 1)
	assert_eq(p.next_uid, 2)
	var extra: PokemonInstance = PokemonInstance.create(db, &"caterpie", 3, TestFixtures.rng(2))
	p.add_pokemon(extra)
	assert_eq(extra.uid, 2)
	assert_eq(p.find_by_uid(2), extra)
	assert_null(p.find_by_uid(99))


func test_uids_are_unique_across_party_and_box() -> void:
	var p: PlayerState = _player()
	for i: int in 8:
		p.add_pokemon(PokemonInstance.create(db, &"caterpie", 3, TestFixtures.rng(i)))
	var seen: Dictionary = {}
	for m: PokemonInstance in p.party + p.box:
		assert_false(seen.has(m.uid))
		seen[m.uid] = true
	assert_eq(seen.size(), 9)


func test_v4_round_trip_keeps_gym_and_uids() -> void:
	var p: PlayerState = _player()
	p.gym.open = true
	p.gym.type = &"fire"
	p.gym.name = "Gimnasio X"
	p.gym.team_uids = [1]
	p.gym.upgrades = [&"goteras"]
	p.gym.helpers = [{"uid": 1, "profile": "becario", "seed": 5, "hired_day": 2, "wage_unpaid": 100}]
	p.gym.today = {"day": 3, "rep": 4, "avg": 9, "limit": 2, "size": 2, "visit": "", "leader_done": [true, false], "leader_won": [true, false]}
	var d: Dictionary = SaveCodec.migrate(JSON.parse_string(JSON.stringify(SaveCodec.encode(p, 5))))
	assert_eq(SaveCodec.validate(d).size(), 0, str(SaveCodec.validate(d)))
	var r: PlayerState = SaveCodec.decode(d, db)
	assert_eq(JSON.stringify(r.gym.to_dict()), JSON.stringify(p.gym.to_dict()))
	assert_eq(r.party[0].uid, 1)
	assert_eq(r.next_uid, p.next_uid)
	assert_eq(r.gym.today["leader_done"], [true, false])


func test_migrate_v3_adds_closed_gym_and_sequential_uids() -> void:
	var p: PlayerState = _player()
	for i: int in 7:
		p.add_pokemon(PokemonInstance.create(db, &"caterpie", 3, TestFixtures.rng(i)))
	var m: Dictionary = SaveCodec.migrate(_as_v3(p))
	assert_eq(int(m["version"]), 4)
	assert_eq(SaveCodec.validate(m).size(), 0, str(SaveCodec.validate(m)))
	var r: PlayerState = SaveCodec.decode(m, db)
	assert_false(r.gym.open)
	var uids: Array[int] = []
	for mon: PokemonInstance in r.party + r.box:
		assert_gt(mon.uid, 0)
		assert_false(uids.has(mon.uid))
		uids.append(mon.uid)
	assert_eq(uids.size(), 8)
	assert_eq(r.next_uid, 9)
	var extra: PokemonInstance = PokemonInstance.create(db, &"caterpie", 3, TestFixtures.rng(1))
	r.add_pokemon(extra)
	assert_eq(extra.uid, 9)


func test_validate_requires_gym() -> void:
	var d: Dictionary = JSON.parse_string(JSON.stringify(SaveCodec.encode(_player(), 1)))
	(d["player"] as Dictionary).erase("gym")
	assert_gt(SaveCodec.validate(d).size(), 0)


func test_gym_state_effects_from_upgrades() -> void:
	var g := GymState.new()
	assert_eq(g.fee(db), 60)
	assert_eq(g.helper_slots(db), 1)
	assert_eq(g.challenger_count(db), 3)
	assert_almost_eq(g.sponsor_mult(db), 0.75, 0.0001)
	assert_almost_eq(g.flee_chance(db), 0.2, 0.0001)
	g.upgrades = [&"goteras", &"palomas", &"suelo", &"decoracion", &"ayudantes_1", &"ayudantes_2", &"sala_1", &"sala_2", &"sala_3"]
	assert_eq(g.fee(db), 70)
	assert_eq(g.helper_slots(db), 3)
	assert_eq(g.challenger_count(db), 6)
	assert_almost_eq(g.sponsor_mult(db), 1.25, 0.0001)
	assert_eq(g.flee_chance(db), 0.0)


func test_leader_team_ignores_missing_uids() -> void:
	var p: PlayerState = _player()
	p.add_pokemon(PokemonInstance.create(db, &"caterpie", 7, TestFixtures.rng(2)))
	p.gym.team_uids = [2, 99, 1]
	var team: Array[PokemonInstance] = p.gym.leader_team(p)
	assert_eq(team.size(), 2)
	assert_eq(team[0].uid, 2)
	assert_eq(p.gym.leader_avg(p), 6)
