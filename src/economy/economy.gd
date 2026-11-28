class_name Economy
extends RefCounted
## Alquiler al cambiar de dia y meta de ahorro (estatico, puro).
## cfg_eco = data/balance/economy.json; buildings = data/buildings.json.


## Procesa el cobro del alquiler del dia `day` (llamar una vez por dia que empieza).
## Devuelve eventos [{kind: "rent", paid: bool, amount: int}]. Sin dinero: no cobra, suma missed/debt.
static func on_new_day(p: PlayerState, day: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var r: RentContract = p.rent
	if r == null:
		return out
	while r.is_due(day):
		if p.add_money(-r.weekly, &"rent", String(r.building)):
			out.append({"kind": "rent", "paid": true, "amount": r.weekly})
		else:
			r.missed += 1
			r.debt += r.weekly
			out.append({"kind": "rent", "paid": false, "amount": r.weekly})
		r.next_due += r.period_days
	return out


## Firma el contrato si hay dinero (fianza + 1a semana) y aun no hay uno. Cobra y fija el flag gym_rented.
static func sign(p: PlayerState, building_id: StringName, row: Dictionary) -> bool:
	var cost: int = RentContract.sign_cost(row)
	if p.rent != null or row.is_empty() or p.money < cost:
		return false
	if not p.add_money(-cost, &"rent", String(building_id)):
		return false
	p.rent = RentContract.sign(building_id, row, p.calendar.day_index)
	p.world.set_flag("gym_rented")
	return true


## Meta activa: la primera cuyo until_flag no este puesto -> {id, target, current}; {} si no hay.
static func active_goal(p: PlayerState, cfg_eco: Dictionary, buildings: Dictionary) -> Dictionary:
	for g: Dictionary in cfg_eco.get("goals", []):
		if p.world.has_flag(String(g.get("until_flag", ""))):
			continue
		var target: int = RentContract.sign_cost(buildings.get(String(g.get("building", "")), {}))
		return {"id": String(g.get("id", "")), "target": target, "current": mini(p.money, target)}
	return {}
