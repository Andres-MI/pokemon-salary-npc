class_name RentContract
extends RefCounted
## Contrato de alquiler de un edificio (puro, serializable). Los importes salen de data/buildings.json.

var building: StringName = &""
var weekly: int = 0
var period_days: int = 7
var next_due: int = 0  # day_index del proximo cobro
var missed: int = 0
var debt: int = 0


## Coste de firma = fianza + primera semana.
static func sign_cost(row: Dictionary) -> int:
	return int(row.get("deposit", 0)) + int(row.get("weekly_rent", 0))


static func sign(building_id: StringName, row: Dictionary, today: int) -> RentContract:
	var c := RentContract.new()
	c.building = building_id
	c.weekly = int(row.get("weekly_rent", 0))
	c.period_days = maxi(1, int(row.get("rent_period_days", 7)))
	c.next_due = today + c.period_days
	return c


func is_due(day: int) -> bool:
	return day >= next_due


func days_until_due(day: int) -> int:
	return maxi(0, next_due - day)


func to_dict() -> Dictionary:
	return {"building": String(building), "weekly": weekly, "period_days": period_days,
		"next_due": next_due, "missed": missed, "debt": debt}


static func from_dict(d: Dictionary) -> RentContract:
	var c := RentContract.new()
	c.building = StringName(d.get("building", ""))
	c.weekly = int(d.get("weekly", 0))
	c.period_days = maxi(1, int(d.get("period_days", 7)))
	c.next_due = int(d.get("next_due", 0))
	c.missed = int(d.get("missed", 0))
	c.debt = int(d.get("debt", 0))
	return c
