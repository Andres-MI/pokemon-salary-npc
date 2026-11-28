class_name BattleEngine
extends RefCounted
## Resolucion de turnos de un combate singles (puro). Devuelve listas de BattleEvent.
## Flujo: start() -> [legal_actions() -> resolve_turn(a_jugador, a_rival)]* con
## resolve_forced_switch() cuando se emite SWITCH_REQUIRED. La IA no vive aqui: ver `ai`.

var db: GameData
var state: BattleState
var rng: RandomNumberGenerator
var cfg: Dictionary
var resolver: MoveEffectResolver
var ai: BattleAI = null  # IA del bando 1 (para resolve_turn_auto)
var _end_emitted: bool = false


func _init(db_value: GameData, state_value: BattleState, rng_value: RandomNumberGenerator) -> void:
	db = db_value
	state = state_value
	rng = rng_value
	cfg = db.battle_cfg()
	resolver = MoveEffectResolver.new(db, rng)


# ---------------------------------------------------------------- helpers de eventos

func _msg(key: String, params: Dictionary, events: Array[BattleEvent], type: BattleEvent.Type = BattleEvent.Type.MESSAGE) -> void:
	params["key"] = key
	events.append(BattleEvent.make(type, params))


func _name(side: int) -> String:
	return state.side(side).mon().name_es(db)


func is_over() -> bool:
	return state.outcome != BattleState.Outcome.NONE


func _end(outcome: BattleState.Outcome, events: Array[BattleEvent]) -> void:
	if state.outcome == BattleState.Outcome.NONE:
		state.outcome = outcome
	if not _end_emitted:
		_end_emitted = true
		events.append(BattleEvent.make(BattleEvent.Type.BATTLE_END, {"outcome": state.outcome}))


# ---------------------------------------------------------------- inicio

func start() -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	var player: BattleSide = state.side(BattleState.PLAYER)
	var enemy: BattleSide = state.side(BattleState.ENEMY)
	if player.mon().is_fainted() and player.first_alive() >= 0:
		player.active = player.first_alive()
	if state.is_wild:
		_msg("wild_appeared", {"name": _name(1)}, events)
	else:
		_msg("trainer_challenge", {"trainer": enemy.trainer_name}, events)
	_send_out(BattleState.ENEMY, enemy.active, events, true)
	_send_out(BattleState.PLAYER, player.active, events, true)
	return events


func _send_out(side: int, index: int, events: Array[BattleEvent], first: bool = false) -> void:
	var sd: BattleSide = state.side(side)
	sd.active = index
	sd.reset_battle_state()
	sd.faint_done = false
	sd.pending_switch = false
	var mon: PokemonInstance = sd.mon()
	if mon.status == &"tox":
		mon.status_counter = 0
	if side == BattleState.PLAYER:
		if first:
			sd.participants = {}
		sd.participants[index] = true
	else:
		var player: BattleSide = state.side(BattleState.PLAYER)
		player.participants = {player.active: true}
	var key: String
	if side == BattleState.PLAYER:
		key = "go_player"
	else:
		key = "wild_send_out" if state.is_wild else "trainer_send_out"
	_msg(key, {"side": side, "name": mon.name_es(db), "trainer": sd.trainer_name, "pokemon": mon, "party_index": index,
		"level": mon.level, "hp": mon.hp, "max_hp": mon.max_hp()}, events, BattleEvent.Type.SEND_OUT)


# ---------------------------------------------------------------- acciones legales

func legal_actions(side: int) -> Array[BattleAction]:
	var out: Array[BattleAction] = []
	var sd: BattleSide = state.side(side)
	var mon: PokemonInstance = sd.mon()
	if sd.pending_switch or mon.is_fainted():
		for i: int in sd.party.size():
			if not sd.party[i].is_fainted():
				out.append(BattleAction.switch_to(i))
		return out
	var any_pp: bool = false
	for i: int in mon.moves.size():
		if mon.moves[i].pp > 0:
			any_pp = true
			out.append(BattleAction.fight(i))
	if not any_pp:
		out.append(BattleAction.fight(-1))
	for id: Variant in sd.bag.keys():
		if int(sd.bag[id]) <= 0:
			continue
		var item: Dictionary = db.item(StringName(id))
		match String(item.get("type", "")):
			"ball":
				if state.is_wild and side == BattleState.PLAYER:
					out.append(BattleAction.item(StringName(id), sd.active))
			"heal":
				for i: int in sd.party.size():
					if not sd.party[i].is_fainted() and sd.party[i].hp < sd.party[i].max_hp():
						out.append(BattleAction.item(StringName(id), i))
	if sd.has_reserve():
		for i: int in sd.party.size():
			if i != sd.active and not sd.party[i].is_fainted():
				out.append(BattleAction.switch_to(i))
	if state.is_wild and side == BattleState.PLAYER:
		out.append(BattleAction.run())
	return out


func is_legal(side: int, action: BattleAction) -> bool:
	for a: BattleAction in legal_actions(side):
		if a.kind != action.kind:
			continue
		match action.kind:
			BattleAction.Kind.FIGHT:
				if a.move_index == action.move_index:
					return true
			BattleAction.Kind.ITEM:
				if a.item_id == action.item_id and a.target_index == action.target_index:
					return true
			BattleAction.Kind.SWITCH:
				if a.party_index == action.party_index:
					return true
			BattleAction.Kind.RUN:
				return true
	return false


# ---------------------------------------------------------------- turno

## Resuelve el turno con la accion del rival elegida por `ai`.
func resolve_turn_auto(player_action: BattleAction) -> Array[BattleEvent]:
	var brain: BattleAI = ai if ai != null else WildAI.new()
	return resolve_turn(player_action, brain.choose_action(state, BattleState.ENEMY, db, rng))


func resolve_turn(player_action: BattleAction, enemy_action: BattleAction) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	if is_over():
		return events
	var player: BattleSide = state.side(BattleState.PLAYER)
	if player.pending_switch:
		_msg("invalid_action", {}, events)
		return events
	if player_action.kind == BattleAction.Kind.RUN and not state.is_wild:
		_msg("cant_run_trainer", {}, events)
		return events
	if not is_legal(BattleState.PLAYER, player_action):
		_msg("invalid_action", {}, events)
		return events
	if not is_legal(BattleState.ENEMY, enemy_action):
		enemy_action = BattleAction.fight(_fallback_move(BattleState.ENEMY))

	state.turn += 1
	for sd: BattleSide in state.sides:
		sd.acted = false
		sd.volatiles.erase("flinch")

	var order: Array[int] = _turn_order(player_action, enemy_action)
	var actions: Array[BattleAction] = [player_action, enemy_action]
	var mons: Array[PokemonInstance] = [state.side(0).mon(), state.side(1).mon()]
	for side: int in order:
		if is_over():
			break
		var sd: BattleSide = state.side(side)
		if sd.mon() != mons[side] or sd.mon().is_fainted() or sd.pending_switch \
				or state.side(1 - side).pending_switch:
			continue
		sd.acted = true
		match actions[side].kind:
			BattleAction.Kind.FIGHT:
				_do_move(side, actions[side], events)
			BattleAction.Kind.ITEM:
				_do_item(side, actions[side], events)
			BattleAction.Kind.SWITCH:
				_do_switch(side, actions[side], events)
			BattleAction.Kind.RUN:
				_do_run(side, events)
		_handle_faints(events)
	if not is_over():
		_end_of_turn(events)
	return events


func _fallback_move(side: int) -> int:
	var mon: PokemonInstance = state.side(side).mon()
	for i: int in mon.moves.size():
		if mon.moves[i].pp > 0:
			return i
	return -1


func effective_speed(side: int) -> int:
	var sd: BattleSide = state.side(side)
	var mon: PokemonInstance = sd.mon()
	var v: float = float(mon.stats.get("spe", 1)) * StatCalc.stage_multiplier(int(sd.stages["spe"]), cfg) \
		* StatusRules.speed_mult(mon, cfg)
	return int(floor(v))


func _action_priority(side: int, action: BattleAction) -> int:
	if action.kind != BattleAction.Kind.FIGHT:
		return 1000  # cambiar/objeto/huir antes que cualquier movimiento
	return int(_move_for(side, action.move_index).get("priority", 0))


func _turn_order(pa: BattleAction, ea: BattleAction) -> Array[int]:
	var p0: int = _action_priority(0, pa)
	var p1: int = _action_priority(1, ea)
	if p0 != p1:
		return _first(0 if p0 > p1 else 1)
	if pa.kind != BattleAction.Kind.FIGHT:
		return _first(0)  # ambos no-movimiento: jugador primero
	var s0: int = effective_speed(0)
	var s1: int = effective_speed(1)
	if s0 != s1:
		return _first(0 if s0 > s1 else 1)
	return _first(rng.randi_range(0, 1))


func _first(side: int) -> Array[int]:
	var out: Array[int] = [side, 1 - side]
	return out


## Dict del movimiento (Forcejeo si index < 0).
func _move_for(side: int, move_index: int) -> Dictionary:
	if move_index < 0:
		return cfg.get("struggle", {}).duplicate()
	var mon: PokemonInstance = state.side(side).mon()
	return db.move(mon.moves[move_index].id)


# ---------------------------------------------------------------- movimientos

static func build_context(st: BattleState, user_side: int, move: Dictionary, db_value: GameData) -> DamageContext:
	var user_sd: BattleSide = st.side(user_side)
	var foe_sd: BattleSide = st.side(1 - user_side)
	var user: PokemonInstance = user_sd.mon()
	var foe: PokemonInstance = foe_sd.mon()
	var ctx := DamageContext.new()
	ctx.db = db_value
	ctx.cfg = db_value.battle_cfg()
	ctx.level = user.level
	ctx.power = int(move.get("power", 0) if move.get("power", null) != null else 0)
	ctx.move_type = StringName(move.get("type", ""))
	ctx.category = StringName(move.get("category", "physical"))
	var atk_key: String = "atk" if ctx.category == &"physical" else "spa"
	var def_key: String = "def" if ctx.category == &"physical" else "spd"
	ctx.attack = int(user.stats.get(atk_key, 1))
	ctx.defense = int(foe.stats.get(def_key, 1))
	ctx.attack_stage = int(user_sd.stages[atk_key])
	ctx.defense_stage = int(foe_sd.stages[def_key])
	ctx.user_types = user.types(db_value)
	ctx.target_types = foe.types(db_value)
	ctx.crit_ratio = int(move.get("crit_ratio", 1))
	ctx.burned = user.status == &"brn"
	ctx.fixed_damage = move.get("fixed_damage", null)
	return ctx


func _do_move(side: int, action: BattleAction, events: Array[BattleEvent]) -> void:
	var me: BattleSide = state.side(side)
	var foe_side: int = 1 - side
	var mon: PokemonInstance = me.mon()
	var index: int = action.move_index
	if index >= 0 and mon.moves[index].pp <= 0:
		index = _fallback_move(side)
	var move: Dictionary = _move_for(side, index)

	# 1) puede actuar? (estado, retroceso, confusion)
	var chk: Dictionary = StatusRules.check_can_act(mon, rng, cfg)
	if String(chk["key"]) != "":
		var t: BattleEvent.Type = BattleEvent.Type.STATUS_CURED if bool(chk["cured"]) else BattleEvent.Type.MESSAGE
		_msg(String(chk["key"]), {"side": side, "name": mon.name_es(db)}, events, t)
	if not bool(chk["can_act"]):
		return
	if me.volatiles.has("flinch"):
		_msg("flinched", {"side": side, "name": mon.name_es(db)}, events)
		return
	if me.volatiles.has("confusion"):
		var turns: int = int(me.volatiles["confusion"])
		if turns <= 0:
			me.volatiles.erase("confusion")
			_msg("snapped_out_of_confusion", {"side": side, "name": mon.name_es(db)}, events, BattleEvent.Type.VOLATILE)
		else:
			me.volatiles["confusion"] = turns - 1
			_msg("is_confused", {"side": side, "name": mon.name_es(db)}, events)
			if StatusRules.confusion_self_hit(rng, cfg):
				_confusion_hit(side, events)
				return

	# 2) uso
	if index >= 0:
		mon.moves[index].pp -= 1
	var mname: String = String(move.get("name_es", move.get("id", "")))
	_msg("move_used", {"side": side, "name": mon.name_es(db), "move": mname}, events, BattleEvent.Type.MOVE_USED)

	var self_target: bool = String(move.get("target", "")) == "self"
	if not self_target and move.get("accuracy", null) != null:
		var mult: float = StatCalc.accuracy_multiplier(int(me.stages["acc"]), int(state.side(foe_side).stages["eva"]), cfg)
		if float(rng.randi_range(1, 100)) > float(move["accuracy"]) * mult:
			_msg("miss", {"side": side, "name": mon.name_es(db)}, events, BattleEvent.Type.MISS)
			return

	var damaging: bool = String(move.get("category", "status")) != "status" \
		and (move.get("power", null) != null or move.get("fixed_damage", null) != null)
	if not damaging:
		resolver.apply(state, side, move, 0, events)
		if not resolver.applied:
			_msg("nothing_happened", {}, events)
		return

	var total: int = 0
	var hits: int = _hit_count(move)
	var done: int = 0
	var eff: float = 1.0
	for i: int in hits:
		if state.side(foe_side).mon().is_fainted():
			break
		var ctx: DamageContext = BattleEngine.build_context(state, side, move, db)
		var res: DamageResult = DamageCalc.compute(ctx, rng)
		eff = res.effectiveness
		if eff <= 0.0:
			_msg("no_effect", {"side": foe_side, "name": _name(foe_side)}, events, BattleEvent.Type.EFFECTIVENESS)
			return
		total += resolver.deal_damage(state, foe_side, res.damage, events)
		done += 1
		if res.crit:
			_msg("crit", {}, events, BattleEvent.Type.CRIT)
	if eff > 1.0:
		_msg("super_effective", {}, events, BattleEvent.Type.EFFECTIVENESS)
	elif eff < 1.0:
		_msg("not_very_effective", {}, events, BattleEvent.Type.EFFECTIVENESS)
	if hits > 1:
		_msg("multihit", {"n": done}, events)
	resolver.apply(state, side, move, total, events)


func _hit_count(move: Dictionary) -> int:
	var mh: Variant = move.get("multihit", null)
	if mh == null:
		return 1
	if mh is Array:
		var lo: int = int(mh[0])
		var hi: int = int(mh[1])
		var weights: Dictionary = cfg.get("multihit_weights", {})
		var total_w: int = 0
		for n: int in range(lo, hi + 1):
			if not weights.has(str(n)):
				return rng.randi_range(lo, hi)
			total_w += int(weights[str(n)])
		var r: int = rng.randi_range(1, total_w)
		for n: int in range(lo, hi + 1):
			r -= int(weights[str(n)])
			if r <= 0:
				return n
		return hi
	return int(mh)


func _confusion_hit(side: int, events: Array[BattleEvent]) -> void:
	var me: BattleSide = state.side(side)
	var ctx := DamageContext.new()
	ctx.db = db
	ctx.cfg = cfg
	var mon: PokemonInstance = me.mon()
	ctx.level = mon.level
	ctx.power = int(cfg.get("status", {}).get("confusion_power", 40))
	ctx.move_type = &"none"
	ctx.category = &"physical"
	ctx.attack = int(mon.stats["atk"])
	ctx.defense = int(mon.stats["def"])
	ctx.attack_stage = int(me.stages["atk"])
	ctx.defense_stage = int(me.stages["def"])
	ctx.no_crit = true
	ctx.no_stab = true
	ctx.burned = mon.status == &"brn"
	var res: DamageResult = DamageCalc.compute(ctx, rng)
	_msg("hurt_by_confusion", {"side": side, "name": mon.name_es(db)}, events)
	resolver.deal_damage(state, side, res.damage, events)


# ---------------------------------------------------------------- objetos / cambio / huida

func _do_item(side: int, action: BattleAction, events: Array[BattleEvent]) -> void:
	var sd: BattleSide = state.side(side)
	var item: Dictionary = db.item(action.item_id)
	var iname: String = String(item.get("name_es", action.item_id))
	sd.bag[String(action.item_id)] = int(sd.bag.get(String(action.item_id), 0)) - 1
	var trainer_name: String = sd.trainer_name
	match String(item.get("type", "")):
		"heal":
			var target: PokemonInstance = sd.party[action.target_index]
			var before: int = target.hp
			target.hp = mini(target.max_hp(), target.hp + int(item.get("amount", 0)))
			_msg("used_item", {"side": side, "item": iname, "trainer": trainer_name, "name": target.name_es(db)}, events, BattleEvent.Type.ITEM_USED)
			events.append(BattleEvent.make(BattleEvent.Type.HEAL, {"side": side, "name": target.name_es(db),
				"party_index": action.target_index, "hp_before": before, "hp_after": target.hp, "max_hp": target.max_hp(),
				"amount": target.hp - before}))
		"ball":
			_throw_ball(side, item, events)


func _throw_ball(side: int, item: Dictionary, events: Array[BattleEvent]) -> void:
	var foe_side: int = 1 - side
	var target: PokemonInstance = state.side(foe_side).mon()
	var catch_rate: int = int(db.species(target.species_id).get("catch_rate", 45))
	_msg("threw_ball", {"side": side, "item": String(item.get("name_es", ""))}, events, BattleEvent.Type.ITEM_USED)
	var shakes: int = CaptureCalc.shake_checks(target, catch_rate, float(item.get("catch_mult", 1)), cfg, rng)
	var max_shakes: int = int(cfg.get("capture", {}).get("shakes", 4))
	for i: int in mini(shakes, max_shakes - 1):
		events.append(BattleEvent.make(BattleEvent.Type.CAPTURE_SHAKE, {"n": i + 1}))
	if shakes >= max_shakes:
		_msg("caught", {"name": target.name_es(db), "caught": true, "shakes": shakes}, events, BattleEvent.Type.CAPTURE_RESULT)
		state.captured = target
		_award_exp(events)
		_end(BattleState.Outcome.CAPTURED, events)
	else:
		_msg("shake_%d" % shakes, {"name": target.name_es(db), "caught": false, "shakes": shakes}, events, BattleEvent.Type.CAPTURE_RESULT)


func _do_switch(side: int, action: BattleAction, events: Array[BattleEvent]) -> void:
	var sd: BattleSide = state.side(side)
	_msg("withdrew", {"side": side, "name": sd.mon().name_es(db), "trainer": sd.trainer_name}, events)
	if sd.mon().status == &"tox":
		sd.mon().status_counter = 0
	_send_out(side, action.party_index, events)


func _do_run(side: int, events: Array[BattleEvent]) -> void:
	var f: Dictionary = cfg.get("flee", {})
	var sd: BattleSide = state.side(side)
	var vp: int = effective_speed(side)
	var vw: int = effective_speed(1 - side)
	var escaped: bool = vp >= vw
	if not escaped:
		var chance: int = vp * int(f.get("speed_mult", 128)) / maxi(1, vw) + int(f.get("attempt_bonus", 30)) * sd.flee_attempts
		escaped = rng.randi_range(0, int(f.get("roll_max", 255))) < chance
	sd.flee_attempts += 1
	if escaped:
		_msg("ran_away", {"escaped": true}, events, BattleEvent.Type.RUN_RESULT)
		_end(BattleState.Outcome.RUN, events)
	else:
		_msg("cant_escape", {"escaped": false}, events, BattleEvent.Type.RUN_RESULT)


## Sustitucion tras SWITCH_REQUIRED (no gasta turno).
func resolve_forced_switch(side: int, party_index: int) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	var sd: BattleSide = state.side(side)
	if not sd.pending_switch or party_index < 0 or party_index >= sd.party.size() \
			or sd.party[party_index].is_fainted() or party_index == sd.active:
		return events
	_send_out(side, party_index, events)
	return events


# ---------------------------------------------------------------- desmayos, exp, fin de turno

func _handle_faints(events: Array[BattleEvent]) -> void:
	var player: BattleSide = state.side(BattleState.PLAYER)
	var enemy: BattleSide = state.side(BattleState.ENEMY)
	var enemy_fell: bool = enemy.mon().is_fainted() and not enemy.faint_done
	var player_fell: bool = player.mon().is_fainted() and not player.faint_done
	if enemy_fell:
		enemy.faint_done = true
		_msg("fainted_foe" if state.is_wild else "fainted_trainer_mon", {"side": 1, "name": enemy.mon().name_es(db)}, events, BattleEvent.Type.FAINT)
		_award_exp(events)
	if player_fell:
		player.faint_done = true
		_msg("fainted", {"side": 0, "name": player.mon().name_es(db)}, events, BattleEvent.Type.FAINT)
		if player.has_reserve():
			player.pending_switch = true
		else:
			_end(BattleState.Outcome.LOSE, events)
	if enemy_fell and not is_over():
		var next: int = _next_alive(enemy)
		if next >= 0:
			_send_out(BattleState.ENEMY, next, events)
		else:
			_end(BattleState.Outcome.WIN, events)
	if player.pending_switch and not is_over():
		events.append(BattleEvent.make(BattleEvent.Type.SWITCH_REQUIRED, {"side": 0}))


func _next_alive(sd: BattleSide) -> int:
	for i: int in sd.party.size():
		if i != sd.active and not sd.party[i].is_fainted():
			return i
	return -1


func _award_exp(events: Array[BattleEvent]) -> void:
	if state.rental:
		return
	var player: BattleSide = state.side(BattleState.PLAYER)
	var foe: PokemonInstance = state.side(BattleState.ENEMY).mon()
	var base_exp: int = int(db.species(foe.species_id).get("base_exp", 0))
	var total: int = ExpCalc.exp_gain(base_exp, foe.level, not state.is_wild, cfg)
	var recipients: Array[PokemonInstance] = []
	for i: Variant in player.participants.keys():
		var p: PokemonInstance = player.party[int(i)]
		if not p.is_fainted():
			recipients.append(p)
	var each: int = ExpCalc.share(total, recipients.size())
	for p: PokemonInstance in recipients:
		var before: int = p.level
		events.append_array(Progression.apply_exp(p, each, db))
		if p.level > before and not state.leveled_up.has(p):
			state.leveled_up.append(p)


func _end_of_turn(events: Array[BattleEvent]) -> void:
	for side: int in [0, 1]:
		var sd: BattleSide = state.side(side)
		if sd.mon().is_fainted():
			continue
		var dmg: int = StatusRules.end_of_turn_damage(sd.mon(), cfg)
		if dmg > 0:
			resolver.deal_damage(state, side, dmg, events, "hurt_by_%s" % sd.mon().status)
	_handle_faints(events)
