class_name WildAI
extends BattleAI
## Salvaje: movimiento al azar entre los de PP > 0.


func choose_action(state: BattleState, side: int, _db: GameData, rng: RandomNumberGenerator) -> BattleAction:
	return BattleAction.fight(_random_move(state, side, rng))
