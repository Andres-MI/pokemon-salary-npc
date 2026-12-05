extends GutTest
## Shop (compra pura) y catalogo data/shops.

var p: PlayerState


func before_each() -> void:
	p = PlayerState.new()
	p.money = 1000


func test_buy_charges_price_times_qty_and_adds_item() -> void:
	assert_true(Shop.buy(p, &"potion", 3, 100))
	assert_eq(p.money, 700)
	assert_eq(p.item_count(&"potion"), 3)


func test_buy_without_money_changes_nothing() -> void:
	assert_false(Shop.buy(p, &"hyper_potion", 2, 600))
	assert_eq(p.money, 1000, "dinero intacto")
	assert_eq(p.item_count(&"hyper_potion"), 0)


func test_buy_exact_money_leaves_zero_never_negative() -> void:
	assert_true(Shop.buy(p, &"poke_ball", 5, 200))
	assert_eq(p.money, 0)
	assert_false(Shop.buy(p, &"poke_ball", 1, 200))
	assert_eq(p.money, 0)


func test_invalid_quantities_rejected() -> void:
	assert_false(Shop.buy(p, &"potion", 0, 1))
	assert_false(Shop.buy(p, &"potion", 100, 1))
	assert_false(Shop.buy(p, &"potion", -1, 1))
	assert_eq(p.money, 1000)


func test_max_affordable_is_capped_at_99() -> void:
	assert_eq(Shop.max_affordable(1000, 200), 5)
	assert_eq(Shop.max_affordable(50, 200), 0)
	assert_eq(Shop.max_affordable(1000000, 1), 99)


func test_real_catalog_matches_spec_and_items_exist() -> void:
	var cat: Array[Dictionary] = Shop.catalog(DataDB.data.shop(&"tienda_pueblo"))
	assert_eq(cat.size(), 3)
	var prices: Dictionary = {}
	for e: Dictionary in cat:
		prices[e["id"]] = e["price"]
		assert_false(DataDB.data.item(StringName(e["id"])).is_empty(), "objeto %s existe" % e["id"])
	assert_eq(prices["poke_ball"], 200)
	assert_eq(prices["potion"], 100)
	assert_eq(prices["hyper_potion"], 600)
	assert_eq(cat[0]["id"], "potion", "ordenado por precio")
