class_name Shop
extends RefCounted
## Tienda (pura): compra de objetos sin venta. Dinero nunca < 0.

const MAX_QTY := 99


## Catalogo ordenado por precio: [{id, price}].
static func catalog(row: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var items: Dictionary = row.get("items", {})
	for id: String in items:
		out.append({"id": id, "price": int(items[id])})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["price"]) < int(b["price"]) or (int(a["price"]) == int(b["price"]) and String(a["id"]) < String(b["id"])))
	return out


static func total(price: int, qty: int) -> int:
	return price * qty


## Mayor cantidad (0..99) que se puede pagar.
static func max_affordable(money: int, price: int) -> int:
	if price <= 0:
		return MAX_QTY
	return clampi(money / price, 0, MAX_QTY)


## Compra qty (1..99) unidades. false si cantidad invalida o no alcanza el dinero (no cambia nada).
static func buy(p: PlayerState, item_id: StringName, qty: int, price: int) -> bool:
	if qty < 1 or qty > MAX_QTY or price < 0:
		return false
	if not p.add_money(-total(price, qty), &"shop", String(item_id)):
		return false
	p.add_item(item_id, qty)
	return true
