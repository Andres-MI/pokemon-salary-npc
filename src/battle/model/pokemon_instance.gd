class_name PokemonInstance
extends RefCounted
## Criatura concreta (puro, serializable). Solo el engine y Progression la mutan.

const MAX_MOVES := 4

var uid: int = 0  # identificador estable (0 = sin asignar; lo da PlayerState al entrar en su equipo/PC)
var species_id: StringName = &""
var level: int = 1
var exp: int = 0
var gender: StringName = &""
var stats: Dictionary = {}
var hp: int = 1
var status: StringName = &""  # "" | par brn psn tox slp frz
var status_counter: int = 0  # turnos de sueno restantes / n de tox
var moves: Array[MoveSlot] = []


static func create(db: GameData, species_id_value: StringName, level_value: int, rng: RandomNumberGenerator) -> PokemonInstance:
	var p := PokemonInstance.new()
	var sp: Dictionary = db.species(species_id_value)
	p.species_id = species_id_value
	p.level = level_value
	p.exp = ExpCalc.exp_for_level(StringName(sp.get("growth_rate", "medium")), level_value)
	p.gender = _roll_gender(sp, rng)
	p.recalc_stats(db)
	p.hp = p.max_hp()
	for move_id: StringName in Progression.initial_moves(species_id_value, level_value, db):
		p.moves.append(MoveSlot.create(move_id, int(db.move(move_id).get("pp", 1))))
	return p


static func _roll_gender(sp: Dictionary, rng: RandomNumberGenerator) -> StringName:
	var ratio: Dictionary = sp["gender_ratio"] if sp.get("gender_ratio") is Dictionary else {}  # sin genero: null
	var m: float = float(ratio.get("m", 0.0))
	var f: float = float(ratio.get("f", 0.0))
	if m + f <= 0.0:
		return &""
	return &"m" if rng.randf() * (m + f) < m else &"f"


func max_hp() -> int:
	return int(stats.get("hp", 1))


## Recalcula stats conservando el dano recibido (PS actual += diferencia de PS max).
func recalc_stats(db: GameData) -> void:
	var old_max: int = max_hp() if not stats.is_empty() else 0
	stats = StatCalc.compute(db.species(species_id).get("base_stats", {}), level, db.battle_cfg())
	if old_max > 0:
		hp = clampi(hp + max_hp() - old_max, 0 if hp <= 0 else 1, max_hp())


func is_fainted() -> bool:
	return hp <= 0


func name_es(db: GameData) -> String:
	return String(db.species(species_id).get("name_es", String(species_id)))


func types(db: GameData) -> Array:
	return db.species(species_id).get("types", [])


## Restaura PS, PP y estado.
func heal_full() -> void:
	hp = max_hp()
	status = &""
	status_counter = 0
	for s: MoveSlot in moves:
		s.pp = s.max_pp


func to_dict() -> Dictionary:
	var ms: Array = []
	for s: MoveSlot in moves:
		ms.append(s.to_dict())
	return {
		"uid": uid, "species_id": String(species_id), "level": level, "exp": exp, "gender": String(gender),
		"hp": hp, "status": String(status), "status_counter": status_counter, "moves": ms,
	}


static func from_dict(d: Dictionary, db: GameData) -> PokemonInstance:
	var p := PokemonInstance.new()
	p.uid = int(d.get("uid", 0))
	p.species_id = StringName(d.get("species_id", ""))
	p.level = int(d.get("level", 1))
	p.exp = int(d.get("exp", 0))
	p.gender = StringName(d.get("gender", ""))
	p.recalc_stats(db)
	p.hp = clampi(int(d.get("hp", p.max_hp())), 0, p.max_hp())
	p.status = StringName(d.get("status", ""))
	p.status_counter = int(d.get("status_counter", 0))
	for m: Dictionary in d.get("moves", []):
		p.moves.append(MoveSlot.from_dict(m))
	return p
