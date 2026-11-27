class_name ExpCalc
extends RefCounted
## Curvas de experiencia y ganancia de exp (puro).


## Exp total minima para el nivel n segun growth_rate (formulas en data/balance/exp_curves.json).
static func exp_for_level(growth_rate: StringName, level: int) -> int:
	var n: int = level
	var v: int = 0
	match String(growth_rate):
		"medium":
			v = n * n * n
		"fast":
			v = 4 * n * n * n / 5
		"slow":
			v = 5 * n * n * n / 4
		"medium_slow":
			v = 6 * n * n * n / 5 - 15 * n * n + 100 * n - 140
		"slow_then_very_fast":
			if n <= 50:
				v = n * n * n * (100 - n) / 50
			elif n <= 68:
				v = n * n * n * (150 - n) / 100
			elif n <= 98:
				v = n * n * n * ((1911 - 10 * n) / 3) / 500
			else:
				v = n * n * n * (160 - n) / 100
		"fast_then_very_slow":
			if n <= 15:
				v = n * n * n * ((n + 1) / 3 + 24) / 50
			elif n <= 35:
				v = n * n * n * (n + 14) / 50
			else:
				v = n * n * n * (n / 2 + 32) / 50
		_:
			v = n * n * n
	return maxi(0, v)


## Nivel correspondiente a una exp total (tope max_level).
static func level_for_exp(growth_rate: StringName, exp_total: int, max_level: int = 100) -> int:
	var lvl: int = 1
	while lvl < max_level and exp_for_level(growth_rate, lvl + 1) <= exp_total:
		lvl += 1
	return lvl


## Exp total que otorga derrotar a un rival (antes de repartir).
static func exp_gain(base_exp: int, level: int, is_trainer: bool, cfg: Dictionary) -> int:
	var e: Dictionary = cfg.get("exp", {})
	var amount: int = (base_exp * level) / int(e.get("divisor", 7))
	if is_trainer:
		amount = int(floor(amount * float(e.get("trainer_mult", 1.5))))
	return amount


## Reparto a partes iguales (floor, minimo 1).
static func share(total: int, participants: int) -> int:
	if participants <= 0:
		return 0
	return maxi(1, total / participants)
