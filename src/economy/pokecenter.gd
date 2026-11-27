class_name PokeCenter
extends RefCounted
## Centro Pokemon de pago (puro).


## max(min, per_level * suma de niveles del equipo).
static func cost(party: Array[PokemonInstance], cfg: Dictionary) -> int:
	var c: Dictionary = cfg.get("center", {})
	var sum: int = 0
	for p: PokemonInstance in party:
		sum += p.level
	return maxi(int(c.get("min", 50)), int(c.get("per_level", 10)) * sum)


## Cura al equipo y cobra lo que haya (dinero nunca < 0). Devuelve lo cobrado.
static func visit(player: PlayerState, cfg: Dictionary) -> int:
	var price: int = cost(player.party, cfg)
	var charged: int = mini(price, player.money)
	player.add_money(-charged, &"center")
	for p: PokemonInstance in player.party:
		p.heal_full()
	return charged
