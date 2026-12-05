class_name ExamNpcScript
extends RefCounted
## Cutscene del NPC que reparte los turnos de examinador (estatico, puro). Igual que TrainerScript/ExamScript:
## la genera quien ejecuta el NPC (script "exam:<turno>") y se regenera igual al reanudar tras un combate.
## Comandos de nodos nuevos: civil_apply, shift_cancel (ademas de exam_quiz, rental_battle, exam_pay).

const PREFIX := "exam:"  # prefijo del script de un NPC ("exam:<turno>")


## avail = ExamShift.availability(...). Abierto: pregunta, entra a la sala, turno completo y vuelta.
## Cerrado: el motivo (o, sin solicitud, la oferta de la oposicion interina).
static func build(avail: Dictionary, cfg_exam: Dictionary, shift: ExamShift, who: String) -> Array:
	var texts: Dictionary = cfg_exam.get("texts", {})
	var closed: Dictionary = cfg_exam.get("closed_texts", {})
	var reason: String = String(avail.get("reason", ""))
	if reason == "":
		return _open(cfg_exam, shift)
	if reason == "not_applied":
		return [_say(String(closed.get("no_access", "")), who),
			{"cmd": "ask", "text": String(closed.get("not_applied", "")), "yes": "si", "no": "fin"},
			{"cmd": "label", "name": "si"}, {"cmd": "civil_apply"}, _say(String(texts.get("applied", "")), who),
			{"cmd": "label", "name": "fin"}]
	return [_say(String(avail.get("text", "")), who)]


static func _say(text: String, who: String) -> Dictionary:
	var c: Dictionary = {"cmd": "say", "text": text}
	if who != "":
		c["who"] = who
	return c


static func _warp(spot: Dictionary, map_key: String = "map") -> Dictionary:
	var at: Array = spot.get("at", [0, 0])
	return {"cmd": "warp", "to": String(spot.get(map_key, "")), "to_at": at, "facing": String(spot.get("facing", "up"))}


static func _open(cfg_exam: Dictionary, shift: ExamShift) -> Array:
	if shift == null:
		return []
	var room: Dictionary = cfg_exam.get("room", {})
	var out: Array = [{"cmd": "ask", "text": String(cfg_exam.get("texts", {}).get("start", "")), "yes": "go", "no": "cancel"},
		{"cmd": "label", "name": "go"}, _warp(room)]
	out.append_array(ExamScript.build(shift, cfg_exam))
	out.append(_warp(room.get("leave", {})))
	out.append_array([{"cmd": "goto", "goto": "fin"}, {"cmd": "label", "name": "cancel"}, {"cmd": "shift_cancel"},
		{"cmd": "label", "name": "fin"}])
	return out
