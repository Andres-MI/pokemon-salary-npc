class_name BattleEvent
extends RefCounted
## Evento de combate: tipo + datos. El texto se genera aparte (BattleMessages) a partir
## de data["key"] (clave en data/dialogue/battle_es.json) y sus parametros.

enum Type {
	MESSAGE, SEND_OUT, MOVE_USED, DAMAGE, HEAL, MISS, EFFECTIVENESS, CRIT, STATUS_SET,
	STATUS_CURED, VOLATILE, STAT_STAGE, FAINT, ITEM_USED, CAPTURE_SHAKE, CAPTURE_RESULT,
	RUN_RESULT, EXP_GAIN, LEVEL_UP, MOVE_LEARNED, MOVE_LEARN_PROMPT, EVOLUTION_READY,
	SWITCH_REQUIRED, BATTLE_END,
}

var type: Type = Type.MESSAGE
var data: Dictionary = {}


static func make(type_value: Type, data_value: Dictionary = {}) -> BattleEvent:
	var e := BattleEvent.new()
	e.type = type_value
	e.data = data_value
	return e


func key() -> String:
	return String(data.get("key", ""))
