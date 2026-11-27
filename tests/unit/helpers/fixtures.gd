class_name TestFixtures
extends RefCounted
## Utilidades de test: datos falsos controlados + tipos/balance reales.


static func move(id: String, over: Dictionary = {}) -> Dictionary:
	var m: Dictionary = {
		"id": id, "name_es": id.capitalize(), "type": "normal", "category": "physical", "power": 40,
		"fixed_damage": null, "accuracy": 100, "pp": 10, "priority": 0, "target": "normal", "crit_ratio": 1,
		"multihit": null, "drain": null, "recoil": null, "heal": null, "status": null,
		"volatile_status": null, "boosts": null, "self_boosts": null, "secondary": null,
	}
	m.merge(over, true)
	return m


static func species(id: String, types: Array = ["normal"], over: Dictionary = {}) -> Dictionary:
	var s: Dictionary = {
		"id": id, "name_es": id.capitalize(), "types": types,
		"base_stats": {"hp": 50, "atk": 50, "def": 50, "spa": 50, "spd": 50, "spe": 50},
		"gender_ratio": {"m": 0.5, "f": 0.5}, "catch_rate": 100, "base_exp": 100, "growth_rate": "medium",
		"learnset_level": [[1, "hit"]], "evolutions": [],
	}
	s.merge(over, true)
	return s


## Datos falsos (tipos, objetos y balance reales). cfg_over se mezcla en battle.json.
static func db(moves: Array = [], species_list: Array = [], cfg_over: Dictionary = {}) -> GameData:
	var mv: Dictionary = {}
	for m: Dictionary in moves:
		mv[m["id"]] = m
	if not mv.has("hit"):
		mv["hit"] = move("hit")
	var sp: Dictionary = {}
	for s: Dictionary in species_list:
		sp[s["id"]] = s
	for id: String in ["alpha", "beta", "fire_mon", "ghosty", "sparky", "rocky"]:
		if not sp.has(id):
			var t: Array = {"fire_mon": ["fire"], "ghosty": ["ghost"], "sparky": ["electric"], "rocky": ["rock"]}.get(id, ["normal"])
			sp[id] = species(id, t)
	var cfg: Dictionary = GameData.read_json("res://data/balance/battle.json")
	cfg.merge(cfg_over, true)
	return GameData.from_dicts({
		"species": sp, "moves": mv,
		"types": GameData.read_json("res://data/types.json"),
		"items": GameData.read_json("res://data/items.json"),
		"gym_rules": GameData.read_json("res://data/gym_rules.json"),
		"balance": {"battle": cfg},
	})


## Config que elimina el azar: sin criticos y factor aleatorio 1.0.
static func calm_cfg() -> Dictionary:
	return {"crit_stage_probs": [0, 0, 0, 0], "roll_min": 1.0}


static func rng(seed_value: int = 1) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


## Criatura con movimientos concretos (ids de move del db).
static func mon(db_value: GameData, species_id: String, level: int, move_ids: Array, r: RandomNumberGenerator) -> PokemonInstance:
	var p: PokemonInstance = PokemonInstance.create(db_value, StringName(species_id), level, r)
	p.moves.clear()
	for id: String in move_ids:
		p.moves.append(MoveSlot.create(StringName(id), int(db_value.move(StringName(id)).get("pp", 10))))
	return p


static func engine(db_value: GameData, mine: Array, foes: Array, r: RandomNumberGenerator,
		wild: bool = true, bag: Dictionary = {}, foe_bag: Dictionary = {}) -> BattleEngine:
	var st := BattleState.new()
	st.is_wild = wild
	for p: PokemonInstance in mine:
		st.side(0).party.append(p)
	for p: PokemonInstance in foes:
		st.side(1).party.append(p)
	st.side(0).bag = bag
	st.side(1).bag = foe_bag
	var eng := BattleEngine.new(db_value, st, r)
	eng.start()
	return eng


static func types_of(events: Array[BattleEvent]) -> Array[int]:
	var out: Array[int] = []
	for e: BattleEvent in events:
		out.append(e.type)
	return out


static func keys_of(events: Array[BattleEvent]) -> Array[String]:
	var out: Array[String] = []
	for e: BattleEvent in events:
		if e.key() != "":
			out.append(e.key())
	return out


static func count_type(events: Array[BattleEvent], t: BattleEvent.Type) -> int:
	var n: int = 0
	for e: BattleEvent in events:
		if e.type == t:
			n += 1
	return n
