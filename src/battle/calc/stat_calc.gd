class_name StatCalc
extends RefCounted
## Calculo de stats y etapas (puro). Sin IV/EV/naturaleza: IV fijo en cfg.iv, EV 0.

const STAT_KEYS: Array[StringName] = [&"hp", &"atk", &"def", &"spa", &"spd", &"spe"]


## base: base_stats de la especie. Devuelve {hp, atk, def, spa, spd, spe}.
static func compute(base: Dictionary, level: int, cfg: Dictionary) -> Dictionary:
	var iv: int = int(cfg.get("iv", 15))
	var out: Dictionary = {}
	for key: StringName in STAT_KEYS:
		var b: int = int(base.get(String(key), 1))
		var core: int = ((2 * b + iv) * level) / 100
		if key == &"hp":
			out[String(key)] = core + level + 10
		else:
			out[String(key)] = core + 5
	return out


## Multiplicador de etapa para atk/def/spa/spd/spe.
static func stage_multiplier(stage: int, cfg: Dictionary = {}) -> float:
	var lim: int = int(cfg.get("stage_max", 6))
	var n: int = clampi(stage, -lim, lim)
	if n >= 0:
		return (2.0 + n) / 2.0
	return 2.0 / (2.0 - n)


## Multiplicador de precision: etapa_precision - etapa_evasion.
static func accuracy_multiplier(acc_stage: int, eva_stage: int, cfg: Dictionary = {}) -> float:
	var lim: int = int(cfg.get("stage_max", 6))
	var n: int = clampi(acc_stage - eva_stage, -lim, lim)
	if n >= 0:
		return (3.0 + n) / 3.0
	return 3.0 / (3.0 - n)
