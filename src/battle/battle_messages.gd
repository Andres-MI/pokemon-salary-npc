class_name BattleMessages
extends RefCounted
## Convierte un BattleEvent en texto con las plantillas de data/dialogue/battle_es.json.
## Los parametros ({name}, {move}, {n}, ...) vienen ya en name_es dentro de event.data.


static func text(e: BattleEvent, templates: Dictionary) -> String:
	var key: String = e.key()
	if key == "":
		return ""
	var tpl: String = String(templates.get("messages", {}).get(key, ""))
	if tpl == "":
		return ""
	var out: String = tpl
	for k: Variant in e.data.keys():
		var token: String = "{%s}" % String(k)
		if out.contains(token):
			var val: String = str(e.data[k])
			if String(k) == "stat":
				val = String(templates.get("stats", {}).get(val, val))
			out = out.replace(token, val)
	return out
