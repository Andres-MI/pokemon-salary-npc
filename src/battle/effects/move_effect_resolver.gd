class_name MoveEffectResolver
extends RefCounted
## Aplica los campos de efecto de moves.json (un handler por campo, no por movimiento):
## drain, recoil, heal, status, volatile_status, boosts, self_boosts, secondary.
## Los campos no soportados se ignoran (volatiles desconocidos, carga, clima...).

var db: GameData
var rng: RandomNumberGenerator
var cfg: Dictionary
## true si el ultimo apply() produjo algun efecto visible (para "¡Pero no pasó nada!").
var applied: bool = false


func _init(db_value: GameData, rng_value: RandomNumberGenerator) -> void:
	db = db_value
	rng = rng_value
	cfg = db.battle_cfg()


func _msg(key: String, params: Dictionary, events: Array[BattleEvent], type: BattleEvent.Type = BattleEvent.Type.MESSAGE) -> void:
	params["key"] = key
	events.append(BattleEvent.make(type, params))


## Resta PS. Devuelve los PS realmente perdidos.
func deal_damage(state: BattleState, side: int, amount: int, events: Array[BattleEvent], key: String = "") -> int:
	var mon: PokemonInstance = state.side(side).mon()
	var before: int = mon.hp
	mon.hp = maxi(0, mon.hp - amount)
	var d: Dictionary = {"side": side, "name": mon.name_es(db), "hp_before": before, "hp_after": mon.hp,
		"max_hp": mon.max_hp(), "amount": before - mon.hp}
	if key != "":
		d["key"] = key
	events.append(BattleEvent.make(BattleEvent.Type.DAMAGE, d))
	return before - mon.hp


## Cura PS del activo. Devuelve los PS recuperados.
func heal(state: BattleState, side: int, amount: int, events: Array[BattleEvent], key: String = "") -> int:
	var mon: PokemonInstance = state.side(side).mon()
	var before: int = mon.hp
	mon.hp = mini(mon.max_hp(), mon.hp + amount)
	var d: Dictionary = {"side": side, "name": mon.name_es(db), "hp_before": before, "hp_after": mon.hp,
		"max_hp": mon.max_hp(), "amount": mon.hp - before}
	if key != "":
		d["key"] = key
	events.append(BattleEvent.make(BattleEvent.Type.HEAL, d))
	return mon.hp - before


## Cambia una etapa. Devuelve false si ya estaba en el tope (y lo anuncia).
func change_stage(state: BattleState, side: int, stat: String, delta: int, events: Array[BattleEvent]) -> bool:
	var sd: BattleSide = state.side(side)
	if not sd.stages.has(stat) or delta == 0:
		return false
	var lim: int = int(cfg.get("stage_max", 6))
	var cur: int = int(sd.stages[stat])
	var pname: String = sd.mon().name_es(db)
	if (delta > 0 and cur >= lim) or (delta < 0 and cur <= -lim):
		_msg("stat_max_up" if delta > 0 else "stat_max_down", {"name": pname, "stat": stat, "side": side}, events)
		return true
	var new_val: int = clampi(cur + delta, -lim, lim)
	sd.stages[stat] = new_val
	var key: String = ("stat_rose" if delta > 0 else "stat_fell") + ("_sharply" if absi(delta) >= 2 else "")
	_msg(key, {"name": pname, "stat": stat, "side": side, "stage": new_val, "delta": new_val - cur}, events, BattleEvent.Type.STAT_STAGE)
	return true


func apply_status(state: BattleState, side: int, status: StringName, events: Array[BattleEvent]) -> bool:
	var mon: PokemonInstance = state.side(side).mon()
	if not StatusRules.can_apply(status, mon, mon.types(db), cfg):
		return false
	StatusRules.apply(status, mon, rng, cfg)
	_msg("status_%s" % status, {"side": side, "name": mon.name_es(db), "status": String(status)}, events, BattleEvent.Type.STATUS_SET)
	return true


func apply_volatile(state: BattleState, side: int, vol: String, events: Array[BattleEvent]) -> bool:
	if not cfg.get("supported_volatiles", []).has(vol):
		return false
	var sd: BattleSide = state.side(side)
	if sd.mon().is_fainted():
		return false
	match vol:
		"confusion":
			if sd.volatiles.has("confusion"):
				return false
			sd.volatiles["confusion"] = StatusRules.roll_confusion_turns(rng, cfg)
			_msg("became_confused", {"side": side, "name": sd.mon().name_es(db)}, events, BattleEvent.Type.VOLATILE)
			return true
		"flinch":
			if sd.acted or sd.volatiles.has("flinch"):
				return false
			sd.volatiles["flinch"] = true
			return true
	return false


func _boosts(state: BattleState, side: int, boosts: Dictionary, events: Array[BattleEvent]) -> bool:
	var any: bool = false
	for stat: String in boosts:
		if state.side(side).mon().is_fainted():
			break
		if change_stage(state, side, stat, int(boosts[stat]), events):
			any = true
	return any


## Aplica los efectos de `move` lanzado por user_side tras (o sin) dano.
func apply(state: BattleState, user_side: int, move: Dictionary, damage_dealt: int, events: Array[BattleEvent]) -> void:
	applied = false
	var self_target: bool = String(move.get("target", "")) == "self"
	var target_side: int = user_side if self_target else 1 - user_side
	var user: PokemonInstance = state.side(user_side).mon()

	var drain: Variant = move.get("drain", null)
	if drain != null and damage_dealt > 0 and not user.is_fainted():
		heal(state, user_side, maxi(1, damage_dealt * int(drain[0]) / int(drain[1])), events, "drained")
		applied = true
	var recoil: Variant = move.get("recoil", null)
	if recoil != null and not user.is_fainted():
		var basis: int = -1
		if String(move.get("recoil_of", "")) == "max_hp":
			basis = user.max_hp()
		elif damage_dealt > 0:
			basis = damage_dealt
		if basis >= 0:
			deal_damage(state, user_side, maxi(1, basis * int(recoil[0]) / int(recoil[1])), events, "recoil")
			applied = true
	var heal_f: Variant = move.get("heal", null)
	if heal_f != null and not user.is_fainted():
		if user.hp < user.max_hp():
			heal(state, user_side, user.max_hp() * int(heal_f[0]) / int(heal_f[1]), events, "healed")
			applied = true

	if not state.side(target_side).mon().is_fainted():
		_apply_block(state, user_side, target_side, move, events)
		var sec: Variant = move.get("secondary", null)
		if sec != null and damage_dealt > 0 and rng.randf() * 100.0 < float(sec.get("chance", 100)):
			var sec_move: Dictionary = {"target": move.get("target", "normal"), "status": sec.get("status", null),
				"volatile_status": sec.get("volatile_status", null), "boosts": sec.get("boosts", null),
				"self_boosts": sec.get("self_boosts", null)}
			var before: bool = applied
			_apply_block(state, user_side, target_side, sec_move, events)
			applied = applied or before
	elif move.get("self_boosts", null) != null and not user.is_fainted():
		if _boosts(state, user_side, move["self_boosts"], events):
			applied = true


## status / volatile_status / boosts / self_boosts de un movimiento (o de su secondary).
func _apply_block(state: BattleState, user_side: int, target_side: int, block: Dictionary, events: Array[BattleEvent]) -> void:
	var st: Variant = block.get("status", null)
	if st != null and apply_status(state, target_side, StringName(st), events):
		applied = true
	var vol: Variant = block.get("volatile_status", null)
	if vol != null and apply_volatile(state, target_side, String(vol), events):
		applied = true
	var boosts: Variant = block.get("boosts", null)
	if boosts != null:
		var bs: int = target_side
		if _boosts(state, bs, boosts, events):
			applied = true
	var sb: Variant = block.get("self_boosts", null)
	if sb != null and not state.side(user_side).mon().is_fainted():
		if _boosts(state, user_side, sb, events):
			applied = true
