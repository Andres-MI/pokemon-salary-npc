class_name ItemUse
extends RefCounted
## Uso de objetos fuera de combate (puro).


static func can_heal(p: PokemonInstance, item: Dictionary) -> bool:
	return String(item.get("type", "")) == "heal" and not p.is_fainted() and p.hp < p.max_hp()


## Cura segun `amount` del objeto. Devuelve los PS recuperados.
static func apply_heal(p: PokemonInstance, item: Dictionary) -> int:
	if not can_heal(p, item):
		return 0
	var before: int = p.hp
	p.hp = mini(p.max_hp(), p.hp + int(item.get("amount", 0)))
	return p.hp - before
