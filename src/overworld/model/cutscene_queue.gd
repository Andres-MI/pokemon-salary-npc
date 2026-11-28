class_name CutsceneQueue
extends RefCounted
## Cola de comandos de un script de mapa (pura). Resuelve internamente set_flag, if_flag, if_won, if_lost, if_money, if_period, goto y label;
## el resto (say, move, battle...) se devuelve a quien lo ejecute con nodos.

const MAX_STEPS := 5000

var cmds: Array
var world: WorldState
var player: PlayerState = null  # opcional: habilita if_money / if_period
var cfg_calendar: Dictionary = {}
var index: int = 0  # siguiente comando a leer (sirve para reanudar tras un combate)
var errors: PackedStringArray = []
var _steps: int = 0


func _init(cmds_value: Array, world_value: WorldState, start: int = 0, player_value: PlayerState = null,
		cfg_calendar_value: Dictionary = {}) -> void:
	cmds = cmds_value
	world = world_value
	index = start
	player = player_value
	cfg_calendar = cfg_calendar_value


## Siguiente comando que necesita nodos, o {} al terminar.
func next() -> Dictionary:
	while index < cmds.size():
		_steps += 1
		if _steps > MAX_STEPS:
			errors.append("script en bucle")
			index = cmds.size()
			return {}
		var c: Dictionary = cmds[index]
		index += 1
		match String(c.get("cmd", "")):
			"set_flag":
				world.set_flag(String(c.get("flag", "")))
			"if_flag":
				if world.has_flag(String(c.get("flag", ""))):
					jump(String(c.get("goto", "")))
			"goto":
				jump(String(c.get("goto", "")))
			"if_won":
				if bool(world.last_battle.get("won", false)):
					jump(String(c.get("goto", "")))
			"if_lost":
				if bool(world.last_battle.get("lost", false)):
					jump(String(c.get("goto", "")))
			"if_money":  # salta si money >= amount
				if player != null and player.money >= int(c.get("amount", 0)):
					jump(String(c.get("goto", "")))
			"if_period":  # salta si la franja actual es `period` (id de calendar.json:slots)
				if player != null and String(player.calendar.slot_id(cfg_calendar)) == String(c.get("period", "")):
					jump(String(c.get("goto", "")))
			"label":
				pass
			_:
				return c
	return {}


## Salta a `label name`. Etiqueta inexistente: error y fin.
func jump(label_name: String) -> void:
	for i: int in cmds.size():
		var c: Dictionary = cmds[i]
		if String(c.get("cmd", "")) == "label" and String(c.get("name", "")) == label_name:
			index = i + 1
			return
	errors.append("etiqueta inexistente: %s" % label_name)
	index = cmds.size()


func is_done() -> bool:
	return index >= cmds.size()
