class_name ExamShift
extends RefCounted
## Turno de funcionario examinador (puro, transitorio: no se guarda). cfg_exam = data/exam/exam.json.
## Cada aspirante: {elegido, skill, sprite, questions, result, won}.

var shift_id: StringName = &""
var aspirants: Array[Dictionary] = []
var battles_done: int = 0


## Sortea aspirantes (1 o 2; como mucho 1 Elegido) y sus preguntas.
## `mc` (McSimulation.exam_context): {app: visita del Elegido -> sustituye al primer aspirante, skin: MC solo piel
## con prob. skin_chance por aspirante (max. 1)}. Sin `mc`, el Elegido sale por exam.json elegido_chance (legado).
static func start(db: GameData, cfg_exam: Dictionary, rng: RandomNumberGenerator, mc: Dictionary = {}) -> ExamShift:
	var s := ExamShift.new()
	s.shift_id = StringName(cfg_exam.get("shift_id", ""))
	var count: int = 2 if rng.randf() < float(cfg_exam.get("aspirants_two_chance", 0.4)) else 1
	var skill_range: Array = cfg_exam.get("skill_range", [0.4, 0.9])
	var sprites: Array = cfg_exam.get("aspirant", {}).get("sprites", [])
	var has_elegido: bool = false
	var app: Dictionary = mc.get("app", {})
	var skin: Dictionary = mc.get("skin", {})
	var skin_used: bool = false
	for i: int in count:
		var elegido: bool = not has_elegido and rng.randf() < float(cfg_exam.get("elegido_chance", 0.15))
		var skill: float = 1.0 if elegido else rng.randf_range(float(skill_range[0]), float(skill_range[1]))
		var sprite: String = String(sprites[rng.randi_range(0, sprites.size() - 1)]) if not sprites.is_empty() else ""
		var extra: Dictionary = {}
		if i == 0 and not app.is_empty():
			elegido = true
			skill = float(app.get("exam_skill", 1.0))
			sprite = String(app.get("sprite", sprite))
			extra = {"mc_app": app, "name": String(app.get("name", ""))}
		elif not skin.is_empty() and not skin_used and not has_elegido and rng.randf() < float(mc.get("skin_chance", 0.0)):
			skin_used = true
			skill = float(skin.get("exam_skill", skill))
			sprite = String(skin.get("sprite", sprite))
			extra = {"mc_skin": String(skin.get("visit_id", "")), "name": String(skin.get("name", ""))}
		has_elegido = has_elegido or elegido
		var row: Dictionary = {"elegido": elegido, "skill": skill, "sprite": sprite,
			"questions": ExamQuiz.generate(db, cfg_exam, skill, rng), "result": {}, "won": false}
		row.merge(extra)
		s.aspirants.append(row)
	return s


func aspirant_count() -> int:
	return aspirants.size()


func questions(i: int) -> Array[Dictionary]:
	return aspirants[i]["questions"]


## Guarda las marcas del jugador para el aspirante i y devuelve el resultado (ExamQuiz.score).
func record_quiz(i: int, verdicts: Array[bool], cfg_exam: Dictionary) -> Dictionary:
	var r: Dictionary = ExamQuiz.score(questions(i), verdicts, int(cfg_exam.get("pass_threshold", 3)))
	aspirants[i]["result"] = r
	return r


## Resultado del combate del aspirante en curso (el siguiente sin combatir).
func record_battle(won: bool) -> void:
	if battles_done < aspirants.size():
		aspirants[battles_done]["won"] = won
	battles_done += 1


func quiz_score() -> int:
	var n: int = 0
	for a: Dictionary in aspirants:
		n += int((a["result"] as Dictionary).get("marks_right", 0))
	return n


func quiz_total() -> int:
	var n: int = 0
	for a: Dictionary in aspirants:
		n += (a["questions"] as Array).size()
	return n


func wins() -> int:
	var n: int = 0
	for a: Dictionary in aspirants:
		n += int(bool(a["won"]))
	return n


## Desglose {base, perfect, wins, penalty, total}; total >= 0.
func breakdown(cfg_exam: Dictionary) -> Dictionary:
	var pay: Dictionary = cfg_exam.get("pay", {})
	var perfect: int = 0
	var wins_pay: int = 0
	var penalty: int = 0
	for a: Dictionary in aspirants:
		var r: Dictionary = a["result"]
		if bool(r.get("perfect", false)):
			perfect += int(pay.get("perfect_bonus", 0))
		if bool(a["won"]):
			wins_pay += int(pay.get("elegido_win_bonus", 0)) if bool(a["elegido"]) else int(pay.get("win_bonus", 0))
		if bool(r.get("wrong_pass", false)):
			penalty += int(pay.get("wrong_pass_penalty", 0))
	var base: int = int(pay.get("base", 0))
	return {"base": base, "perfect": perfect, "wins": wins_pay, "penalty": penalty,
		"total": maxi(0, base + perfect + wins_pay - penalty)}


func pay(cfg_exam: Dictionary) -> int:
	return int(breakdown(cfg_exam)["total"])


## Disponibilidad ahora mismo -> {open: bool, reason: String, text: String}. reason vacia si abierto;
## si no: gym_open, no_access, not_applied, pending, closed_day, night, done_today. text = id de dialogo.
static func availability(p: PlayerState, cfg_exam: Dictionary, cfg_cal: Dictionary, _shift_id: StringName = &"") -> Dictionary:
	var reason: String = ""
	var day: int = p.calendar.day_index
	if p.gym.open:  # con tu gimnasio abierto el Ayuntamiento ya no te necesita (dlg_jefe_convalidado)
		reason = "gym_open"
	elif not p.world.has_flag("free_movement"):
		reason = "no_access"
	elif not p.world.has_flag("civil_applied"):
		reason = "not_applied"
	elif day < p.counter("civil_start_day", 0):
		reason = "pending"
	elif p.calendar.is_closed(String(cfg_exam.get("work_building", "")), cfg_cal):
		reason = "closed_day"
	elif not (cfg_exam.get("open_slots", []) as Array).has(String(p.calendar.slot_id(cfg_cal))):
		reason = "night"
	elif p.counter("work_done_day", -1) == day:
		reason = "done_today"
	return {"open": reason == "", "reason": reason, "text": String(cfg_exam.get("closed_texts", {}).get(reason, ""))}
