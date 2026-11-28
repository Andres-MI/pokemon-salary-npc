class_name McAI
extends TrainerAI
## IA de Elegidos/MC: TrainerAI con `params` de data/mc (heal_below; las curas salen de la bolsa del MC).
## heal_below <= 0 = nunca cura aunque lleve objetos.
##
## Punto de extension: nuevas estrategias = nuevo id en BattleAIFactory + params, no subclases por arquetipo.

var strategy: StringName = &"mc"


func _init(strategy_value: StringName = &"mc", params_value: Dictionary = {}) -> void:
	strategy = strategy_value
	params = params_value
