class_name BattleSim
extends RefCounted
## Duelo headless con el motor real (BattleEngine), sin UI ni dinero. Lo usan McDuelSim (balance de Elegidos/MC)
## y GymDaySim (ayudantes vs retadores): lo medido es lo jugado.


## Un duelo hasta el final o `max_turns`. &"win" (gana el jugador) | &"lose" | &"timeout". Devuelve tambien los turnos en `turns[0]`.
static func duel(db: GameData, player: Array[PokemonInstance], bag: Dictionary, enemy: BattleSide, enemy_ai: BattleAI,
		player_ai: BattleAI, rng: RandomNumberGenerator, max_turns: int, turns: Array[int] = []) -> StringName:
	var state := BattleState.new()
	state.is_wild = false
	state.rental = true  # sin exp: los niveles no cambian durante el duelo
	state.trainer_id = &"sim"
	state.sides[BattleState.ENEMY] = enemy
	var me: BattleSide = state.side(BattleState.PLAYER)
	me.party = player
	me.bag = bag.duplicate()
	me.active = maxi(0, me.first_alive())
	var eng := BattleEngine.new(db, state, rng)
	eng.ai = enemy_ai
	eng.start()
	var guard: int = 0
	while not eng.is_over() and state.turn < max_turns and guard < max_turns * 4:
		guard += 1
		if me.pending_switch:
			eng.resolve_forced_switch(BattleState.PLAYER, me.first_alive())
			continue
		eng.resolve_turn_auto(player_ai.choose_action(state, BattleState.PLAYER, db, rng))
	if not turns.is_empty():
		turns[0] = state.turn
	match state.outcome:
		BattleState.Outcome.WIN:
			return &"win"
		BattleState.Outcome.LOSE:
			return &"lose"
	return &"timeout"
