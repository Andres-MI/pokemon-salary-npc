extends GutTest
## Criterios 19 y 27: estado del jugador, Centro, premios y multas.

var real: GameData = GameData.from_disk()


func _player() -> PlayerState:
	return PlayerState.new_game(real, &"bug_catcher", &"f", &"caterpie", TestFixtures.rng(1))


func _out(outcome: BattleState.Outcome, wild: bool, prize: int = 0, pct: int = 0) -> BattleState:
	var st := BattleState.new()
	st.is_wild = wild
	st.outcome = outcome
	st.prize_money = prize
	st.fine_pct = pct
	return st


func test_new_game_start_values() -> void:
	var p: PlayerState = _player()
	assert_eq(p.money, 1000)
	assert_eq(p.item_count(&"poke_ball"), 8)
	assert_eq(p.item_count(&"potion"), 5)
	assert_eq(p.item_count(&"hyper_potion"), 0)
	assert_eq(p.party.size(), 1)
	assert_eq(p.party[0].level, 5)
	assert_eq(p.party[0].species_id, &"caterpie")


func test_money_never_negative() -> void:
	var p: PlayerState = _player()
	assert_false(p.add_money(-1001))
	assert_eq(p.money, 1000)
	assert_true(p.add_money(-1000))
	assert_eq(p.money, 0)


func test_use_item() -> void:
	var p: PlayerState = _player()
	assert_true(p.use_item(&"potion"))
	assert_eq(p.item_count(&"potion"), 4)
	assert_false(p.use_item(&"hyper_potion"))


func test_round_trip_through_json() -> void:
	var p: PlayerState = _player()
	p.reputation = 25
	p.party[0].hp = 7
	p.party[0].status = &"par"
	p.add_pokemon(PokemonInstance.create(real, &"pidgey", 3, TestFixtures.rng(1)), 1)  # a la caja
	var d: Dictionary = JSON.parse_string(JSON.stringify(p.to_dict()))
	var q: PlayerState = PlayerState.from_dict(d, real)
	assert_eq(q.money, p.money)
	assert_eq(q.reputation, 25)
	assert_eq(q.bag, p.bag)
	assert_eq(q.party.size(), 1)
	assert_eq(q.box.size(), 1)
	assert_eq(q.party[0].hp, 7)
	assert_eq(q.party[0].status, &"par")
	assert_eq(q.party[0].stats, p.party[0].stats)
	assert_eq(q.party[0].moves.size(), p.party[0].moves.size())
	assert_eq(q.party[0].moves[0].id, p.party[0].moves[0].id)
	assert_eq(q.trainer_team_limit(real), 3)


func test_capture_with_full_party_goes_to_box() -> void:
	var p: PlayerState = _player()
	for i: int in 5:
		p.add_pokemon(PokemonInstance.create(real, &"pidgey", 3, TestFixtures.rng(i)))
	assert_eq(p.party.size(), 6)
	var wild: PokemonInstance = PokemonInstance.create(real, &"rattata", 3, TestFixtures.rng(1))
	var st: BattleState = _out(BattleState.Outcome.CAPTURED, true)
	st.captured = wild
	var res: Dictionary = BattleOutcome.apply(st, p)
	assert_eq(res["captured"], "box")
	assert_eq(p.party.size(), 6)
	assert_eq(p.box, [wild] as Array[PokemonInstance])


func test_capture_with_room_joins_party() -> void:
	var p: PlayerState = _player()
	var st: BattleState = _out(BattleState.Outcome.CAPTURED, true)
	st.captured = PokemonInstance.create(real, &"rattata", 3, TestFixtures.rng(1))
	assert_eq(BattleOutcome.apply(st, p)["captured"], "party")
	assert_eq(p.party.size(), 2)


func test_prize_and_fines_use_floor() -> void:
	var p: PlayerState = _player()
	p.money = 1001
	BattleOutcome.apply(_out(BattleState.Outcome.WIN, false, 50 * 8), p)
	assert_eq(p.money, 1401)
	BattleOutcome.apply(_out(BattleState.Outcome.LOSE, false, 0, 25), p)
	assert_eq(p.money, 1401 - 350)  # floor(1401*25/100)=350
	p.money = 1001
	BattleOutcome.apply(_out(BattleState.Outcome.LOSE, true, 0, 10), p)
	assert_eq(p.money, 1001 - 100)
	p.money = 1000
	BattleOutcome.apply(_out(BattleState.Outcome.WIN, true), p)
	assert_eq(p.money, 1000)  # salvaje no da dinero
	BattleOutcome.apply(_out(BattleState.Outcome.RUN, true), p)
	assert_eq(p.money, 1000)


func test_pokecenter_cost() -> void:
	var cfg: Dictionary = real.battle_cfg()
	var r := TestFixtures.rng(1)
	var one: Array[PokemonInstance] = [PokemonInstance.create(real, &"pidgey", 3, r)]
	assert_eq(PokeCenter.cost(one, cfg), 50)  # max(50, 30)
	var two: Array[PokemonInstance] = [PokemonInstance.create(real, &"pidgey", 10, r), PokemonInstance.create(real, &"pidgey", 10, r)]
	assert_eq(PokeCenter.cost(two, cfg), 200)


func test_pokecenter_heals_and_charges() -> void:
	var p: PlayerState = _player()
	var mon: PokemonInstance = p.party[0]
	mon.hp = 1
	mon.status = &"brn"
	mon.moves[0].pp = 0
	var charged: int = PokeCenter.visit(p, real.battle_cfg())
	assert_eq(charged, 50)
	assert_eq(p.money, 950)
	assert_eq(mon.hp, mon.max_hp())
	assert_eq(mon.status, &"")
	assert_eq(mon.moves[0].pp, mon.moves[0].max_pp)


func test_pokecenter_without_money_heals_anyway_and_money_stays_zero() -> void:
	var p: PlayerState = _player()
	p.money = 20
	p.party[0].hp = 1
	var charged: int = PokeCenter.visit(p, real.battle_cfg())
	assert_eq(charged, 20)
	assert_eq(p.money, 0)
	assert_eq(p.party[0].hp, p.party[0].max_hp())
	PokeCenter.visit(p, real.battle_cfg())
	assert_eq(p.money, 0)


func test_game_state_autoload_wraps_player() -> void:
	GameState.new_game(&"bug_catcher", &"m", &"weedle")
	assert_eq(GameState.player.money, 0, "el kit inicial lo entrega la madre")
	GameState.player.grant_start_kit(DataDB.data)
	assert_eq(GameState.player.money, 1000)
	assert_eq(GameState.trainer_team_limit(), 2)
	watch_signals(GameState)
	assert_true(GameState.add_money(-100))
	assert_signal_emitted_with_parameters(GameState, "money_changed", [900])
	assert_false(GameState.add_money(-5000))
	var in_party: bool = GameState.add_pokemon(PokemonInstance.create(DataDB.data, &"pidgey", 3, TestFixtures.rng()))
	assert_true(in_party)
	var d: Dictionary = GameState.to_dict()
	GameState.from_dict(d)
	assert_eq(GameState.player.party.size(), 2)
	assert_eq(DataDB.species(&"pidgey")["name_es"], "Pidgey")
