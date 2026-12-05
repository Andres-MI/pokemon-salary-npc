class_name PlayerState
extends RefCounted
## Estado del jugador (puro, serializable).

const MAX_PARTY := 6

var class_id: StringName = &""
var gender: StringName = &"m"
var money: int = 0
var bag: Dictionary = {}  # item_id (String) -> cantidad
var party: Array[PokemonInstance] = []
var box: Array[PokemonInstance] = []
var reputation: int = 0
var world: WorldState = WorldState.new()
var calendar: Calendar = Calendar.new()
var ledger: Ledger = Ledger.new()
var rent: RentContract = null  # null = sin contrato
var mc: McState = McState.new()  # Elegidos/MC (save: `elegidos`)
var gym: GymState = GymState.new()  # gimnasio (save: `gym`)
var next_uid: int = 1  # siguiente uid de Pokemon propio
var counters: Dictionary = {}  # String -> int (civil_start_day, work_done_day...)


## Partida nueva: dinero y objetos de balance/battle.json -> start, inicial a nivel 5.
static func new_game(db: GameData, class_id_value: StringName, gender_value: StringName,
		starter_id: StringName, rng: RandomNumberGenerator, grant_start_kit: bool = true) -> PlayerState:
	var p := PlayerState.new()
	p.calendar = Calendar.from_cfg(db.balance(&"calendar"))
	p.ledger.day = p.calendar.day_index
	p.mc = McState.new_seeded(rng.randi())
	p.class_id = class_id_value
	p.gender = gender_value
	if grant_start_kit:
		p.grant_start_kit(db)
	p.add_pokemon(PokemonInstance.create(db, starter_id, 5, rng))
	var st: Dictionary = db.balance(&"overworld").get("start", {})
	p.world.map_id = StringName(st.get("map", ""))
	var c: Array = st.get("cell", [0, 0])
	p.world.cell = Vector2i(int(c[0]), int(c[1]))
	p.world.facing = Dir.from_name(String(st.get("facing", "down")))
	return p


## Dinero y objetos iniciales de balance/battle.json -> start (la madre los entrega en el juego).
func grant_start_kit(db: GameData) -> void:
	var start: Dictionary = db.battle_cfg().get("start", {})
	add_money(int(start.get("money", 0)), &"start")
	for id: String in start.get("items", {}):
		bag[id] = int(bag.get(id, 0)) + int(start["items"][id])


## UNICO punto que cambia `money` y lo anota en el Ledger. false si el resultado seria negativo (no se aplica).
func add_money(delta: int, reason: StringName = &"other", detail: String = "") -> bool:
	if money + delta < 0:
		return false
	money += delta
	ledger.record(delta, reason, detail)
	return true


func counter(key: String, default_value: int = -1) -> int:
	return int(counters.get(key, default_value))


func add_item(id: StringName, qty: int) -> void:
	bag[String(id)] = maxi(0, int(bag.get(String(id), 0)) + qty)


func item_count(id: StringName) -> int:
	return int(bag.get(String(id), 0))


func use_item(id: StringName) -> bool:
	if item_count(id) <= 0:
		return false
	bag[String(id)] = item_count(id) - 1
	return true


## true si entra en el equipo; false si va a la PC (equipo lleno).
func add_pokemon(p: PokemonInstance, max_party: int = MAX_PARTY) -> bool:
	assign_uid(p)
	if party.size() < max_party:
		party.append(p)
		return true
	box.append(p)
	return false


## Equipo -> PC. false si es el ultimo del equipo o el indice no existe.
func deposit(party_index: int) -> bool:
	if party.size() <= 1 or party_index < 0 or party_index >= party.size():
		return false
	box.append(party.pop_at(party_index))
	return true


## PC -> equipo. false si el equipo esta lleno o el indice no existe.
func withdraw(box_index: int, max_party: int = MAX_PARTY) -> bool:
	if party.size() >= max_party or box_index < 0 or box_index >= box.size():
		return false
	party.append(box.pop_at(box_index))
	return true


## Intercambia un Pokemon del equipo con uno de la PC (el tamano del equipo no cambia).
func swap_with_box(party_index: int, box_index: int) -> bool:
	if party_index < 0 or party_index >= party.size() or box_index < 0 or box_index >= box.size():
		return false
	var tmp: PokemonInstance = party[party_index]
	party[party_index] = box[box_index]
	box[box_index] = tmp
	return true


## Intercambia dos posiciones del equipo (el primero sale primero).
func swap_party(a: int, b: int) -> bool:
	if a < 0 or b < 0 or a >= party.size() or b >= party.size():
		return false
	var tmp: PokemonInstance = party[a]
	party[a] = party[b]
	party[b] = tmp
	return true


## Da un uid unico a un Pokemon propio que aun no lo tiene.
func assign_uid(mon: PokemonInstance) -> void:
	if mon.uid <= 0:
		mon.uid = next_uid
		next_uid += 1


## Pokemon propio (equipo o PC) por uid; null si no esta (liberado).
func find_by_uid(uid: int) -> PokemonInstance:
	for m: PokemonInstance in party:
		if m.uid == uid:
			return m
	for m: PokemonInstance in box:
		if m.uid == uid:
			return m
	return null


func trainer_team_limit(db: GameData) -> int:
	return db.team_size_for_reputation(reputation)


func has_able_pokemon() -> bool:
	for p: PokemonInstance in party:
		if not p.is_fainted():
			return true
	return false


func to_dict() -> Dictionary:
	var pa: Array = []
	for p: PokemonInstance in party:
		pa.append(p.to_dict())
	var bx: Array = []
	for p: PokemonInstance in box:
		bx.append(p.to_dict())
	return {"class_id": String(class_id), "gender": String(gender), "money": money, "bag": bag.duplicate(),
		"party": pa, "box": bx, "reputation": reputation, "world": world.to_dict(),
		"calendar": calendar.to_dict(), "ledger": ledger.to_dict(),
		"rent": rent.to_dict() if rent != null else {}, "elegidos": mc.to_dict(), "gym": gym.to_dict(), "next_uid": next_uid, "counters": counters.duplicate()}


static func from_dict(d: Dictionary, db: GameData) -> PlayerState:
	var s := PlayerState.new()
	s.class_id = StringName(d.get("class_id", ""))
	s.gender = StringName(d.get("gender", "m"))
	s.money = int(d.get("money", 0))
	for k: String in d.get("bag", {}):
		s.bag[k] = int(d["bag"][k])
	for pd: Dictionary in d.get("party", []):
		s.party.append(PokemonInstance.from_dict(pd, db))
	for pd: Dictionary in d.get("box", []):
		s.box.append(PokemonInstance.from_dict(pd, db))
	s.reputation = int(d.get("reputation", 0))
	s.world = WorldState.from_dict(d.get("world", {}))
	s.calendar = Calendar.from_dict(d.get("calendar", {}))
	s.ledger = Ledger.from_dict(d.get("ledger", {}))
	var rd: Dictionary = d.get("rent", {})
	s.rent = RentContract.from_dict(rd) if not rd.is_empty() else null
	s.mc = McState.from_dict(d.get("elegidos", {}))
	s.gym = GymState.from_dict(d.get("gym", {}))
	s.next_uid = maxi(1, int(d.get("next_uid", 1)))
	for m: PokemonInstance in s.party + s.box:  # saves sin uid o mezclados: nunca dos iguales
		if m.uid <= 0:
			s.assign_uid(m)
		else:
			s.next_uid = maxi(s.next_uid, m.uid + 1)
	for k: Variant in d.get("counters", {}):
		s.counters[String(k)] = int(d["counters"][k])
	return s
