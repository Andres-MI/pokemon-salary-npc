class_name TrainerAI
extends BattleAI
## "Jugador tipico": mayor dano esperado; cura con un objeto si PS < umbral; nunca cambia.
## `params` opcional {heal_below: float}: sin params = comportamiento de la fase 1 (umbral de battle.json).
## Las curas salen de la bolsa del bando: bolsa vacia = nunca cura.

var params: Dictionary = {}


func choose_action(state: BattleState, side: int, db: GameData, rng: RandomNumberGenerator) -> BattleAction:
	var sd: BattleSide = state.side(side)
	var mon: PokemonInstance = sd.mon()
	var threshold: float = _heal_threshold(db)
	if threshold > 0.0 and float(mon.hp) < float(mon.max_hp()) * threshold:
		var item_id: StringName = _heal_item(sd, db)
		if item_id != &"":
			return BattleAction.item(item_id, sd.active)
	var best: Array[int] = []
	var best_score: float = 0.0
	for i: int in _usable_moves(state, side):
		var score: float = expected_damage(state, side, db.move(mon.moves[i].id), db)
		if score > best_score + 0.0001:
			best_score = score
			best = [i]
		elif absf(score - best_score) <= 0.0001 and score > 0.0:
			best.append(i)
	if best.is_empty():
		return BattleAction.fight(_random_move(state, side, rng))
	return BattleAction.fight(best[rng.randi_range(0, best.size() - 1)])


## Umbral de PS (fraccion) bajo el cual cura.
func _heal_threshold(db: GameData) -> float:
	if params.has("heal_below"):
		return float(params["heal_below"])
	return float(db.battle_cfg().get("ai", {}).get("heal_below", 0.5))


func _heal_item(sd: BattleSide, db: GameData) -> StringName:
	for id: Variant in sd.bag.keys():
		if int(sd.bag[id]) > 0 and String(db.item(StringName(id)).get("type", "")) == "heal":
			return StringName(id)
	return &""


## Dano medio sin critico por precision/100 (con STAB y tipo).
static func expected_damage(state: BattleState, side: int, move: Dictionary, db: GameData) -> float:
	if move.is_empty() or String(move.get("category", "status")) == "status":
		return 0.0
	if move.get("power", null) == null and move.get("fixed_damage", null) == null:
		return 0.0
	var ctx: DamageContext = BattleEngine.build_context(state, side, move, db)
	ctx.no_crit = true
	var cfg: Dictionary = db.battle_cfg()
	ctx.fixed_roll = (float(cfg.get("roll_min", 0.85)) + 1.0) / 2.0
	var res: DamageResult = DamageCalc.compute(ctx, RandomNumberGenerator.new())
	var hits: float = 1.0
	var mh: Variant = move.get("multihit", null)
	if mh is int or mh is float:
		hits = float(mh)
	elif mh is Array:
		hits = (float(mh[0]) + float(mh[1])) / 2.0
	var acc: float = 100.0 if move.get("accuracy", null) == null else float(move["accuracy"])
	return float(res.damage) * hits * acc / 100.0
