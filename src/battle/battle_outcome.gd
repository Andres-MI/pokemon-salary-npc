class_name BattleOutcome
extends RefCounted
## Aplica al jugador las consecuencias de un combate terminado (puro).


## Devuelve {"money_delta": int, "captured": "" | "party" | "box"}.
static func apply(state: BattleState, player: PlayerState) -> Dictionary:
	var result: Dictionary = {"money_delta": 0, "captured": ""}
	if state.rental:  # alquiler: no toca dinero ni equipo
		return result
	if state.gym_n >= 0:  # jornada del gimnasio: sin premio, sin multa; las capturas no existen contra entrenadores
		return result
	match state.outcome:
		BattleState.Outcome.WIN:
			if not state.is_wild:
				player.add_money(state.prize_money, &"prize", String(state.trainer_id))
				result["money_delta"] = state.prize_money
		BattleState.Outcome.LOSE:
			var fine: int = player.money * state.fine_pct / 100
			player.add_money(-fine, &"fine", String(state.trainer_id))
			result["money_delta"] = -fine
		BattleState.Outcome.CAPTURED:
			if state.captured != null:
				result["captured"] = "party" if player.add_pokemon(state.captured) else "box"
	return result
