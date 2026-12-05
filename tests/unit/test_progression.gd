extends GutTest
## Criterios 15, 22 y 23: aprendizaje, exp, evolucion y filtro de movimientos de dobles.


func _db() -> GameData:
	var moves: Array = []
	for i: int in range(1, 7):
		moves.append(TestFixtures.move("m%d" % i))
	moves.append(TestFixtures.move("dbl", {"target": "adjacentAlly", "category": "status", "power": null}))
	moves.append(TestFixtures.move("help", {"category": "status", "power": null, "volatile_status": "helpinghand"}))
	moves.append(TestFixtures.move("scr", {"category": "status", "power": null, "target": "scripted"}))
	var learner: Dictionary = TestFixtures.species("learner", ["normal"], {
		"learnset_level": [[1, "m1"], [3, "m2"], [5, "m3"], [6, "m4"], [7, "dbl"], [7, "help"], [7, "scr"], [8, "m5"], [10, "m6"]],
		"evolutions": [
			{"to": "evolved", "method": "level", "level": 10, "item": null, "condition": null},
			{"to": "stoned", "method": "item", "level": null, "item": "stone", "condition": null},
		]})
	var cond: Dictionary = TestFixtures.species("cond", ["normal"], {
		"evolutions": [{"to": "evolved", "method": "level", "level": 3, "item": null, "condition": "night"}]})
	var evolved: Dictionary = TestFixtures.species("evolved", ["normal"], {"base_stats": {"hp": 100, "atk": 100, "def": 100, "spa": 100, "spd": 100, "spe": 100}})
	return TestFixtures.db(moves, [learner, cond, evolved])


func _mon(db: GameData, level: int) -> PokemonInstance:
	return PokemonInstance.create(db, &"learner", level, TestFixtures.rng())


func _ids(p: PokemonInstance) -> Array[String]:
	var out: Array[String] = []
	for s: MoveSlot in p.moves:
		out.append(String(s.id))
	return out


func test_initial_moves_last_four_not_excluded() -> void:
	var db: GameData = _db()
	assert_eq(_ids(_mon(db, 8)), ["m2", "m3", "m4", "m5"])
	assert_eq(_ids(_mon(db, 2)), ["m1"])


func test_excluded_filter() -> void:
	var db: GameData = _db()
	var cfg: Dictionary = db.battle_cfg()
	assert_true(Progression.is_excluded(db.move(&"dbl"), cfg))
	assert_true(Progression.is_excluded(db.move(&"help"), cfg))
	assert_true(Progression.is_excluded(db.move(&"scr"), cfg))
	assert_false(Progression.is_excluded(db.move(&"m1"), cfg))
	assert_eq(Progression.learnable_moves(&"learner", db).size(), 6)


func test_multi_level_learns_all_intermediate_moves() -> void:
	var db: GameData = _db()
	var p: PokemonInstance = _mon(db, 2)
	var target: int = ExpCalc.exp_for_level(&"medium", 6)
	var ev: Array[BattleEvent] = Progression.apply_exp(p, target - p.exp, db)
	assert_eq(p.level, 6)
	assert_eq(_ids(p), ["m1", "m2", "m3", "m4"])
	assert_eq(TestFixtures.count_type(ev, BattleEvent.Type.LEVEL_UP), 4)
	assert_eq(TestFixtures.count_type(ev, BattleEvent.Type.MOVE_LEARNED), 3)
	assert_eq(TestFixtures.count_type(ev, BattleEvent.Type.MOVE_LEARN_PROMPT), 0)


func test_four_moves_prompts_and_never_offers_excluded() -> void:
	var db: GameData = _db()
	var p: PokemonInstance = _mon(db, 6)
	assert_eq(p.moves.size(), 4)
	var ev: Array[BattleEvent] = Progression.apply_exp(p, ExpCalc.exp_for_level(&"medium", 10) - p.exp, db)
	var offered: Array[String] = []
	for e: BattleEvent in ev:
		if e.type == BattleEvent.Type.MOVE_LEARN_PROMPT:
			offered.append(String(e.data["move_id"]))
	assert_eq(offered, ["m5", "m6"])
	assert_eq(_ids(p), ["m1", "m2", "m3", "m4"])  # nada aprendido hasta responder


func test_learn_move_replace_and_skip() -> void:
	var db: GameData = _db()
	var p: PokemonInstance = _mon(db, 6)
	Progression.learn_move(p, &"m5", -1, db)
	assert_eq(_ids(p), ["m1", "m2", "m3", "m4"])
	Progression.learn_move(p, &"m5", 0, db)
	assert_eq(_ids(p), ["m5", "m2", "m3", "m4"])
	assert_eq(p.moves[0].pp, 10)


func test_level_up_recalculates_stats_and_adds_hp_difference() -> void:
	var db: GameData = _db()
	var p: PokemonInstance = _mon(db, 5)
	p.hp = p.max_hp() - 3
	var old_max: int = p.max_hp()
	Progression.apply_exp(p, ExpCalc.exp_for_level(&"medium", 6) - p.exp, db)
	assert_gt(p.max_hp(), old_max)
	assert_eq(p.hp, p.max_hp() - 3)


func test_evolution_by_level_only() -> void:
	var db: GameData = _db()
	var p: PokemonInstance = _mon(db, 9)
	assert_eq(Progression.pending_evolution(p, db), &"")
	p.level = 10
	assert_eq(Progression.pending_evolution(p, db), &"evolved")
	p.level = 40  # >= level
	assert_eq(Progression.pending_evolution(p, db), &"evolved")
	var c: PokemonInstance = PokemonInstance.create(db, &"cond", 50, TestFixtures.rng())
	assert_eq(Progression.pending_evolution(c, db), &"")  # condition no nula: se ignora


func test_evolve_recalculates_stats_keeps_moves() -> void:
	var db: GameData = _db()
	var p: PokemonInstance = _mon(db, 10)
	var moves_before: Array[String] = _ids(p)
	p.hp = p.max_hp() - 2
	var old_max: int = p.max_hp()
	Progression.evolve(p, &"evolved", db)
	assert_eq(p.species_id, &"evolved")
	assert_gt(p.max_hp(), old_max)
	assert_eq(p.hp, p.max_hp() - 2)
	assert_eq(_ids(p), moves_before)


func test_roster_has_no_double_only_moves_learnable() -> void:
	var real: GameData = GameData.from_disk()
	var excluded_targets: Array = real.battle_cfg()["excluded_targets"]
	var raw_excluded: int = 0
	for id: String in real.species_ids():
		for entry: Array in real.species(StringName(id))["learnset_level"]:
			if Progression.is_excluded(real.move(StringName(entry[1])), real.battle_cfg()):
				raw_excluded += 1
		for mv: StringName in Progression.learnable_moves(StringName(id), real):
			assert_false(excluded_targets.has(real.move(mv)["target"]), "%s/%s" % [id, mv])
	assert_gt(raw_excluded, 0, "el filtro debe tener algo que filtrar")
