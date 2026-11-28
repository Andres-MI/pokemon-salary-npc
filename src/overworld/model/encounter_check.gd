class_name EncounterCheck
extends RefCounted
## Tirada de encuentro salvaje al pisar hierba alta (pura). cfg = data/balance/overworld.json.


## `slot_id` = franja del dia; cfg.encounter_slot_mult[slot] (opcional, 1.0 por defecto) escala la probabilidad.
static func chance(cfg: Dictionary, running: bool = false, slot_id: StringName = &"") -> float:
	var base: float = float(cfg.get("encounter_chance_run" if running else "encounter_chance_walk", 0.0))
	return base * float(cfg.get("encounter_slot_mult", {}).get(String(slot_id), 1.0))


static func roll(cfg: Dictionary, rng: RandomNumberGenerator, running: bool = false, slot_id: StringName = &"") -> bool:
	return rng.randf() < chance(cfg, running, slot_id)
