extends GutTest
## BattleSim (extraido de McDuelSim) y GymDaySim.run_many (simulador de balance, N pequeno).

var db: GameData = GameData.from_disk()


func _opts() -> Dictionary:
	return {"days": 4, "seed": 5, "reputations": [0, 40], "helpers": ["becario", "cunado"], "upgrades": ["goteras", "ayudantes_1"],
		"level": 12, "leader_win_rate": 0.6, "open_days": 5}


func test_battle_sim_duel_equals_mc_duel_sim_delegate() -> void:
	var prof: Dictionary = db.elegidos_cfg()["sim_profiles"]["prepared"]
	for s: int in 4:
		var outs: Array[StringName] = []
		for use_sim: bool in [true, false]:
			var rng: RandomNumberGenerator = TestFixtures.rng(s + 1)
			var mine: Array[PokemonInstance] = McDuelSim.player_team(db, prof, 12, 2, rng)
			var side: BattleSide = BattleFactory.mc_enemy_side(db, db.mc(&"nuzlocker"), {"m": 2, "base_level": 12, "avg": 12, "limit": 2, "name": "x"}, rng)
			var ai: BattleAI = BattleAIFactory.make(&"typical_player", {"heal_below": 0.5})
			var turns: Array[int] = [0]
			if use_sim:
				outs.append(BattleSim.duel(db, mine, {}, side, BattleFactory.mc_ai(db, &"nuzlocker"), ai, rng, 40, turns))
			else:
				outs.append(McDuelSim.duel(db, mine, {}, side, BattleFactory.mc_ai(db, &"nuzlocker"), ai, rng, 40, turns))
		assert_eq(outs[0], outs[1])


func test_run_many_reproducible_and_shaped() -> void:
	var a: Dictionary = GymDaySim.run_many(db, _opts())
	assert_eq(JSON.stringify(a), JSON.stringify(GymDaySim.run_many(db, _opts())))
	assert_eq(a["rows"].size(), 2)
	for r: Dictionary in a["rows"]:
		for k: String in ["rep", "limit", "challengers_day", "arrived_day", "helper_win_rate", "reach_leader_rate", "income_day", "sponsor_day",
				"rep_day", "wages_week", "rent_week", "net_week"]:
			assert_true(r.has(k), k)
		assert_between(float(r["helper_win_rate"]), 0.0, 1.0)
		assert_between(float(r["reach_leader_rate"]), 0.0, 1.0)
		assert_eq(float(r["challengers_day"]), 3.0)
		assert_eq(int(r["wages_week"]), 320)
		assert_eq(int(r["rent_week"]), 600)
	assert_eq(a["rows"][1]["limit"], 4)
	assert_gt(float(a["rows"][1]["sponsor_day"]), 0.0)
	assert_eq(float(a["rows"][0]["sponsor_day"]), 0.0, "rep 0 no patrocina")


func test_run_many_uses_game_income_formula() -> void:
	var o: Dictionary = _opts()
	o["reputations"] = [30]
	o["upgrades"] = ["goteras", "palomas"]
	var r: Dictionary = GymDaySim.run_many(db, o)["rows"][0]
	assert_eq(float(r["arrived_day"]), 3.0)
	assert_eq(float(r["income_day"]), 3.0 * 55.0 + 30.0)
	assert_eq(float(r["net_week"]), (3.0 * 55.0 + 30.0) * 5 - 320 - 600)


func test_run_many_with_real_leader_duel_terminates() -> void:
	var o: Dictionary = _opts()
	o["days"] = 2
	o["reputations"] = [20]
	o.erase("leader_win_rate")
	var r: Dictionary = GymDaySim.run_many(db, o)
	assert_eq(r["rows"].size(), 1)
	assert_gt(r["by_pair"].size(), 0)


func test_run_many_without_helpers_everything_reaches_leader() -> void:
	var o: Dictionary = _opts()
	o["helpers"] = []
	o["reputations"] = [0]
	var r: Dictionary = GymDaySim.run_many(db, o)["rows"][0]
	assert_eq(float(r["reach_leader_rate"]), 1.0)
	assert_eq(float(r["helper_fights_day"]), 0.0)
