class_name StepResolver
extends RefCounted
## Que pasa al pisar una casilla (puro). Prioridad fija: warp > trigger > vision de entrenador > hierba alta.

enum Kind { NONE, WARP, SCRIPT, TRAINER, ENCOUNTER }


## Devuelve {"kind": Kind, ...}: WARP {warp}, SCRIPT {script, trigger}, TRAINER {trainer, distance, dir},
## ENCOUNTER {zone, slot}. `grace` = sin encuentro (primera casilla tras un warp o un combate).
static func resolve(map: MapData, grid: MapGrid, world: WorldState, cell: Vector2i, cfg: Dictionary,
		rng: RandomNumberGenerator, running: bool = false, grace: bool = false, slot_id: StringName = &"") -> Dictionary:
	var w: Dictionary = map.warp_at(cell)
	if not w.is_empty() and MapData.warp_open(w, world):
		return {"kind": Kind.WARP, "warp": w}
	for t: Dictionary in map.triggers_at(cell):
		var need: String = String(t.get("if_not_flag", ""))
		if need != "" and world.has_flag(need):
			continue
		var script: String = String(t.get("script", ""))
		if script != "":
			return {"kind": Kind.SCRIPT, "script": script, "trigger": t}
	var seen: Dictionary = Sight.spotter(grid, map.trainers, cell, world)
	if not seen.is_empty():
		return {"kind": Kind.TRAINER, "trainer": seen["trainer"], "distance": seen["distance"], "dir": seen["dir"]}
	if not grace and map.encounter_zone != &"" and map.is_tall_grass(cell) and EncounterCheck.roll(cfg, rng, running, slot_id):
		return {"kind": Kind.ENCOUNTER, "zone": map.encounter_zone, "slot": slot_id}
	return {"kind": Kind.NONE}
