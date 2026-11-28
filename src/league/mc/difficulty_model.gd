class_name DifficultyModel
extends RefCounted
## Dificultad de Elegidos/MC (pura). cfg = data/balance/elegidos.json.


## Media (floor) de los niveles de los `limit` mejores del equipo apto. Sin aptos: `empty_avg`.
static func average_level(able_levels: Array, limit: int, empty_avg: int = 5) -> int:
	var lv: Array = able_levels.duplicate()
	lv.sort()
	lv.reverse()
	lv = lv.slice(0, maxi(1, limit))
	if lv.is_empty():
		return empty_avg
	var sum: int = 0
	for x: Variant in lv:
		sum += int(x)
	return sum / lv.size()


## Niveles de los Pokemon no caidos de un equipo.
static func able_levels(party: Array[PokemonInstance]) -> Array[int]:
	var out: Array[int] = []
	for p: PokemonInstance in party:
		if not p.is_fainted():
			out.append(p.level)
	return out


## Banda de medallas 1..7.
static func band(medals: int) -> int:
	return clampi(medals, 1, 7)


static func compensation(cfg: Dictionary, streak: int) -> int:
	return mini(maxi(0, streak) * int(cfg.get("comp_per_loss", 1)), int(cfg.get("comp_max", 3)))


## B = clamp(avg + delta[m-1] - comp, min_level, cap).
static func base_level(cfg: Dictionary, avg: int, medals: int, streak: int) -> int:
	var delta: Array = cfg.get("delta", [0])
	var d: int = int(delta[clampi(band(medals) - 1, 0, delta.size() - 1)])
	return clampi(avg + d - compensation(cfg, streak), int(cfg.get("min_level", 3)), int(cfg.get("cap", 50)))


## Nivel de un Pokemon: clamp(B + level_mod, min, min(cap, avg + band_max)).
static func mon_level(cfg: Dictionary, base: int, level_mod: int, avg: int) -> int:
	var lo: int = int(cfg.get("min_level", 3))
	var hi: int = maxi(lo, mini(int(cfg.get("cap", 50)), avg + int(cfg.get("band_max", 5))))
	return clampi(base + level_mod, lo, hi)


## Tamano del equipo: "limit" -> limit; entero -> fijo (siempre); +1 con m >= size_plus_from_medals (max limit+1).
static func team_size(team_rule: Dictionary, limit: int, medals: int) -> int:
	var size: Variant = team_rule.get("size", "limit")
	if size is int or size is float:
		return maxi(1, int(size))
	var n: int = maxi(1, limit)
	if band(medals) >= int(team_rule.get("size_plus_from_medals", 99)):
		n += 1
	return n


static func next_streak(streak: int, won: bool) -> int:
	return 0 if won else streak + 1


## floor(prize_per_level * nivel medio rival * prize_mult).
static func prize(cfg: Dictionary, avg_enemy_level: int, prize_mult: float) -> int:
	return int(floorf(float(cfg.get("prize_per_level", 50)) * float(avg_enemy_level) * prize_mult))
