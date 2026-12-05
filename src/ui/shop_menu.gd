class_name ShopMenu
extends Control
## Tienda: lista de objetos con precio, selector de cantidad (1-99) y compra. La logica esta en Shop.
## `await run(shop_id)` hasta que se cierra. Los textos salen de data/dialogue/overworld_es.json.

signal closed()

var shop_id: StringName = &""
var table: Dictionary = {}
var money_label: Label
var message: Label
var content: VBoxContainer
var qty: int = 1
var current: Dictionary = {}  # {id, price}
var qty_label: Label
var _done: bool = false


func run(shop: StringName) -> void:
	shop_id = shop
	table = DataDB.data.dialogue(&"overworld_es")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := Panel.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4 * UITheme.S)
	add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var t: Label = UIKit.label("Tienda", UITheme.FONT_TITLE, UITheme.FOCUS)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	money_label = UIKit.label("", UITheme.FONT_SIZE, UITheme.TEXT)
	head.add_child(money_label)
	content = VBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(content)
	message = UIKit.label("", UITheme.FONT_SMALL, UITheme.TEXT_DIM, true)
	message.custom_minimum_size = Vector2(0, 56)
	box.add_child(message)
	_show_list()
	while not _done:
		await get_tree().process_frame
	closed.emit()
	queue_free()


func _vars(extra: Dictionary = {}) -> Dictionary:
	var v: Dictionary = DialogueText.base_vars(GameState.player, DataDB.data)
	v.merge(extra, true)
	return v


func _text(id: String, extra: Dictionary = {}) -> String:
	var out: PackedStringArray = []
	for p: String in DialogueText.resolve(table, id, _vars(extra)):
		out.append(DialogueText.clean(p))
	return "\n".join(out)


func _item_name(id: String) -> String:
	return String(DataDB.data.item(StringName(id)).get("name_es", id))


func _refresh_money() -> void:
	money_label.text = "%d ₽" % GameState.player.money


func _show_list() -> void:
	UIKit.clear(content)
	current = {}
	_refresh_money()
	var sl: Array = UIKit.scroll_list()
	content.add_child(sl[0])
	for e: Dictionary in Shop.catalog(DataDB.data.shop(shop_id)):
		var b: Button = UIKit.button("%s   %d ₽" % [_item_name(String(e["id"])), int(e["price"])], _pick.bind(e))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		(sl[1] as VBoxContainer).add_child(b)
	content.add_child(UIKit.button("Salir", func() -> void: _done = true))
	UIKit.focus_first.call_deferred(content)


func _pick(entry: Dictionary) -> void:
	current = entry
	qty = 1
	UIKit.clear(content)
	var name: String = _item_name(String(entry["id"]))
	content.add_child(UIKit.label("%s   %d ₽ c/u" % [name, int(entry["price"])], UITheme.FONT_SIZE, UITheme.FOCUS))
	content.add_child(UIKit.label("Tienes: %d" % GameState.player.item_count(StringName(entry["id"])), UITheme.FONT_SMALL, UITheme.TEXT_DIM))
	qty_label = UIKit.label("", UITheme.FONT_BIG, UITheme.TEXT)
	qty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(qty_label)
	var row := HBoxContainer.new()
	content.add_child(row)
	for step: int in [-10, -1, 1, 10]:
		var b: Button = UIKit.button("%+d" % step, _add_qty.bind(step))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	var row2 := HBoxContainer.new()
	content.add_child(row2)
	var buy: Button = UIKit.button("Comprar", _buy)
	buy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(buy)
	var back: Button = UIKit.button("Volver", _show_list)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(back)
	message.text = _text("dlg_dependiente_comprar", {"item": name, "price": int(entry["price"])})
	_update_qty()
	UIKit.focus_first.call_deferred(row2)


func _add_qty(step: int) -> void:
	qty = clampi(qty + step, 1, Shop.MAX_QTY)
	_update_qty()


func _update_qty() -> void:
	qty_label.text = "x%d  =  %d ₽" % [qty, Shop.total(int(current["price"]), qty)]


func _buy() -> void:
	var id: StringName = StringName(current["id"])
	var price: int = int(current["price"])
	var name: String = _item_name(String(id))
	if Shop.buy(GameState.player, id, qty, price):
		GameState.advance_time(&"shop")
		GameState.money_changed.emit(GameState.player.money)
		GameState.bag_changed.emit()
		message.text = _text("dlg_dependiente_compra_ok", {"item": name})
		_pick(current)
		message.text = _text("dlg_dependiente_compra_ok", {"item": name})
		_refresh_money()
	else:
		message.text = _text("dlg_dependiente_falta_dinero", {"price": Shop.total(price, qty), "item": name})
