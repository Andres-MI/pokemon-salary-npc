class_name BagScreen
extends Screen
## Mochila: objetos con cantidad. Las pociones se usan fuera de combate eligiendo Pokemon.

var info: Label
var list_box: VBoxContainer


func _build() -> void:
	root_box.add_child(title_label("Mochila"))
	var sl: Array = UIKit.scroll_list()
	root_box.add_child(sl[0])
	list_box = sl[1]
	info = UIKit.label("", UITheme.FONT_SMALL, UITheme.TEXT, true)
	root_box.add_child(info)
	root_box.add_child(UIKit.button("Volver", _on_back))
	_refresh()


func _refresh() -> void:
	UIKit.clear(list_box)
	var bag: Dictionary = GameState.player.bag
	var ids: Array = bag.keys()
	ids.sort()
	for id: Variant in ids:
		var qty: int = int(bag[id])
		if qty <= 0:
			continue
		var item: Dictionary = UIKit.db().item(StringName(id))
		var b: Button = UIKit.button("%s  x%d" % [String(item.get("name_es", id)), qty], _use.bind(StringName(id)))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		list_box.add_child(b)
	if list_box.get_child_count() == 0:
		list_box.add_child(UIKit.label("La mochila está vacía.", UITheme.FONT_SIZE, UITheme.TEXT_DIM))
	UIKit.focus_first.call_deferred(list_box)


func _use(id: StringName) -> void:
	var item: Dictionary = UIKit.db().item(id)
	if String(item.get("type", "")) != "heal":
		info.text = "%s solo se usa en combate." % String(item.get("name_es", id))
		return
	var party: Array[PokemonInstance] = GameState.player.party
	var rows: Array[Dictionary] = Dialogs.party_rows(party, func(_i: int, p: PokemonInstance) -> bool: return ItemUse.can_heal(p, item))
	var idx: int = await Dialogs.pick(self, "¿A quién le das %s?" % String(item.get("name_es", id)), rows)
	if idx < 0:
		return
	if not ItemUse.can_heal(party[idx], item):
		info.text = "No tendría efecto."
		return
	if GameState.use_item(id):
		var healed: int = ItemUse.apply_heal(party[idx], item)
		GameState.party_changed.emit()
		info.text = "%s recuperó %d PS." % [party[idx].name_es(UIKit.db()), healed]
	_refresh()


func _on_back() -> void:
	SceneRouter.go_back(&"overworld")
