class_name TrainerScript
extends RefCounted
## Genera (puro) la cutscene de un entrenador con linea de vision a partir de su entrada en el mapa.


## `steps` = casillas que camina hasta quedar junto al jugador (0 = ya esta adyacente o le hablan).
## entry: {id, trainer, before, defeat}. Perder salta el dialogo de derrota.
static func build(entry: Dictionary, steps: int, alert: bool = true) -> Array:
	var id: String = String(entry.get("id", ""))
	var out: Array = []
	if alert:
		out.append({"cmd": "alert", "who": id})
	if steps > 0:
		out.append({"cmd": "approach", "who": id, "steps": steps})
	out.append({"cmd": "say", "text": String(entry.get("before", "")), "who": id})
	out.append({"cmd": "battle", "trainer": String(entry.get("trainer", "")), "id": id, "kind": "trainer"})
	out.append({"cmd": "if_lost", "goto": "end"})
	if String(entry.get("defeat", "")) != "":
		out.append({"cmd": "say", "text": String(entry.get("defeat", "")), "who": id})
	out.append({"cmd": "label", "name": "end"})
	return out
