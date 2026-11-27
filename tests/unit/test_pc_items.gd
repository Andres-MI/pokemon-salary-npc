extends GutTest
## PC (equipo min. 1, max. 6), reordenar equipo y uso de objetos fuera de combate.

var real: GameData = GameData.from_disk()


func _player(extra: int) -> PlayerState:
	var p: PlayerState = PlayerState.new_game(real, &"bug_catcher", &"m", &"caterpie", TestFixtures.rng(1))
	for i: int in extra:
		p.party.append(PokemonInstance.create(real, &"pidgey", 3 + i, TestFixtures.rng(i)))
	return p


func test_deposit_keeps_at_least_one() -> void:
	var p: PlayerState = _player(1)
	assert_true(p.deposit(0))
	assert_false(p.deposit(0), "el ultimo no se puede depositar")
	assert_eq(p.party.size(), 1)
	assert_eq(p.box.size(), 1)


func test_withdraw_respects_max_party() -> void:
	var p: PlayerState = _player(5)
	p.box.append(PokemonInstance.create(real, &"pidgey", 3, TestFixtures.rng(9)))
	assert_eq(p.party.size(), 6)
	assert_false(p.withdraw(0, 6))
	assert_true(p.deposit(5))
	assert_true(p.withdraw(0, 6))
	assert_eq(p.party.size(), 6)


func test_swap_with_box_and_reorder() -> void:
	var p: PlayerState = _player(1)
	var boxed: PokemonInstance = PokemonInstance.create(real, &"pidgey", 7, TestFixtures.rng(2))
	p.box.append(boxed)
	assert_true(p.swap_with_box(0, 0))
	assert_eq(p.party[0], boxed)
	assert_eq(p.party.size(), 2)
	var second: PokemonInstance = p.party[1]
	assert_true(p.swap_party(0, 1))
	assert_eq(p.party[0], second)
	assert_false(p.swap_party(0, 5))


func test_heal_item_rules() -> void:
	var potion: Dictionary = real.item(&"potion")
	var p: PokemonInstance = PokemonInstance.create(real, &"pidgey", 5, TestFixtures.rng(1))
	assert_false(ItemUse.can_heal(p, potion), "lleno")
	p.hp = 1
	assert_true(ItemUse.can_heal(p, potion))
	assert_eq(ItemUse.apply_heal(p, potion), p.max_hp() - 1, "no pasa de PSmax")
	p.hp = 0
	assert_false(ItemUse.can_heal(p, potion), "caido")
	assert_false(ItemUse.can_heal(p, real.item(&"poke_ball")))
