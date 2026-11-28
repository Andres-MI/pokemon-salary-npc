extends GutTest
## ChallengerGenerator: cola determinista, filtrado por reputacion, niveles y equipos de ayudante. GymDaySim: reparto y duelos.

var db: GameData = GameData.from_disk()
const SEED := 424242


func _gym(upgrades: Array[StringName] = []) -> GymState:
	var g := GymState.new()
	g.open = true
	g.type = &"fire"
	g.upgrades = upgrades
	return g


func test_queue_size_is_base_plus_waiting_room() -> void:
	assert_eq(ChallengerGenerator.queue(db, _gym(), SEED, 0, 10, 2, 5).size(), 3)
	assert_eq(ChallengerGenerator.queue(db, _gym([&"goteras", &"sala_1"]), SEED, 0, 10, 2, 5).size(), 4)
	var all: Array[StringName] = [&"goteras", &"sala_1", &"sala_2", &"sala_3"]
	assert_eq(ChallengerGenerator.queue(db, _gym(all), SEED, 0, 10, 2, 5).size(), 6)


func test_same_seed_and_day_same_queue_other_day_differs() -> void:
	var a: String = JSON.stringify(ChallengerGenerator.queue(db, _gym(), SEED, 30, 12, 3, 9))
	assert_eq(a, JSON.stringify(ChallengerGenerator.queue(db, _gym(), SEED, 30, 12, 3, 9)))
	assert_ne(a, JSON.stringify(ChallengerGenerator.queue(db, _gym(), SEED, 30, 12, 3, 10)))
	assert_ne(a, JSON.stringify(ChallengerGenerator.queue(db, _gym(), SEED + 1, 30, 12, 3, 9)))


func test_profiles_filtered_by_min_rep() -> void:
	for day: int in 40:
		for ch: Dictionary in ChallengerGenerator.queue(db, _gym(), SEED, 0, 10, 2, day):
			assert_eq(ch["profile"], "novato", "rep 0 solo novatos")
	var seen: Dictionary = {}
	for day: int in 60:
		for ch: Dictionary in ChallengerGenerator.queue(db, _gym(), SEED, 60, 20, 6, day):
			seen[ch["profile"]] = true
	assert_eq(seen.size(), 4, "con rep 60 salen los 4 perfiles: %s" % str(seen.keys()))


func test_levels_and_sizes_in_range() -> void:
	for avg: int in [3, 8, 20, 60]:
		for day: int in 30:
			for ch: Dictionary in ChallengerGenerator.queue(db, _gym(), SEED, 60, avg, 4, day):
				assert_between(int(ch["level"]), 3, mini(50, avg + 5), "avg %d" % avg)
				assert_lte((ch["specs"] as Array).size(), 4, "limitado a tu limite")
				assert_gte((ch["specs"] as Array).size(), 1)
				for s: Dictionary in ch["specs"]:
					assert_eq(int(s["level"]), int(ch["level"]))
					assert_false(db.species(StringName(s["species"])).is_empty())
				var prof: Dictionary = db.challenger_profile(StringName(ch["profile"]))
				assert_between(int(ch["medals"]), int(prof["badges"][0]), int(prof["badges"][1]))
				assert_true(String(ch["name"]) != "" and String(ch["sprite"]) != "")


func test_level_delta_interpolates_with_medals() -> void:
	var prof: Dictionary = db.challenger_profile(&"aficionado")  # badges [2,4] delta [-3,-1]
	assert_eq(ChallengerGenerator.level_delta(prof, 2), -3)
	assert_eq(ChallengerGenerator.level_delta(prof, 3), -2)
	assert_eq(ChallengerGenerator.level_delta(prof, 4), -1)
	assert_eq(ChallengerGenerator.level_delta(db.challenger_profile(&"casi_campeon"), 8), 1)


func test_enemy_side_matches_specs_and_items() -> void:
	var q: Array[Dictionary] = ChallengerGenerator.queue(db, _gym(), SEED, 60, 20, 6, 3)
	for ch: Dictionary in q:
		var side: BattleSide = ChallengerGenerator.enemy_side(db, ch, ChallengerGenerator.side_rng(SEED, ch))
		assert_eq(side.party.size(), (ch["specs"] as Array).size())
		assert_eq(side.trainer_name, ch["name"])
		for i: int in side.party.size():
			assert_eq(side.party[i].species_id, StringName(ch["specs"][i]["species"]))
		assert_eq(side.bag.size(), (ch["ai"]["items"] as Dictionary).size())


# ---------------------------------------------------------------- ayudantes

func _helper(profile: String, uid: int = 1) -> Dictionary:
	return {"uid": uid, "profile": profile, "seed": 777, "hired_day": 0, "wage_unpaid": 0}


func test_helper_team_has_type_majority_and_is_stable() -> void:
	for t: StringName in [&"fire", &"water", &"dragon", &"ghost", &"normal"]:
		for prof: Dictionary in db.helper_profiles():
			for leader_size: int in [2, 3, 4, 5, 6]:
				var h: Dictionary = _helper(prof["id"])
				var sp: Array[StringName] = ChallengerGenerator.helper_species(db, t, h, leader_size)
				var n: int = maxi(1, leader_size - int(prof["size_minus"]))
				assert_eq(sp.size(), n, "tamano %s %s %d" % [t, prof["id"], leader_size])
				var typed: int = 0
				for id: StringName in sp:
					if db.species(id).get("types", []).has(String(t)):
						typed += 1
				assert_gte(typed, n / 2 + 1, "mayoria %s %s" % [t, prof["id"]])
				assert_eq(sp, ChallengerGenerator.helper_species(db, t, h, leader_size), "estable")
				var team: Array[PokemonInstance] = ChallengerGenerator.helper_team(db, t, h, 15, leader_size)
				var entries: Array[Dictionary] = []
				for mon: PokemonInstance in team:
					var mv: Array[StringName] = []
					for s: MoveSlot in mon.moves:
						mv.append(s.id)
					entries.append({"species": mon.species_id, "moves": mv})
				assert_true(GymRules.validate_entries(db, t, entries, 6)["ok"] or n < 2, "legal %s" % prof["id"])


func test_helper_level_below_leader_avg() -> void:
	for prof: Dictionary in db.helper_profiles():
		for avg: int in [8, 15, 30, 50]:
			var lvl: int = ChallengerGenerator.helper_level(prof, avg)
			assert_lt(lvl, avg)
			assert_gte(lvl, 3)
		assert_eq(ChallengerGenerator.helper_level(prof, 4), 3, "piso 3")


func test_helper_team_differs_by_type_and_uid_and_has_attacks() -> void:
	var h: Dictionary = _helper("cunado")
	var fire: Array[StringName] = ChallengerGenerator.helper_species(db, &"fire", h, 4)
	var water: Array[StringName] = ChallengerGenerator.helper_species(db, &"water", h, 4)
	assert_ne(fire, water)
	for mon: PokemonInstance in ChallengerGenerator.helper_team(db, &"fire", h, 20, 4):
		var dmg: int = 0
		for s: MoveSlot in mon.moves:
			if db.move(s.id).get("power") != null and int(db.move(s.id)["power"]) > 0:
				dmg += 1
		assert_gte(dmg, 2)
		assert_lte(mon.moves.size(), 4)


func test_helper_info_stable() -> void:
	var a: Dictionary = ChallengerGenerator.helper_info(db, _helper("becario"))
	assert_eq(a["name"], ChallengerGenerator.helper_info(db, _helper("becario", 9))["name"], "el nombre depende de la semilla, no del uid")
	assert_true(String(a["name"]) != "" and String(a["sprite"]) != "")


# ---------------------------------------------------------------- reparto y simulacion

func test_assignment_i_div_cap() -> void:
	var expect: Array[int] = [0, 0, 1, 1, 2, 2]
	for i: int in 6:
		assert_eq(GymDaySim.helper_for(i, 3, 2), expect[i])
	assert_eq(GymDaySim.helper_for(2, 1, 2), -1, "sin ayudante libre te toca a ti")
	assert_eq(GymDaySim.helper_for(0, 0, 2), -1)


func _with_helpers(profiles: Array[String]) -> GymState:
	var g: GymState = _gym()
	for i: int in profiles.size():
		g.helpers.append({"uid": i + 1, "profile": profiles[i], "seed": 100 + i, "hired_day": 0, "wage_unpaid": 0})
	return g


func test_resolve_deterministic_and_bounded() -> void:
	var g: GymState = _with_helpers(["becario", "jubilado"])
	var q: Array[Dictionary] = ChallengerGenerator.queue(db, g, SEED, 40, 14, 4, 12)
	var a: Array[Dictionary] = GymDaySim.resolve(db, g, SEED, q, 14, 4)
	assert_eq(JSON.stringify(a), JSON.stringify(GymDaySim.resolve(db, g, SEED, q, 14, 4)))
	assert_eq(a.size(), q.size())
	for i: int in a.size():
		assert_eq(a[i]["id"], q[i]["id"])
		assert_lte(int(a[i]["turns"]), 60)
		if i < 4:
			assert_gte(int(a[i]["helper"]), 0)
			assert_true([&"helper_won", &"helper_lost"].has(a[i]["outcome"]))
		else:
			assert_eq(a[i]["helper"], -1)
			assert_eq(a[i]["outcome"], &"leader")


func test_resolve_no_helpers_all_to_leader() -> void:
	var g: GymState = _gym()
	var q: Array[Dictionary] = ChallengerGenerator.queue(db, g, SEED, 0, 10, 2, 1)
	for r: Dictionary in GymDaySim.resolve(db, g, SEED, q, 10, 2):
		assert_eq(r["outcome"], &"leader")


func test_resolve_strike_helper_gets_no_cap() -> void:
	var g: GymState = _with_helpers(["becario", "cunado"])
	g.helpers[0]["wage_unpaid"] = 100
	var q: Array[Dictionary] = ChallengerGenerator.queue(db, g, SEED, 0, 10, 2, 1)
	var r: Array[Dictionary] = GymDaySim.resolve(db, g, SEED, q, 10, 2)
	assert_eq(int(r[0]["helper"]), 1)
	assert_eq(int(r[1]["helper"]), 1)
	assert_eq(int(r[2]["helper"]), 1)
	assert_eq(r.size(), 3, "el ayudante en huelga no recibe retadores: el 2o cubre los 3 (cap 3)")


func test_duel_does_not_touch_anything_and_ends() -> void:
	var g: GymState = _with_helpers(["cunado"])
	var q: Array[Dictionary] = ChallengerGenerator.queue(db, g, SEED, 60, 30, 6, 2)
	for ch: Dictionary in q:
		var r: Dictionary = GymDaySim.duel(db, g.type, g.helpers[0], ch, SEED, 30, 4)
		assert_true([&"helper_won", &"helper_lost"].has(r["outcome"]))
		assert_gt(int(r["turns"]), 0)
		assert_lte(int(r["turns"]), 60)


func test_tie_goes_to_helper() -> void:
	# tope de 0 turnos: nadie cae -> timeout -> gana el ayudante
	var cfg: Dictionary = db.gym_cfg().duplicate(true)
	cfg["sim"] = {"max_turns": 0}
	var g2: GameData = GameData.from_disk()
	g2._gym["config"] = cfg
	var h: Dictionary = _helper("cunado")
	var q: Array[Dictionary] = ChallengerGenerator.queue(g2, _gym(), SEED, 0, 10, 2, 1)
	var r: Dictionary = GymDaySim.duel(g2, &"fire", h, q[0], SEED, 10, 3)
	assert_eq(r["outcome"], &"helper_won")
