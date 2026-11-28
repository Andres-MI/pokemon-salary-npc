class_name ExamQuiz
extends RefCounted
## Preguntas del examen de tipos (estatico, puro, RNG inyectable). Todo sale de types.json (chart).

const ANSWERS: Array[float] = [0.0, 0.5, 1.0, 2.0]


## n preguntas [{atk: StringName, def: Array[StringName], answer: float (la del aspirante), truth: float}].
## La respuesta verdadera sale de db.type_multiplier; `skill` = prob. de que el aspirante acierte
## (si falla, otra respuesta distinta de ANSWERS). cfg_exam.multiplier_weights fija el objetivo.
static func generate(db: GameData, cfg_exam: Dictionary, skill: float, rng: RandomNumberGenerator, n: int = -1) -> Array[Dictionary]:
	var count: int = n if n >= 0 else int(cfg_exam.get("questions_per_aspirant", 5))
	var pairs: Dictionary = _pairs_by_value(db)
	var weights: Dictionary = cfg_exam.get("multiplier_weights", {})
	var out: Array[Dictionary] = []
	for i: int in count:
		var target: float = _pick_target(weights, pairs, rng)
		var pool: Array = pairs[target]
		var pair: Array = pool[rng.randi_range(0, pool.size() - 1)]
		var atk: StringName = StringName(pair[0])
		var def: Array[StringName] = [StringName(pair[1])]
		var truth: float = db.type_multiplier(atk, def)
		var answer: float = truth
		if rng.randf() >= skill:
			var wrong: Array[float] = []
			for a: float in ANSWERS:
				if not is_equal_approx(a, truth):
					wrong.append(a)
			answer = wrong[rng.randi_range(0, wrong.size() - 1)]
		out.append({"atk": atk, "def": def, "answer": answer, "truth": truth})
	return out


## Resultado de un aspirante. verdicts[i] = true si el jugador marco "Correcta".
## -> {marked_correct, real_correct, marks_right, declared_pass, real_pass, perfect, wrong_pass}
static func score(questions: Array[Dictionary], verdicts: Array[bool], pass_threshold: int = 3) -> Dictionary:
	var marked: int = 0
	var real: int = 0
	var right: int = 0
	for i: int in questions.size():
		var is_real: bool = is_equal_approx(float(questions[i]["answer"]), float(questions[i]["truth"]))
		var v: bool = verdicts[i] if i < verdicts.size() else false
		marked += int(v)
		real += int(is_real)
		right += int(v == is_real)
	var declared: bool = marked >= pass_threshold
	var real_pass: bool = real >= pass_threshold
	return {"marked_correct": marked, "real_correct": real, "marks_right": right,
		"declared_pass": declared, "real_pass": real_pass,
		"perfect": right == questions.size() and not questions.is_empty(),
		"wrong_pass": declared and not real_pass}


## {multiplicador: [[atk, def], ...]} con claves ordenadas (determinista) solo para valores de ANSWERS.
static func _pairs_by_value(db: GameData) -> Dictionary:
	var chart: Dictionary = db.type_chart()
	var atks: Array = chart.keys()
	atks.sort()
	var out: Dictionary = {}
	for a: String in atks:
		var row: Dictionary = chart[a]
		var defs: Array = row.keys()
		defs.sort()
		for d: String in defs:
			var v: float = float(row[d])
			for ans: float in ANSWERS:
				if is_equal_approx(v, ans):
					if not out.has(ans):
						out[ans] = []
					(out[ans] as Array).append([a, d])
	return out


## Sortea el multiplicador objetivo por pesos (solo valores con algun par; si no, cualquiera con pares).
static func _pick_target(weights: Dictionary, pairs: Dictionary, rng: RandomNumberGenerator) -> float:
	var keys: Array = weights.keys()
	keys.sort_custom(func(a: Variant, b: Variant) -> bool: return float(a) < float(b))
	var total: float = 0.0
	for k: Variant in keys:
		if pairs.has(float(k)):
			total += float(weights[k])
	if total <= 0.0:
		var avail: Array = pairs.keys()
		avail.sort()
		return float(avail[0])
	var r: float = rng.randf() * total
	var last: float = 1.0
	for k: Variant in keys:
		if not pairs.has(float(k)):
			continue
		last = float(k)
		r -= float(weights[k])
		if r < 0.0:
			return last
	return last
