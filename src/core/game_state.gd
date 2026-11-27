extends Node
## Autoload GameState: envuelve PlayerState y emite senales de cambio.

signal money_changed(total: int)
signal party_changed()
signal bag_changed()
signal reputation_changed(value: int)
signal flag_changed(flag: String)

var player: PlayerState = PlayerState.new()
var world: WorldState:
	get:
		return player.world


## Partida nueva. Sin dinero ni mochila: los entrega la madre en la casa (comando start_kit).
func new_game(class_id: StringName, gender: StringName, starter_id: StringName) -> void:
	player = PlayerState.new_game(DataDB.data, class_id, gender, starter_id, RandomNumberGenerator.new(), false)
	money_changed.emit(player.money)
	party_changed.emit()
	bag_changed.emit()


func add_money(delta: int) -> bool:
	var ok: bool = player.add_money(delta)
	if ok:
		money_changed.emit(player.money)
	return ok


func add_reputation(delta: int) -> void:
	player.reputation = maxi(0, player.reputation + delta)
	reputation_changed.emit(player.reputation)


## Reputacion/flags tras un combate del overworld (ver OverworldRules). Devuelve el cambio de reputacion.
func apply_overworld_result(cmd: Dictionary, won: bool) -> int:
	var delta: int = OverworldRules.apply_battle_result(player, cmd, won, DataDB.balance(&"overworld"))
	if delta != 0:
		reputation_changed.emit(player.reputation)
	return delta


func set_flag(flag: String) -> void:
	player.world.set_flag(flag)
	flag_changed.emit(flag)


func add_item(id: StringName, qty: int) -> void:
	player.add_item(id, qty)
	bag_changed.emit()


func use_item(id: StringName) -> bool:
	var ok: bool = player.use_item(id)
	if ok:
		bag_changed.emit()
	return ok


## true si entra al equipo; false si va a la PC.
func add_pokemon(p: PokemonInstance) -> bool:
	var in_party: bool = player.add_pokemon(p, int(DataDB.data.battle_cfg().get("max_party", 6)))
	party_changed.emit()
	return in_party


func _max_party() -> int:
	return int(DataDB.data.battle_cfg().get("max_party", 6))


func deposit(party_index: int) -> bool:
	var ok: bool = player.deposit(party_index)
	party_changed.emit()
	return ok


func withdraw(box_index: int) -> bool:
	var ok: bool = player.withdraw(box_index, _max_party())
	party_changed.emit()
	return ok


func swap_with_box(party_index: int, box_index: int) -> bool:
	var ok: bool = player.swap_with_box(party_index, box_index)
	party_changed.emit()
	return ok


func swap_party(a: int, b: int) -> bool:
	var ok: bool = player.swap_party(a, b)
	party_changed.emit()
	return ok


## Cura gratis a todo el equipo (opciones de prueba).
func heal_party_free() -> void:
	for p: PokemonInstance in player.party:
		p.heal_full()
	party_changed.emit()


func trainer_team_limit() -> int:
	return player.trainer_team_limit(DataDB.data)


## Cobra y cura en el Centro. Devuelve lo cobrado.
func visit_center() -> int:
	var charged: int = PokeCenter.visit(player, DataDB.data.battle_cfg())
	money_changed.emit(player.money)
	party_changed.emit()
	return charged


## Aplica premio/multa/captura de un combate terminado.
func apply_battle_outcome(state: BattleState) -> Dictionary:
	var result: Dictionary = BattleOutcome.apply(state, player)
	player.world.last_battle = {"won": state.outcome == BattleState.Outcome.WIN,
		"lost": state.outcome == BattleState.Outcome.LOSE, "wild": state.is_wild}
	money_changed.emit(player.money)
	party_changed.emit()
	bag_changed.emit()
	return result


func to_dict() -> Dictionary:
	return player.to_dict()


func from_dict(d: Dictionary) -> void:
	player = PlayerState.from_dict(d, DataDB.data)
	money_changed.emit(player.money)
	party_changed.emit()
	bag_changed.emit()
