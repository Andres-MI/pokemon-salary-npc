class_name Progression
extends RefCounted
## Experiencia, subida de nivel, aprendizaje de movimientos y evolucion por nivel (puro).
## Solo esta clase y BattleEngine mutan PokemonInstance.


## true si el movimiento solo sirve en dobles o no tiene efecto en singles.
static func is_excluded(move: Dictionary, cfg: Dictionary) -> bool:
	var target: String = String(move.get("target", ""))
	if cfg.get("excluded_targets", []).has(target):
		return true
	var vol: Variant = move.get("volatile_status", null)
	if vol != null and cfg.get("excluded_volatiles", []).has(String(vol)):
		return true
	if target == "scripted" and move.get("power", null) == null:
		return true
	return false


static func is_learnable(move_id: StringName, db: GameData) -> bool:
	return db.has_move(move_id) and not is_excluded(db.move(move_id), db.battle_cfg())


## Todos los movimientos aprendibles por nivel de una especie (sin repetir ni excluidos).
static func learnable_moves(species_id: StringName, db: GameData) -> Array[StringName]:
	var out: Array[StringName] = []
	for entry: Array in db.species(species_id).get("learnset_level", []):
		var id := StringName(entry[1])
		if not out.has(id) and is_learnable(id, db):
			out.append(id)
	return out


## Los 4 ultimos movimientos del learnset con nivel <= level.
static func initial_moves(species_id: StringName, level: int, db: GameData) -> Array[StringName]:
	var known: Array[StringName] = []
	for entry: Array in db.species(species_id).get("learnset_level", []):
		var id := StringName(entry[1])
		if int(entry[0]) <= level and not known.has(id) and is_learnable(id, db):
			known.append(id)
	var start: int = maxi(0, known.size() - PokemonInstance.MAX_MOVES)
	var result: Array[StringName] = known.slice(start)
	# Garantiza al menos un movimiento de daño si la especie conoce alguno a este nivel
	# (si no, el combate no puede avanzar: ni debilitar ni capturar).
	if not result.any(func(m: StringName) -> bool: return _deals_damage(m, db)):
		for i: int in range(start - 1, -1, -1):
			if _deals_damage(known[i], db):
				result[0] = known[i]
				break
	return result


static func _deals_damage(move_id: StringName, db: GameData) -> bool:
	var mv: Dictionary = db.move(move_id)
	return int(mv.get("power", 0) if mv.get("power") != null else 0) > 0 or mv.get("fixed_damage") != null


static func _msg(key: String, params: Dictionary = {}, type: BattleEvent.Type = BattleEvent.Type.MESSAGE) -> BattleEvent:
	params["key"] = key
	return BattleEvent.make(type, params)


## Suma exp y sube los niveles que correspondan. Eventos: EXP_GAIN, LEVEL_UP, MOVE_LEARNED,
## MOVE_LEARN_PROMPT (hay que resolverlo con learn_move).
static func apply_exp(p: PokemonInstance, amount: int, db: GameData) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	var cfg: Dictionary = db.battle_cfg()
	var max_level: int = int(cfg.get("max_level", 100))
	var growth := StringName(db.species(p.species_id).get("growth_rate", "medium"))
	var pname: String = p.name_es(db)
	events.append(_msg("exp_gained", {"name": pname, "n": amount, "pokemon": p}, BattleEvent.Type.EXP_GAIN))
	if p.level >= max_level:
		return events
	p.exp = mini(p.exp + amount, ExpCalc.exp_for_level(growth, max_level))
	while p.level < max_level and p.exp >= ExpCalc.exp_for_level(growth, p.level + 1):
		var prev: int = p.level
		p.level += 1
		p.recalc_stats(db)
		events.append(_msg("level_up", {"name": pname, "n": p.level, "pokemon": p}, BattleEvent.Type.LEVEL_UP))
		for entry: Array in db.species(p.species_id).get("learnset_level", []):
			var lv: int = int(entry[0])
			var id := StringName(entry[1])
			if lv > prev and lv <= p.level and is_learnable(id, db) and not _knows(p, id):
				if p.moves.size() < PokemonInstance.MAX_MOVES:
					events.append_array(learn_move(p, id, -2, db))
				else:
					events.append(_msg("learn_prompt", {
						"name": pname, "move": String(db.move(id).get("name_es", id)),
						"move_id": id, "pokemon": p}, BattleEvent.Type.MOVE_LEARN_PROMPT))
	return events


static func _knows(p: PokemonInstance, id: StringName) -> bool:
	for s: MoveSlot in p.moves:
		if s.id == id:
			return true
	return false


## replace_slot: 0..3 sustituye ese movimiento; -1 = no aprender; -2 = anadir (hay hueco).
static func learn_move(p: PokemonInstance, move_id: StringName, replace_slot: int, db: GameData) -> Array[BattleEvent]:
	var events: Array[BattleEvent] = []
	var mname: String = String(db.move(move_id).get("name_es", move_id))
	var pname: String = p.name_es(db)
	if replace_slot == -1 or _knows(p, move_id):
		events.append(_msg("did_not_learn", {"name": pname, "move": mname}))
		return events
	var slot: MoveSlot = MoveSlot.create(move_id, int(db.move(move_id).get("pp", 1)))
	if replace_slot >= 0 and replace_slot < p.moves.size():
		var old: String = String(db.move(p.moves[replace_slot].id).get("name_es", p.moves[replace_slot].id))
		p.moves[replace_slot] = slot
		events.append(_msg("forgot_and_learned", {"name": pname, "move": mname, "old_move": old}, BattleEvent.Type.MOVE_LEARNED))
	elif p.moves.size() < PokemonInstance.MAX_MOVES:
		p.moves.append(slot)
		events.append(_msg("learned_move", {"name": pname, "move": mname}, BattleEvent.Type.MOVE_LEARNED))
	return events


## Especie a la que evolucionaria por nivel (condition null), o &"".
static func pending_evolution(p: PokemonInstance, db: GameData) -> StringName:
	for evo: Dictionary in db.species(p.species_id).get("evolutions", []):
		if String(evo.get("method", "")) == "level" and evo.get("condition", null) == null \
				and evo.get("level", null) != null and p.level >= int(evo["level"]):
			return StringName(evo["to"])
	return &""


static func evolve(p: PokemonInstance, to: StringName, db: GameData) -> void:
	p.species_id = to
	p.recalc_stats(db)
