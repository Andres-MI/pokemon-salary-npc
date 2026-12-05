class_name StatusRules
extends RefCounted
## Reglas de estados persistentes y confusion (puro, parametrizado por cfg.status).


static func _scfg(cfg: Dictionary) -> Dictionary:
	return cfg.get("status", {})


static func is_status(id: StringName, cfg: Dictionary) -> bool:
	return _scfg(cfg).get("immunities", {}).has(String(id)) or id == &"slp"


## Se puede aplicar: sin estado previo e inmunidad de tipo respetada.
static func can_apply(status: StringName, target: PokemonInstance, target_types: Array, cfg: Dictionary) -> bool:
	if target.status != &"" or target.is_fainted():
		return false
	var imm: Array = _scfg(cfg).get("immunities", {}).get(String(status), [])
	for t: Variant in target_types:
		if imm.has(String(t)):
			return false
	return true


static func apply(status: StringName, target: PokemonInstance, rng: RandomNumberGenerator, cfg: Dictionary) -> void:
	target.status = status
	target.status_counter = 0
	if status == &"slp":
		var r: Array = _scfg(cfg).get("slp_turns", [1, 3])
		target.status_counter = rng.randi_range(int(r[0]), int(r[1]))


## Multiplicador de velocidad por estado.
static func speed_mult(mon: PokemonInstance, cfg: Dictionary) -> float:
	if mon.status == &"par":
		return float(_scfg(cfg).get("par_speed_mult", 0.5))
	return 1.0


## Dano de fin de turno (0 si no aplica). tox incrementa su contador.
static func end_of_turn_damage(mon: PokemonInstance, cfg: Dictionary) -> int:
	var s: Dictionary = _scfg(cfg)
	var mx: int = mon.max_hp()
	match String(mon.status):
		"brn":
			var f: Array = s.get("brn_damage", [1, 16])
			return maxi(1, mx * int(f[0]) / int(f[1]))
		"psn":
			var f2: Array = s.get("psn_damage", [1, 8])
			return maxi(1, mx * int(f2[0]) / int(f2[1]))
		"tox":
			mon.status_counter += 1
			return maxi(1, mx * mon.status_counter / int(s.get("tox_denominator", 16)))
	return 0


## Comprueba si puede actuar por par/slp/frz. Devuelve {"can_act": bool, "key": String, "cured": bool}.
## key: mensaje (vacio si actua normal); cured: el estado se ha quitado en esta comprobacion.
static func check_can_act(mon: PokemonInstance, rng: RandomNumberGenerator, cfg: Dictionary) -> Dictionary:
	var s: Dictionary = _scfg(cfg)
	match String(mon.status):
		"par":
			if rng.randf() < float(s.get("par_skip_chance", 0.25)):
				return {"can_act": false, "key": "fully_paralyzed", "cured": false}
		"slp":
			if mon.status_counter > 0:
				mon.status_counter -= 1
				return {"can_act": false, "key": "is_asleep", "cured": false}
			mon.status = &""
			return {"can_act": true, "key": "woke_up", "cured": true}
		"frz":
			if rng.randf() < float(s.get("frz_thaw_chance", 0.2)):
				mon.status = &""
				return {"can_act": true, "key": "thawed", "cured": true}
			return {"can_act": false, "key": "is_frozen", "cured": false}
	return {"can_act": true, "key": "", "cured": false}


static func roll_confusion_turns(rng: RandomNumberGenerator, cfg: Dictionary) -> int:
	var r: Array = _scfg(cfg).get("confusion_turns", [2, 5])
	return rng.randi_range(int(r[0]), int(r[1]))


## true si se golpea a si mismo.
static func confusion_self_hit(rng: RandomNumberGenerator, cfg: Dictionary) -> bool:
	var f: Array = _scfg(cfg).get("confusion_self_chance", [1, 3])
	return rng.randi_range(1, int(f[1])) <= int(f[0])
