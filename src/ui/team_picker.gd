class_name TeamPickerScreen
extends Screen
## Elegir hasta N Pokemon (N = limite por reputacion) para el combate de entrenador.
## El orden de seleccion es el orden de salida.

var trainer_id: StringName = &""
var mc_visit: StringName = &""  # visita de Elegido/MC (combate mode "mc"); vacio = entrenador normal
var return_to: StringName = &""  # overworld: te han retado, no se puede volver atras
var limit: int = 1
var selected: Array[int] = []
var go_button: Button
var info: Label
var _rows: Array[Button] = []


func _build() -> void:
	var args: Dictionary = SceneRouter.take_args()
	trainer_id = StringName(args.get("trainer_id", ""))
	mc_visit = StringName(args.get("mc_visit", ""))
	return_to = StringName(args.get("return_to", ""))
	var party: Array[PokemonInstance] = GameState.player.party
	limit = mini(GameState.trainer_team_limit(), BattleFactory.eligible_indices(party).size())
	limit = maxi(1, limit)
	root_box.add_child(title_label("¿A quién sacas?"))
	info = UIKit.label("", UITheme.FONT_SMALL, UITheme.TEXT_DIM, true)
	root_box.add_child(info)
	var sl: Array = UIKit.scroll_list()
	root_box.add_child(sl[0])
	for i: int in party.size():
		var p: PokemonInstance = party[i]
		var lines: Array[String] = []
		for ln: String in UIKit.party_line(p).split("\n"):
			lines.append(ln)
		var b: Button = UIKit.rich_button(UIKit.texture(UIKit.sprite_path(p.species_id, "front")), 48, lines, 60, UITheme.FONT_SMALL)
		UIKit.dim_button(b, p.is_fainted())
		b.pressed.connect(_toggle.bind(i))
		(sl[1] as VBoxContainer).add_child(b)
		_rows.append(b)
	var row := HBoxContainer.new()
	root_box.add_child(row)
	go_button = UIKit.button("Combatir", _go)
	go_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(go_button)
	if return_to == &"":
		var back: Button = UIKit.button("Volver", _on_back)
		back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(back)
	_refresh()


func _toggle(i: int) -> void:
	if selected.has(i):
		selected.erase(i)
	elif selected.size() < limit:
		selected.append(i)
	else:
		info.text = "Máximo %d Pokémon." % limit
		return
	_refresh()


func _refresh() -> void:
	info.text = "Elige hasta %d (el primero sale primero). Elegidos: %d" % [limit, selected.size()]
	go_button.disabled = selected.is_empty()
	var party: Array[PokemonInstance] = GameState.player.party
	for i: int in _rows.size():
		var lbl: Label = _rows[i].get_child(0).get_child(_rows[i].get_child(0).get_child_count() - 1) as Label
		var base: PackedStringArray = UIKit.party_line(party[i]).split("\n")
		var order: int = selected.find(i)
		lbl.text = ("[%d] " % (order + 1) if order >= 0 else "") + "\n".join(base)


func _go() -> void:
	var picked: Array[PokemonInstance] = BattleFactory.pick_team(GameState.player.party, selected, limit)
	if picked.is_empty():
		info.text = "Selección no válida."
		return
	if mc_visit != &"":
		SceneRouter.goto(&"battle", {"mode": "mc", "visit": mc_visit, "picked": selected.duplicate(), "return_to": return_to})
		return
	SceneRouter.goto(&"battle", {"mode": "trainer", "trainer_id": trainer_id, "picked": selected.duplicate(), "return_to": return_to})


func _on_back() -> void:
	if return_to == &"":
		SceneRouter.go_back(&"overworld")
