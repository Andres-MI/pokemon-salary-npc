extends GutTest
## Economy / RentContract / meta de ahorro.

var db: GameData = GameData.from_disk()
var row: Dictionary = db.buildings()["almazara"]


func _player(money: int) -> PlayerState:
	var p := PlayerState.new()
	p.money = money
	return p


func test_sign_cost_is_deposit_plus_first_week() -> void:
	assert_eq(RentContract.sign_cost(row), 3000)


func test_sign_requires_money_and_charges() -> void:
	var p: PlayerState = _player(2999)
	assert_false(Economy.sign(p, &"almazara", row))
	assert_eq(p.money, 2999)
	assert_null(p.rent)
	p.money = 3100
	p.calendar.day_index = 4
	assert_true(Economy.sign(p, &"almazara", row))
	assert_eq(p.money, 100)
	assert_true(p.world.has_flag("gym_rented"))
	assert_eq(p.rent.next_due, 11)
	assert_eq(p.ledger.totals()["rent"], -3000)
	assert_false(Economy.sign(p, &"almazara", row), "no se firma dos veces")


func test_rent_collected_on_due_day_only() -> void:
	var p: PlayerState = _player(3600)
	Economy.sign(p, &"almazara", row)
	assert_eq(Economy.on_new_day(p, 6).size(), 0)
	var ev: Array[Dictionary] = Economy.on_new_day(p, 7)
	assert_eq(ev, [{"kind": "rent", "paid": true, "amount": 600}] as Array[Dictionary])
	assert_eq(p.money, 0)
	assert_eq(p.rent.next_due, 14)


func test_unpaid_rent_adds_debt_and_never_negative() -> void:
	var p: PlayerState = _player(3000)
	Economy.sign(p, &"almazara", row)
	p.money = 599
	var ev: Array[Dictionary] = Economy.on_new_day(p, 7)
	assert_false(ev[0]["paid"])
	assert_eq([p.money, p.rent.missed, p.rent.debt, p.rent.next_due], [599, 1, 600, 14])


func test_several_days_at_once_collects_each_period() -> void:
	var p: PlayerState = _player(3000 + 600)
	Economy.sign(p, &"almazara", row)
	var ev: Array[Dictionary] = Economy.on_new_day(p, 21)  # vencen 7, 14 y 21
	assert_eq(ev.size(), 3)
	assert_eq(p.money, 0, "solo alcanza para 1: el resto es impago")
	assert_eq(p.rent.missed, 2)


func test_rent_contract_round_trip() -> void:
	var c: RentContract = RentContract.sign(&"almazara", row, 2)
	c.missed = 1
	c.debt = 600
	var r: RentContract = RentContract.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq(r.to_dict(), c.to_dict())
	assert_true(r.is_due(9))
	assert_false(r.is_due(8))


func test_active_goal_until_flag() -> void:
	var cfg: Dictionary = db.balance(&"economy")
	var p: PlayerState = _player(1200)
	var g: Dictionary = Economy.active_goal(p, cfg, db.buildings())
	assert_eq([g["id"], g["target"], g["current"]], ["almazara", 3000, 1200])
	p.money = 5000
	assert_eq(Economy.active_goal(p, cfg, db.buildings())["current"], 3000, "min(dinero, meta)")
	p.world.set_flag("gym_rented")
	assert_true(Economy.active_goal(p, cfg, db.buildings()).is_empty())
