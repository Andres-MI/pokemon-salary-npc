class_name BattleAI
extends RefCounted
## Estrategia de eleccion de accion del rival. Subclases: WildAI, TrainerAI.


func choose_action(state: BattleState, side: int, db: GameData, rng: RandomNumberGenerator) -> BattleAction:
	return BattleAction.fight(_random_move(state, side, rng))


## Indice de un movimiento con PP al azar; -1 (Forcejeo) si no queda ninguno.
func _random_move(state: BattleState, side: int, rng: RandomNumberGenerator) -> int:
	var usable: Array[int] = _usable_moves(state, side)
	if usable.is_empty():
		return -1
	return usable[rng.randi_range(0, usable.size() - 1)]


func _usable_moves(state: BattleState, side: int) -> Array[int]:
	var out: Array[int] = []
	var mon: PokemonInstance = state.side(side).mon()
	for i: int in mon.moves.size():
		if mon.moves[i].pp > 0:
			out.append(i)
	return out
