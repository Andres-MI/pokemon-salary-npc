class_name CaptureCalc
extends RefCounted
## Formula de captura (puro).


## Valor 'a'. float porque los bonos de estado son 1.5.
static func a_value(target: PokemonInstance, catch_rate: int, ball_mult: float, cfg: Dictionary) -> float:
	var mx: int = target.max_hp()
	var hp: int = maxi(1, target.hp)
	var base: int = int(floor(float((3 * mx - 2 * hp) * catch_rate) * ball_mult / float(3 * mx)))
	var bonus: float = float(cfg.get("capture", {}).get("status_bonus", {}).get(String(target.status), 1.0))
	return float(base) * bonus


## Umbral 'b' de cada sacudida.
static func shake_threshold(a: float, cfg: Dictionary) -> int:
	var c: Dictionary = cfg.get("capture", {})
	return int(floor(float(c.get("numerator", 1048560)) / sqrt(sqrt(float(c.get("denominator", 16711680)) / a))))


## Numero de sacudidas superadas, 0..shakes (el maximo = capturado).
static func shake_checks(target: PokemonInstance, catch_rate: int, ball_mult: float, cfg: Dictionary, rng: RandomNumberGenerator) -> int:
	var c: Dictionary = cfg.get("capture", {})
	var shakes: int = int(c.get("shakes", 4))
	var a: float = a_value(target, catch_rate, ball_mult, cfg)
	if a >= float(c.get("auto_threshold", 255)):
		return shakes
	var b: int = shake_threshold(a, cfg)
	var passed: int = 0
	for i: int in shakes:
		if rng.randi_range(0, int(c.get("shake_max", 65535))) < b:
			passed += 1
		else:
			break
	return passed
