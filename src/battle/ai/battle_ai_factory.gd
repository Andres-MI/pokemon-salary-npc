class_name BattleAIFactory
extends RefCounted
## Registro cerrado de estrategias de IA: id (de los JSON) + params -> BattleAI.
## "typical_player" = TrainerAI (con params opcionales), "wild" = WildAI, "mc" = McAI.

const STRATEGIES: Array[StringName] = [&"typical_player", &"wild", &"mc"]


static func is_known(strategy: StringName) -> bool:
	return STRATEGIES.has(strategy)


static func make(strategy: StringName, params: Dictionary = {}) -> BattleAI:
	match strategy:
		&"typical_player":
			var t := TrainerAI.new()
			t.params = params.duplicate()
			return t
		&"mc":
			return McAI.new(strategy, params.duplicate())
		_:
			return WildAI.new()
