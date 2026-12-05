class_name BattleAction
extends RefCounted
## Accion elegida por un lado en un turno.

enum Kind { FIGHT, ITEM, SWITCH, RUN }

var kind: Kind = Kind.FIGHT
var move_index: int = 0  # FIGHT: indice en moves; -1 = Forcejeo
var item_id: StringName = &""
var target_index: int = 0  # ITEM: indice del equipo al que se aplica
var party_index: int = 0  # SWITCH


static func fight(index: int) -> BattleAction:
	var a := BattleAction.new()
	a.kind = Kind.FIGHT
	a.move_index = index
	return a


static func item(id: StringName, target: int = 0) -> BattleAction:
	var a := BattleAction.new()
	a.kind = Kind.ITEM
	a.item_id = id
	a.target_index = target
	return a


static func switch_to(index: int) -> BattleAction:
	var a := BattleAction.new()
	a.kind = Kind.SWITCH
	a.party_index = index
	return a


static func run() -> BattleAction:
	var a := BattleAction.new()
	a.kind = Kind.RUN
	return a
