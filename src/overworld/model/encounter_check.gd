class_name EncounterCheck
extends RefCounted
## Tirada de encuentro salvaje al pisar hierba alta (pura). cfg = data/balance/overworld.json.


static func chance(cfg: Dictionary, running: bool = false) -> float:
	return float(cfg.get("encounter_chance_run" if running else "encounter_chance_walk", 0.0))


static func roll(cfg: Dictionary, rng: RandomNumberGenerator, running: bool = false) -> bool:
	return rng.randf() < chance(cfg, running)
