class_name PCScreen
extends Screen
## PC: lista de la caja. Mover/intercambiar con el equipo (min. 1, max. 6).
## Toca un Pokemon (queda marcado), luego "Mover" o toca uno del otro lado para intercambiar.

var sel_side: String = ""  # "party" | "box" | ""
var sel_index: int = -1
var info: Label
var party_box: VBoxContainer
var box_box: VBoxContainer
var move_button: Button


func _build() -> void:
	root_box.add_child(title_label("PC"))
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_child(cols)
	for side: String in ["party", "box"]:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.custom_minimum_size = Vector2(240, 0)
		cols.add_child(col)
		col.add_child(UIKit.label("Equipo" if side == "party" else "Caja", UITheme.FONT_SMALL, UITheme.FOCUS))
		var sl: Array = UIKit.scroll_list()
		col.add_child(sl[0])
		if side == "party":
			party_box = sl[1]
		else:
			box_box = sl[1]
	info = UIKit.label("", UITheme.FONT_SMALL, UITheme.TEXT, true)
	root_box.add_child(info)
	var row := HBoxContainer.new()
	root_box.add_child(row)
	move_button = UIKit.button("Mover", _move_selected)
	move_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(move_button)
	var back: Button = UIKit.button("Volver", _on_back)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(back)
	_refresh()


func _fill(list: VBoxContainer, side: String, mons: Array[PokemonInstance]) -> void:
	UIKit.clear(list)
	for i: int in mons.size():
		var p: PokemonInstance = mons[i]
		var mark: String = ">" if (sel_side == side and sel_index == i) else ""
		var lines: Array[String] = ["%s%s Nv%d" % [mark, p.name_es(UIKit.db()), p.level], "PS %d/%d" % [p.hp, p.max_hp()]]
		var b: Button = UIKit.rich_button(UIKit.texture(UIKit.sprite_path(p.species_id, "front")), 40, lines, 52, UITheme.FONT_SMALL)
		b.pressed.connect(_tap.bind(side, i))
		list.add_child(b)
	if mons.is_empty():
		list.add_child(UIKit.label("(vacío)", UITheme.FONT_SMALL, UITheme.TEXT_DIM))


func _refresh() -> void:
	_fill(party_box, "party", GameState.player.party)
	_fill(box_box, "box", GameState.player.box)
	move_button.disabled = sel_side == ""


func _tap(side: String, i: int) -> void:
	if sel_side != "" and sel_side != side:
		var pi: int = sel_index if sel_side == "party" else i
		var bi: int = i if sel_side == "party" else sel_index
		GameState.swap_with_box(pi, bi)
		info.text = "Intercambiados."
		sel_side = ""
		sel_index = -1
	elif sel_side == side and sel_index == i:
		sel_side = ""
		sel_index = -1
	else:
		sel_side = side
		sel_index = i
		info.text = ""
	_refresh()


func _move_selected() -> void:
	if sel_side == "party":
		if GameState.deposit(sel_index):
			info.text = "Depositado en la PC."
		else:
			info.text = "El equipo necesita al menos 1 Pokémon."
	elif sel_side == "box":
		if GameState.withdraw(sel_index):
			info.text = "Añadido al equipo."
		else:
			info.text = "El equipo está lleno (máx. %d)." % int(UIKit.db().battle_cfg().get("max_party", 6))
	sel_side = ""
	sel_index = -1
	_refresh()


func _on_back() -> void:
	SceneRouter.go_back(&"overworld")
