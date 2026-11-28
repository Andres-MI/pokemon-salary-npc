class_name GymDaySim
extends RefCounted
## Combates ayudante-vs-retador de una jornada (estatico, puro, sin UI) con el motor real (BattleSim.duel) y la IA
## de cada bando. Determinista por (semilla, dia, retador). Copias nuevas siempre: nada tuyo se toca.


## Reparto: el retador i (en orden de llegada) va al ayudante activo i // cap; sin ayudante libre = -1 (te toca a ti).
## Devuelve el indice dentro de `active_count` ayudantes (0-based) o -1.
static func helper_for(arrival_index: int, active_count: int, cap: int) -> int:
	var h: int = arrival_index / maxi(1, cap)
	return h if h < active_count else -1


## Un duelo ayudante vs retador. Devuelve {outcome: &"helper_won"|&"helper_lost", turns}. Empate (tope de turnos) = gana el ayudante.
static func duel(db: GameData, gym_type: StringName, helper: Dictionary, ch: Dictionary, seed_value: int, avg: int,
		leader_size: int) -> Dictionary:
	var prof: Dictionary = db.helper_profile(StringName(helper["profile"]))
	var team: Array[PokemonInstance] = ChallengerGenerator.helper_team(db, gym_type, helper, avg, leader_size)
	var enemy: BattleSide = ChallengerGenerator.enemy_side(db, ch, ChallengerGenerator.side_rng(seed_value, ch))
	var ai_cfg: Dictionary = prof.get("ai", {})
	var bag: Dictionary = (ai_cfg.get("items", {}) as Dictionary).duplicate()
	var rng: RandomNumberGenerator = McSimulation.rng_for(seed_value, int(ch.get("day", 0)), StringName("gym_duel:" + String(ch["id"])))
	var turns: Array[int] = [0]
	var res: StringName = BattleSim.duel(db, team, bag, enemy, ChallengerGenerator.make_ai(ch.get("ai", {})),
		ChallengerGenerator.make_ai(ai_cfg), rng, int(db.gym_cfg().get("sim", {}).get("max_turns", 60)), turns)
	return {"outcome": &"helper_lost" if res == &"lose" else &"helper_won", "turns": turns[0]}


## Resuelve la cola que llega: por retador {id, helper: indice en gym.helpers (-1 = sin ayudante), outcome:
## &"helper_won" | &"helper_lost" | &"leader", turns}. `leader_size` = tamano de tu equipo de gimnasio; `avg` = su nivel medio.
static func resolve(db: GameData, gym: GymState, seed_value: int, arrivals: Array[Dictionary], avg: int, leader_size: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var active: Array[Dictionary] = gym.active_helpers()
	var cap: int = int(db.gym_cfg().get("cap_per_helper", 2))
	for i: int in arrivals.size():
		var ch: Dictionary = arrivals[i]
		var h: int = helper_for(i, active.size(), cap)
		if h < 0:
			out.append({"id": ch["id"], "helper": -1, "outcome": &"leader", "turns": 0})
			continue
		var helper: Dictionary = active[h]
		var r: Dictionary = duel(db, gym.type, helper, ch, seed_value, avg, leader_size)
		out.append({"id": ch["id"], "helper": gym.helper_index(int(helper["uid"])), "outcome": r["outcome"], "turns": r["turns"]})
	return out
