class_name GymFixtures
extends RefCounted
## Utilidades de test del gimnasio: jugador con alquiler firmado y gimnasio abierto sin nombrar especies (se buscan por tipo).


static func species_of(db: GameData, type: StringName, skip: int = 0) -> StringName:
	var n: int = 0
	for id: StringName in McTeamBuilder.candidates(db, [{"types": [String(type)], "max_bst": 450}]):
		if n == skip:
			return id
		n += 1
	return &""


## Jugador con contrato de alquiler (dia 0), equipo de `team_size` Pokemon del tipo (nivel `level`) y gimnasio abierto.
static func player(db: GameData, type: StringName = &"fire", team_size: int = 2, level: int = 12, money: int = 5000, reputation: int = 0) -> PlayerState:
	var p: PlayerState = PlayerState.new_game(db, &"bug_catcher", &"f", species_of(db, type), TestFixtures.rng(1), false)
	p.money = money
	p.reputation = reputation
	p.rent = RentContract.sign(&"almazara", db.buildings()["almazara"], 0)
	p.party[0].level = level
	p.party[0].recalc_stats(db)
	for i: int in range(1, team_size):
		var mon: PokemonInstance = PokemonInstance.create(db, species_of(db, type, i), level, TestFixtures.rng(10 + i))
		p.add_pokemon(mon)
	var uids: Array[int] = []
	for m: PokemonInstance in p.party:
		uids.append(m.uid)
	var r: Dictionary = GymEconomy.open_gym(p, db, type, "Gimnasio de prueba", uids)
	assert(bool(r["ok"]))
	return p


static func hire(p: PlayerState, db: GameData, profile: String) -> void:
	for c: Dictionary in GymEconomy.hire_candidates(db, p.mc.rng_seed, p.calendar.day_index):
		if c["profile"] == profile:
			assert(GymEconomy.hire(p, db, c))
			return
	assert(false, "perfil %s fuera del tablon" % profile)


static func cal_cfg(db: GameData) -> Dictionary:
	return db.balance(&"calendar")
