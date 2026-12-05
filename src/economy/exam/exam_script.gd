class_name ExamScript
extends RefCounted
## Cutscene del turno de examen (estatico, puro). Como TrainerScript: la genera quien ejecuta el NPC.
## Comandos de nodos: exam_quiz{n}, rental_battle{n}, exam_pay (los ejecuta el runner del bloque B).


## Turno abierto: [say intro, (exam_quiz n, rental_battle n)*, exam_pay, say outro].
static func build(shift: ExamShift, cfg_exam: Dictionary) -> Array:
	var texts: Dictionary = cfg_exam.get("texts", {})
	var out: Array = [{"cmd": "say", "text": String(texts.get("intro", ""))}]
	for i: int in shift.aspirant_count():
		out.append({"cmd": "exam_quiz", "n": i})
		out.append({"cmd": "rental_battle", "n": i})
	out.append({"cmd": "exam_pay"})
	out.append({"cmd": "say", "text": String(texts.get("outro", ""))})
	return out


## Turno cerrado: [say motivo].
static func build_closed(availability: Dictionary) -> Array:
	return [{"cmd": "say", "text": String(availability.get("text", ""))}]
