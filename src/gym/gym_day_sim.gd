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


# ---------------------------------------------------------------- balance (headless)

## Simula `days` jornadas por reputacion con la MISMA cola, reparto, duelos e informe que el juego (GymDay).
## opts: {days: 30, seed: 1, type: "" (el 1o de GymRules.types), reputations: [0], helpers: [ids de perfil], upgrades: [ids],
##   level: 15 (nivel medio de tu equipo de gimnasio), leader_win_rate: -1 (>= 0: tu resultado por probabilidad) |
##   leader_profile: "prepared" (sim_profiles de elegidos.json: duelo real de tu equipo sintetico), open_days: 5 (jornadas/semana),
##   building: "" (el 1o de buildings.json; su alquiler semanal)}
## Devuelve {rows: [{rep, limit, challengers_day, arrived_day, fled_day, helper_fights_day, helper_win_rate, reach_leader_rate,
##   leader_fights_day, leader_win_rate, income_day, sponsor_day, rep_day, wages_week, rent_week, net_week}],
##   by_pair: {"rep|helper|challenger": {n, helper_wins}}}.
static func run_many(db: GameData, opts: Dictionary) -> Dictionary:
	var days: int = int(opts.get("days", 30))
	var seed_value: int = int(opts.get("seed", 1))
	var types: Array[StringName] = GymRules.types(db)
	var gym_type := StringName(opts.get("type", ""))
	if gym_type == &"":
		gym_type = types[0]
	var level: int = int(opts.get("level", 15))
	var win_rate: float = float(opts.get("leader_win_rate", -1.0))
	var profile_id: String = String(opts.get("leader_profile", "prepared"))
	var prof: Dictionary = db.elegidos_cfg().get("sim_profiles", {}).get(profile_id, {})
	var open_days: int = int(opts.get("open_days", 5))
	var buildings: Dictionary = db.buildings()
	var bid: String = String(opts.get("building", ""))
	if bid == "" and not buildings.is_empty():
		bid = String(buildings.keys()[0])
	var rent_week: int = int((buildings.get(bid, {}) as Dictionary).get("weekly_rent", 0))
	var rows: Array[Dictionary] = []
	var by_pair: Dictionary = {}
	for rep_v: Variant in opts.get("reputations", [0]):
		var rep: int = int(rep_v)
		var p := PlayerState.new()
		p.mc = McState.new_seeded(seed_value)
		p.reputation = rep
		p.gym.open = true
		p.gym.type = gym_type
		for up: Variant in opts.get("upgrades", []):
			p.gym.upgrades.append(StringName(up))
		var wages: int = 0
		for h_id: Variant in opts.get("helpers", []):
			var hp: Dictionary = db.helper_profile(StringName(h_id))
			p.gym.helpers.append({"uid": p.gym.next_helper_uid, "profile": String(h_id), "hired_day": 0, "wage_unpaid": 0,
				"seed": McSimulation.derive_seed(seed_value, "sim_helper:%d" % p.gym.next_helper_uid)})
			p.gym.next_helper_uid += 1
			wages += int(hp.get("wage", 0))
		var limit: int = GymRules.team_limit(db, rep)
		var t := {"ch": 0, "arr": 0, "fled": 0, "hf": 0, "hw": 0, "lf": 0, "lw": 0, "inc": 0, "spon": 0, "rep": 0}
		for day: int in days:
			var d: GymDay = GymDay.build(db, p, {"day": day, "rep": rep, "avg": level, "limit": limit, "size": limit, "visit": ""})
			for i: int in d.sim.size():
				var row: Dictionary = d.sim[i]
				if int(row["helper"]) < 0:
					continue
				t["hf"] += 1
				var won: bool = row["outcome"] == &"helper_won"
				if won:
					t["hw"] += 1
				var key: String = "%d|%s|%s" % [rep, p.gym.helpers[int(row["helper"])]["profile"], d.arrivals[i]["profile"]]
				var cell: Dictionary = by_pair.get(key, {"n": 0, "helper_wins": 0})
				cell["n"] += 1
				cell["helper_wins"] += 1 if won else 0
				by_pair[key] = cell
			var rng: RandomNumberGenerator = McSimulation.rng_for(seed_value, day, &"sim_leader")
			for i: int in d.leader_queue.size():
				var ch: Dictionary = d.leader_queue[i]
				var lwin: bool = rng.randf() < win_rate if win_rate >= 0.0 else _leader_duel(db, prof, ch, level, limit, seed_value, rng)
				d.leader_done[i] = true
				d.leader_won[i] = lwin
				t["lf"] += 1
				t["lw"] += 1 if lwin else 0
				var lkey: String = "%d|leader|%s" % [rep, ch["profile"]]
				var lcell: Dictionary = by_pair.get(lkey, {"n": 0, "helper_wins": 0})
				lcell["n"] += 1
				lcell["helper_wins"] += 1 if lwin else 0  # aqui "helper_wins" = victorias del lider
				by_pair[lkey] = lcell
			var r: Dictionary = d.report(db, p.gym)
			t["ch"] += int(r["queue"])
			t["arr"] += int(r["arrived"])
			t["fled"] += int(r["fled"])
			t["inc"] += int(r["income"])
			t["spon"] += int(r["sponsor"])
			t["rep"] += int(r["rep"])
		var dd: float = maxf(1.0, days)
		var income_day: float = t["inc"] / dd
		rows.append({"rep": rep, "limit": limit, "challengers_day": snappedf(t["ch"] / dd, 0.01), "arrived_day": snappedf(t["arr"] / dd, 0.01),
			"fled_day": snappedf(t["fled"] / dd, 0.01), "helper_fights_day": snappedf(t["hf"] / dd, 0.01),
			"helper_win_rate": snappedf(float(t["hw"]) / maxf(1.0, t["hf"]), 0.001),
			"reach_leader_rate": snappedf(float(t["lf"]) / maxf(1.0, t["arr"]), 0.001), "leader_fights_day": snappedf(t["lf"] / dd, 0.01),
			"leader_win_rate": snappedf(float(t["lw"]) / maxf(1.0, t["lf"]), 0.001), "income_day": snappedf(income_day, 0.1),
			"sponsor_day": snappedf(t["spon"] / dd, 0.1), "rep_day": snappedf(t["rep"] / dd, 0.01), "wages_week": wages, "rent_week": rent_week,
			"net_week": snappedf(income_day * open_days - wages - rent_week, 0.1)})
	return {"rows": rows, "by_pair": by_pair}


## Duelo del lider sintetico (equipo de McDuelSim.player_team del perfil) contra un retador; true = gana el lider.
static func _leader_duel(db: GameData, prof: Dictionary, ch: Dictionary, level: int, limit: int, seed_value: int,
		rng: RandomNumberGenerator) -> bool:
	var enemy: BattleSide = ChallengerGenerator.enemy_side(db, ch, ChallengerGenerator.side_rng(seed_value, ch))
	var etypes: Array = []
	for mon: PokemonInstance in enemy.party:
		etypes.append(mon.types(db))
	var mine: Array[PokemonInstance] = McDuelSim.player_team(db, prof, maxi(1, level + int(prof.get("level_delta", 0))), limit, rng, etypes)
	var my_ai: BattleAI = BattleAIFactory.make(&"typical_player", {"heal_below": float(prof.get("heal_below", 0.0))})
	var res: StringName = BattleSim.duel(db, mine, prof.get("items", {}), enemy, ChallengerGenerator.make_ai(ch.get("ai", {})), my_ai, rng,
		int(db.gym_cfg().get("sim", {}).get("max_turns", 60)))
	return res == &"win"
