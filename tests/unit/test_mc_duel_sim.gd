extends GutTest
## McDuelSim: reproducible con seed fija, termina siempre, usa el motor real.

var db: GameData = GameData.from_disk()


func _opts() -> Dictionary:
	return {"n": 3, "seed": 11, "archetypes": ["speedrunner", "monotematico"], "levels": [12], "limit": 2,
		"streaks": [0, 2], "medals": [1, 5], "profiles": ["prepared", "careless"], "max_turns": 40}


func test_run_is_reproducible_and_shaped() -> void:
	var a: Dictionary = McDuelSim.run(db, _opts())
	var b: Dictionary = McDuelSim.run(db, _opts())
	assert_eq(JSON.stringify(a), JSON.stringify(b))
	assert_eq(a["rows"].size(), 2 * 2 * 1 * 2 * 2)
	for r: Dictionary in a["rows"]:
		assert_eq(int(r["wins"]) + int(r["losses"]) + int(r["timeouts"]), 3)
		assert_between(float(r["win_rate"]), 0.0, 1.0)
		assert_gt(float(r["avg_turns"]), 0.0)
		assert_lte(float(r["avg_turns"]), 40.0)


func test_different_seed_changes_something() -> void:
	var o: Dictionary = _opts()
	o["n"] = 6
	var a: String = JSON.stringify(McDuelSim.run(db, o))
	o["seed"] = 12
	assert_ne(a, JSON.stringify(McDuelSim.run(db, o)))


func test_duel_ends_with_valid_result_and_does_not_level_up() -> void:
	var rng: RandomNumberGenerator = TestFixtures.rng(4)
	var mine: Array[PokemonInstance] = McDuelSim.player_team(db, db.elegidos_cfg()["sim_profiles"]["prepared"], 15, 3, rng)
	assert_eq(mine.size(), 3)
	var arch: Dictionary = db.mc(&"nuzlocker")
	var side: BattleSide = BattleFactory.mc_enemy_side(db, arch, {"m": 3, "base_level": 15, "avg": 15, "limit": 3, "name": "x"}, rng)
	var turns: Array[int] = [0]
	var res: StringName = McDuelSim.duel(db, mine, {"potion": 3}, side, BattleFactory.mc_ai(db, &"nuzlocker"),
		BattleAIFactory.make(&"typical_player", {"heal_below": 0.5}), rng, 50, turns)
	assert_true([&"win", &"lose", &"timeout"].has(res))
	assert_gt(turns[0], 0)
	for p: PokemonInstance in mine:
		assert_eq(p.level, 15)


func test_player_team_counter_prefers_super_effective() -> void:
	var prof: Dictionary = db.elegidos_cfg()["sim_profiles"]["prepared"]
	var team: Array[PokemonInstance] = McDuelSim.player_team(db, prof, 20, 2, TestFixtures.rng(1), [["water"], ["water"]])
	for p: PokemonInstance in team:
		var best: float = 0.0
		for t: Variant in p.types(db):
			best = maxf(best, db.type_multiplier(StringName(t), ["water"]))
		assert_gte(best, 1.0)
