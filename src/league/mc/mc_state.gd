class_name McState
extends RefCounted
## Estado guardable de los Elegidos/MC (puro). Todo lo demas (ciclo, arquetipo, nombre, equipo) se
## deriva de (rng_seed, day_index): aqui solo lo que el jugador ha hecho. Clave del save: `elegidos`.

var rng_seed: int = 0
var losses_streak: int = 0  # derrotas seguidas contra Elegido/MC (compensa el nivel, oculto)
var visits_done: Array[String] = []  # visit_id de visitas ya resueltas (solo ciclos recientes)
var results: Dictionary = {}  # visit_id -> "win" | "loss" | "missed" (ciclos aun sin cerrar)
var history: Array[Dictionary] = []  # [{cycle, archetype, name, medals, crowned, results}]
var rep_cycle: Dictionary = {"cycle": 0, "gained": 0}  # reputacion ganada contra MC en ese ciclo
var _arch_cache: Dictionary = {}  # cycle -> arquetipo del Elegido (transitorio)


static func new_seeded(seed_value: int) -> McState:
	var s := McState.new()
	s.rng_seed = seed_value
	return s


func is_done(visit_id: String) -> bool:
	return visits_done.has(visit_id)


func to_dict() -> Dictionary:
	return {"seed": rng_seed, "losses_streak": losses_streak, "visits_done": visits_done.duplicate(),
		"results": results.duplicate(), "history": history.duplicate(true), "rep_cycle": rep_cycle.duplicate()}


static func from_dict(d: Dictionary) -> McState:
	var s := McState.new()
	s.rng_seed = int(d.get("seed", 0))
	s.losses_streak = maxi(0, int(d.get("losses_streak", 0)))
	for v: Variant in d.get("visits_done", []):
		s.visits_done.append(String(v))
	for k: Variant in d.get("results", {}):
		s.results[String(k)] = String(d["results"][k])
	for h: Variant in d.get("history", []):
		var row: Dictionary = (h as Dictionary).duplicate(true)
		row["cycle"] = int(row.get("cycle", 0))
		row["medals"] = int(row.get("medals", 0))
		s.history.append(row)
	var rc: Dictionary = d.get("rep_cycle", {})
	s.rep_cycle = {"cycle": int(rc.get("cycle", 0)), "gained": int(rc.get("gained", 0))}
	return s
