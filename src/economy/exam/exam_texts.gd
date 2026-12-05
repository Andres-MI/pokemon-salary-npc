class_name ExamTexts
extends RefCounted
## Textos variables del examen (estatico, puro): multiplicadores, nombres y variables de dialogo.


## 0 -> "x0", 0.5 -> "x0,5", 1 -> "x1", 2 -> "x2".
static func mult_text(v: float) -> String:
	if is_equal_approx(v, roundf(v)):
		return "x%d" % int(roundf(v))
	return "x" + str(snappedf(v, 0.01)).replace(".", ",")


## Nombre del aspirante n (determinista por dia y posicion, sin RNG: el reanudar tras un combate lo repite).
static func aspirant_name(names: Array, day: int, n: int) -> String:
	if names.is_empty():
		return ""
	return String(names[posmod(day * 3 + n * 5, names.size())])


## Variables de una pregunta: atk, def, answer, n, total.
static func question_vars(q: Dictionary, n: int, total: int, type_name: Callable) -> Dictionary:
	var defs: Array[String] = []
	for t: Variant in q["def"]:
		defs.append(String(type_name.call(String(t))))
	return {"atk": String(type_name.call(String(q["atk"]))), "def": "/".join(defs), "answer": mult_text(float(q["answer"])),
		"n": n, "total": total}


## Variables del resultado de un aspirante: name, correct (marcas correctas del jugador), total, result.
static func result_vars(name: String, result: Dictionary, total: int, names_table: Dictionary) -> Dictionary:
	var key: String = "pass" if bool(result.get("declared_pass", false)) else "fail"
	return {"name": name, "correct": int(result.get("marked_correct", 0)), "total": total,
		"result": String(names_table.get("result", {}).get(key, ""))}


## Variables del recibo a partir de ExamShift.breakdown: base, perfect, wins, penalty, amount.
static func receipt_vars(b: Dictionary) -> Dictionary:
	return {"base": int(b.get("base", 0)), "perfect": int(b.get("perfect", 0)), "wins": int(b.get("wins", 0)),
		"penalty": int(b.get("penalty", 0)), "amount": int(b.get("total", 0))}
