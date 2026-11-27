class_name HubScreen
extends Screen
## Hub "Ruta 3": cabecera (dinero, reputacion, limite) y accesos.

const WILD_ZONE: StringName = &"ruta3_prueba"
const TRAINER_ID: StringName = &"elegido_prueba"

var header: Label
var message: Label
var wild_button: Button
var trainer_button: Button


func _build() -> void:
	var title: Label = UIKit.label("Ruta 3", UITheme.FONT_TITLE, UITheme.FOCUS)
	root_box.add_child(title)
	header = UIKit.label("", UITheme.FONT_SMALL, UITheme.TEXT)
	root_box.add_child(header)
	var grid := GridContainer.new()
	grid.columns = 2
	root_box.add_child(grid)
	wild_button = _hub_button(grid, "Pokémon salvaje", _on_wild)
	trainer_button = _hub_button(grid, "Desafiar al Elegido", _on_trainer)
	_hub_button(grid, "Centro Pokémon", _on_center)
	_hub_button(grid, "Equipo", func() -> void: SceneRouter.goto(&"team_view"))
	_hub_button(grid, "Mochila", func() -> void: SceneRouter.goto(&"bag"))
	_hub_button(grid, "PC", func() -> void: SceneRouter.goto(&"pc"))
	var dbg: Button = UIKit.button("[PRUEBA] Opciones de prueba", func() -> void: SceneRouter.goto(&"debug_options"))
	dbg.add_theme_color_override("font_color", Color(1.0, 0.6, 0.3))
	root_box.add_child(dbg)
	message = UIKit.label("", UITheme.FONT_SMALL, UITheme.TEXT, true)
	message.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_child(message)
	GameState.money_changed.connect(func(_m: int) -> void: refresh())
	refresh()


func _hub_button(parent: Node, text: String, cb: Callable) -> Button:
	var b: Button = UIKit.button(text, cb)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(b)
	return b


func refresh() -> void:
	var pl: PlayerState = GameState.player
	header.text = "Dinero: %d   Reputación: %d   Límite de equipo: %d\nEquipo: %d/%d   PC: %d" % [
		pl.money, pl.reputation, GameState.trainer_team_limit(), pl.party.size(),
		int(UIKit.db().battle_cfg().get("max_party", 6)), pl.box.size()]


func _warn_no_able() -> bool:
	if GameState.player.has_able_pokemon():
		return false
	message.text = UIKit.msg("no_able_pokemon")
	return true


func _on_wild() -> void:
	if _warn_no_able():
		return
	SceneRouter.goto(&"battle", {"mode": "wild", "zone": WILD_ZONE})


func _on_trainer() -> void:
	if _warn_no_able():
		return
	SceneRouter.goto(&"team_picker", {"trainer_id": TRAINER_ID})


func _on_center() -> void:
	var cost: int = PokeCenter.cost(GameState.player.party, UIKit.db().battle_cfg())
	var paid: bool = GameState.player.money >= cost
	var lines: PackedStringArray = [UIKit.msg("center_welcome", {"cost": cost})]
	GameState.visit_center()
	lines.append(UIKit.msg("center_charged", {"cost": cost}) if paid else UIKit.msg("center_unpaid"))
	lines.append(UIKit.msg("center_healed"))
	message.text = "\n".join(lines)
	refresh()


func _on_back() -> void:
	pass
