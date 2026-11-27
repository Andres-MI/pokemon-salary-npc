extends GutTest
## Reputacion, derrotados, premio/multa y regreso tras perder.

var db: GameData = GameData.from_disk()
var cfg: Dictionary = db.balance(&"overworld")
var p: PlayerState


func before_each() -> void:
	p = PlayerState.new_game(db, &"bug_catcher", &"f", &"caterpie", TestFixtures.rng(1), false)


func _npc(id: String) -> Dictionary:
	return {"id": id, "kind": "trainer"}


func test_new_game_without_kit_has_no_money_or_items() -> void:
	assert_eq(p.money, 0)
	assert_true(p.bag.is_empty())
	p.grant_start_kit(db)
	assert_eq(p.money, 1000)
	assert_eq(p.item_count(&"poke_ball"), 8)
	assert_eq(p.item_count(&"potion"), 5)


func test_trainer_win_gives_4_once_and_marks_defeated() -> void:
	assert_eq(OverworldRules.apply_battle_result(p, _npc("t1"), true, cfg), 4)
	assert_eq(p.reputation, 4)
	assert_true(p.world.has_flag("defeated:t1"))
	assert_eq(OverworldRules.apply_battle_result(p, _npc("t1"), true, cfg), 0, "una sola vez")
	assert_eq(p.reputation, 4)


func test_trainer_loss_gives_nothing_and_does_not_mark_defeated() -> void:
	assert_eq(OverworldRules.apply_battle_result(p, _npc("t1"), false, cfg), 0)
	assert_false(p.world.has_flag("defeated:t1"))
	assert_eq(p.reputation, 0)


func test_full_prototype_reputation_is_24_and_team_limit_3() -> void:
	for i: int in 4:
		OverworldRules.apply_battle_result(p, _npc("t%d" % i), true, cfg)
	assert_eq(p.reputation, 16)
	assert_eq(p.trainer_team_limit(db), 2, "16 -> 2")
	OverworldRules.apply_battle_result(p, {"id": "elegido", "kind": "elegido"}, true, cfg)
	assert_eq(p.reputation, 24)
	assert_eq(p.trainer_team_limit(db), 3)
	p.reputation = 19
	assert_eq(p.trainer_team_limit(db), 2, "19 -> 2")
	p.reputation = 20
	assert_eq(p.trainer_team_limit(db), 3, "20 -> 3")


func test_elegido_loss_gives_1_once_and_frees_the_pass() -> void:
	var cmd: Dictionary = {"id": "elegido", "kind": "elegido"}
	assert_eq(OverworldRules.apply_battle_result(p, cmd, false, cfg), 1)
	assert_true(p.world.has_flag("elegido_met"))
	assert_false(p.world.has_flag("defeated:elegido"))
	assert_eq(OverworldRules.apply_battle_result(p, cmd, false, cfg), 0)
	assert_eq(p.reputation, 1)
	assert_eq(OverworldRules.apply_battle_result(p, cmd, true, cfg), 8, "luego ganar sigue dando +8")


func test_prize_and_fines() -> void:
	assert_eq(OverworldRules.prize(50, [3, 4] as Array[int]), 150, "floor(3,5)=3 -> 150")
	assert_eq(OverworldRules.prize(50, [5, 6] as Array[int]), 250)
	assert_eq(OverworldRules.prize(50, [] as Array[int]), 0)
	assert_eq(OverworldRules.fine(1000, 15), 150)
	assert_eq(OverworldRules.fine(1000, 25), 250)
	assert_eq(OverworldRules.fine(0, 25), 0)
	assert_eq(OverworldRules.fine(7, 15), 1)
	assert_eq(OverworldRules.fine(10, 150), 10, "nunca mas que el dinero")


func test_trainer_data_fines_match_balance_and_loss_never_negative() -> void:
	for id: String in ["t_ruta3_1", "t_ruta3_2", "t_ruta3_3", "t_ruta3_4"]:
		assert_eq(int(db.trainer(StringName(id))["fine_pct"]), int(cfg["fine_pct"]["trainer"]), id)
	assert_eq(int(db.trainer(&"elegido_prueba")["fine_pct"]), int(cfg["fine_pct"]["elegido"]))
	p.money = 33
	var st := BattleState.new()
	st.is_wild = false
	st.fine_pct = 15
	st.outcome = BattleState.Outcome.LOSE
	var r: Dictionary = BattleOutcome.apply(st, p)
	assert_eq(p.money, 33 - 4)
	assert_eq(r["money_delta"], -4)


func test_fixed_level_trainer_uses_its_levels_and_prize() -> void:
	var party: Array[PokemonInstance] = [PokemonInstance.create(db, &"caterpie", 30, TestFixtures.rng(2))]
	for id: String in ["t_ruta3_1", "t_ruta3_2", "t_ruta3_3", "t_ruta3_4"]:
		var row: Dictionary = db.trainer(StringName(id))
		var eng: BattleEngine = BattleFactory.trainer(db, StringName(id), party, party, {}, TestFixtures.rng(3))
		var lv: Array[int] = []
		for e: PokemonInstance in eng.state.side(BattleState.ENEMY).party:
			lv.append(e.level)
			assert_between(e.level, int(row["levels"][0]), int(row["levels"][1]), "%s no escala" % id)
		assert_eq(lv.size(), int(row["team_size"]))
		assert_eq(eng.state.prize_money, OverworldRules.prize(int(row["prize_per_level"]), lv), id)


func test_respawn_uses_last_center_or_start() -> void:
	var t: Dictionary = OverworldRules.respawn_target(p.world, cfg)
	assert_eq(t["map"], StringName(cfg["start"]["map"]))
	assert_eq(t["cell"], Vector2i(int(cfg["start"]["cell"][0]), int(cfg["start"]["cell"][1])))
	p.world.respawn = {"map": "algun_centro", "cell": [5, 8]}
	t = OverworldRules.respawn_target(p.world, cfg)
	assert_eq(t["map"], &"algun_centro")
	assert_eq(t["cell"], Vector2i(5, 8))


func test_defeated_trainers_survive_save_round_trip() -> void:
	OverworldRules.apply_battle_result(p, _npc("t1"), true, cfg)
	OverworldRules.apply_battle_result(p, {"id": "elegido", "kind": "elegido"}, false, cfg)
	p.world.set_flag(WorldState.item_flag("ruta3", "pocion"))
	var d: Dictionary = SaveCodec.migrate(JSON.parse_string(JSON.stringify(SaveCodec.encode(p, 1))))
	var r: PlayerState = SaveCodec.decode(d, db)
	assert_true(r.world.has_flag("defeated:t1"))
	assert_true(r.world.has_flag("elegido_met"))
	assert_true(r.world.has_flag("item:ruta3:pocion"))
	assert_eq(r.reputation, p.reputation)
	var grid := MapGrid.new(MapFixtures.map())
	var trainers: Array[Dictionary] = [{"id": "t1", "at": [3, 4], "facing": "up", "sight": 3}]
	assert_true(Sight.spotter(grid, trainers, Vector2i(3, 2), p.world).is_empty(), "derrotado cargado no ve")
