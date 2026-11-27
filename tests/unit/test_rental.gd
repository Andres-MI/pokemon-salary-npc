extends GutTest
## Combate de alquiler: equipo del ayuntamiento, sin exp/dinero/capturas, sin tocar tu equipo.

var db: GameData = GameData.from_disk()
var cfg: Dictionary = db.exam()


func _party(levels: Array) -> Array[PokemonInstance]:
	var out: Array[PokemonInstance] = []
	for lv: int in levels:
		out.append(PokemonInstance.create(db, &"pidgey", lv, TestFixtures.rng(1)))
	return out


func test_rental_level_clamp_and_empty() -> void:
	var row: Dictionary = db.rental(&"ayuntamiento")
	assert_eq(BattleFactory.rental_level(row, _party([])), 5)
	assert_eq(BattleFactory.rental_level(row, _party([2, 3])), 5)
	assert_eq(BattleFactory.rental_level(row, _party([10, 11])), 11, "round(10,5)")
	assert_eq(BattleFactory.rental_level(row, _party([100, 100])), 100)


func test_rental_teams_and_levels() -> void:
	var party: Array[PokemonInstance] = _party([20, 20])
	for i: int in 20:
		var eng: BattleEngine = BattleFactory.rental(db, cfg, {"elegido": false}, party, TestFixtures.rng(i))
		assert_true(eng.state.rental)
		assert_eq(eng.state.side(0).party.size(), 3)
		assert_eq(eng.state.side(1).party.size(), 2)
		for p: PokemonInstance in eng.state.side(0).party:
			assert_eq(p.level, 20)
			assert_false(p.is_fainted())
		for p: PokemonInstance in eng.state.side(1).party:
			assert_between(p.level, 19, 20)
		var eg: BattleEngine = BattleFactory.rental(db, cfg, {"elegido": true}, party, TestFixtures.rng(i))
		assert_eq(eg.state.side(1).party.size(), 3)
		for p: PokemonInstance in eg.state.side(1).party:
			assert_eq(p.level, 22)
		assert_true(eg.state.side(0).bag.is_empty())


func test_player_party_untouched_and_not_shared() -> void:
	var party: Array[PokemonInstance] = _party([8])
	var before: String = JSON.stringify(party[0].to_dict())
	var eng: BattleEngine = BattleFactory.rental(db, cfg, {}, party, TestFixtures.rng(4))
	for p: PokemonInstance in eng.state.side(0).party:
		assert_ne(p, party[0])
	eng.state.side(0).party[0].hp = 1
	assert_eq(JSON.stringify(party[0].to_dict()), before)


func test_no_exp_when_foe_faints() -> void:
	var eng: BattleEngine = BattleFactory.rental(db, cfg, {}, _party([10]), TestFixtures.rng(6))
	eng.start()
	var mine: PokemonInstance = eng.state.side(0).mon()
	var exp_before: int = mine.exp
	eng.state.side(1).mon().hp = 0
	var events: Array[BattleEvent] = []
	eng._handle_faints(events)
	for e: BattleEvent in events:
		assert_ne(e.type, BattleEvent.Type.EXP_GAIN)
	assert_eq(mine.exp, exp_before)


func test_outcome_does_not_touch_money_or_team() -> void:
	var p := PlayerState.new()
	p.money = 500
	p.party = _party([7])
	var st := BattleState.new()
	st.is_wild = false
	st.rental = true
	st.prize_money = 999
	st.fine_pct = 50
	for o: BattleState.Outcome in [BattleState.Outcome.WIN, BattleState.Outcome.LOSE, BattleState.Outcome.CAPTURED]:
		st.outcome = o
		st.captured = PokemonInstance.create(db, &"pidgey", 3, TestFixtures.rng(1))
		var r: Dictionary = BattleOutcome.apply(st, p)
		assert_eq(r["money_delta"], 0)
		assert_eq(r["captured"], "")
	assert_eq(p.money, 500)
	assert_eq(p.party.size(), 1)
	assert_eq(p.box.size(), 0)
	assert_true(p.ledger.entries.is_empty())
