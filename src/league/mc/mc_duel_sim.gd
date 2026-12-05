class_name McDuelSim
extends RefCounted
## Simulador de duelos Elegido/MC vs un jugador sintetico (puro salvo GameData). Usa el motor real
## (BattleEngine), BattleFactory.mc_enemy_side y BattleAIFactory: lo medido es lo jugado.
## Perfiles de jugador en data/balance/elegidos.json -> sim_profiles.


static func _type_score(db: GameData, sp_id: StringName, enemy_types: Array) -> float:
	if enemy_types.is_empty():
		return 0.0
	var total: float = 0.0
	for def_types: Variant in enemy_types:
		var best: float = 0.0
		for t: Variant in db.species(sp_id).get("types", []):
			best = maxf(best, db.type_multiplier(StringName(t), def_types as Array))
		total += best
	return total / enemy_types.size()


## Equipo del jugador: `limit` especies sin repetir con bst ~ bst_base + bst_per_level * nivel.
## `enemy_types` = [[tipos del rival 1], ...]; con profile.best_type se prefieren los que pegan fuerte a esos tipos.
static func player_team(db: GameData, profile: Dictionary, level: int, limit: int, rng: RandomNumberGenerator,
		enemy_types: Array = []) -> Array[PokemonInstance]:
	var cap: int = int(profile.get("bst_base", 250)) + int(profile.get("bst_per_level", 8)) * level
	var filt: Array = [{"min_bst": cap - int(profile.get("band", 90)), "max_bst": cap}]
	var out: Array[PokemonInstance] = []
	var picked: Array[StringName] = []
	for slot: int in limit:
		var pool: Array[StringName] = []
		for id: StringName in McTeamBuilder.candidates(db, filt):
			if not picked.has(id):
				pool.append(id)
		if pool.is_empty():  # nivel muy bajo/alto: el roster entero
			for id: StringName in McTeamBuilder.base_roster(db):
				if not picked.has(id):
					pool.append(id)
		if bool(profile.get("best_type", false)) and not enemy_types.is_empty():
			var scored: Array = []
			for id: StringName in pool:
				scored.append([_type_score(db, id, enemy_types), String(id)])
			scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or (a[0] == b[0] and a[1] < b[1]))
			var top: Array[StringName] = []
			for i: int in mini(5, scored.size()):
				top.append(StringName(scored[i][1]))
			pool = top
		var id: StringName = pool[rng.randi_range(0, pool.size() - 1)]
		picked.append(id)
		var mon: PokemonInstance = PokemonInstance.create(db, id, level, rng)
		McTeamBuilder.ensure_attacks(db, mon)
		out.append(mon)
	return out


## Un duelo hasta el final o `max_turns`: delega en BattleSim.duel (&"win" | &"lose" | &"timeout"; turnos en `turns[0]`).
static func duel(db: GameData, player: Array[PokemonInstance], bag: Dictionary, enemy: BattleSide, enemy_ai: BattleAI,
		player_ai: BattleAI, rng: RandomNumberGenerator, max_turns: int, turns: Array[int] = []) -> StringName:
	return BattleSim.duel(db, player, bag, enemy, enemy_ai, player_ai, rng, max_turns, turns)


## opts: {n, seed, archetypes: [ids], levels: [nivel medio esperado del jugador], limit, streaks: [..], medals: [1..7],
## profiles: [ids de sim_profiles], max_turns}. Devuelve {rows: [{archetype, medals, level, streak, profile, n, wins,
## losses, timeouts, win_rate, avg_turns, avg_enemy_level, enemy_size}]}.
static func run(db: GameData, opts: Dictionary) -> Dictionary:
	var cfg: Dictionary = db.elegidos_cfg()
	var profiles: Dictionary = cfg.get("sim_profiles", {})
	var n: int = int(opts.get("n", 100))
	var seed_value: int = int(opts.get("seed", 1))
	var limit: int = int(opts.get("limit", 3))
	var max_turns: int = int(opts.get("max_turns", cfg.get("sim_max_turns", 60)))
	var rows: Array[Dictionary] = []
	for arch_id: Variant in opts.get("archetypes", db.mc_ids()):
		var arch: Dictionary = db.mc(StringName(arch_id))
		for m: Variant in opts.get("medals", [1, 2, 3, 4, 5, 6, 7]):
			for level: Variant in opts.get("levels", [10]):
				for streak: Variant in opts.get("streaks", [0]):
					for prof_id: Variant in opts.get("profiles", ["prepared"]):
						var prof: Dictionary = profiles.get(String(prof_id), {})
						var row: Dictionary = {"archetype": String(arch_id), "medals": int(m), "level": int(level), "streak": int(streak),
							"profile": String(prof_id), "n": n, "wins": 0, "losses": 0, "timeouts": 0}
						var turns_sum: int = 0
						var lv_sum: int = 0
						var size_sum: int = 0
						for i: int in n:
							var salt := StringName("sim:%s:%d:%d:%d:%s" % [arch_id, m, level, streak, prof_id])
							var rng: RandomNumberGenerator = McSimulation.rng_for(seed_value, i, salt)
							var avg: int = int(level)
							var base: int = DifficultyModel.base_level(cfg, avg, int(m), int(streak))
							var enemy: BattleSide = BattleFactory.mc_enemy_side(db, arch, {"m": int(m), "base_level": base, "avg": avg,
								"limit": limit, "name": "sim"}, rng)
							var etypes: Array = []
							for mon: PokemonInstance in enemy.party:
								etypes.append(mon.types(db))
							var mine: Array[PokemonInstance] = player_team(db, prof, maxi(1, avg + int(prof.get("level_delta", 0))), limit, rng, etypes)
							var tr: Array[int] = [0]
							var player_ai: BattleAI = BattleAIFactory.make(&"typical_player",
								{"heal_below": float(prof.get("heal_below", 0.0))})
							var res: StringName = duel(db, mine, prof.get("items", {}), enemy, BattleFactory.mc_ai(db, StringName(arch_id)),
								player_ai, rng, max_turns, tr)
							match res:
								&"win":
									row["wins"] += 1
								&"lose":
									row["losses"] += 1
								_:
									row["timeouts"] += 1
							turns_sum += tr[0]
							lv_sum += BattleFactory.side_avg_level(enemy)
							size_sum += enemy.party.size()
						row["win_rate"] = snappedf(float(row["wins"]) / maxf(1.0, n), 0.001)
						row["avg_turns"] = snappedf(float(turns_sum) / maxf(1.0, n), 0.1)
						row["avg_enemy_level"] = snappedf(float(lv_sum) / maxf(1.0, n), 0.1)
						row["enemy_size"] = snappedf(float(size_sum) / maxf(1.0, n), 0.01)
						rows.append(row)
	return {"rows": rows}
