extends GutTest
## GymRules: mayoria estricta, comodin unico, razones y limite por reputacion. Sin nombrar especies: se buscan por tipo en el roster.

var db: GameData = GameData.from_disk()
var T: StringName = &"fire"  # el codigo de la regla no nombra tipos; el test fija uno cualquiera de los 18


func _of_type(type: StringName, other_than: StringName = &"") -> StringName:
	for id: String in db.species_ids():
		var types: Array = db.species(StringName(id)).get("types", [])
		if other_than == &"" and types.has(String(type)):
			return StringName(id)
		if other_than != &"" and not types.has(String(other_than)):
			return StringName(id)
	return &""


func _typed() -> Dictionary:
	return {"species": _of_type(T), "moves": [] as Array[StringName]}


func _plain(moves: Array[StringName] = []) -> Dictionary:
	return {"species": _of_type(&"", T), "moves": moves}


func _sig() -> StringName:
	return StringName(db.gym_rules()["signature_moves"][String(T)][0])


func _team(n_typed: int, n_plain: int, plain_moves: Array[StringName] = []) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in n_typed:
		out.append(_typed())
	for i: int in n_plain:
		out.append(_plain(plain_moves))
	return out


func test_needed_is_strict_majority() -> void:
	var expect: Dictionary = {2: 2, 3: 2, 4: 3, 5: 3, 6: 4}
	for n: int in expect:
		assert_eq(GymRules.needed(db.gym_rules(), n), expect[n], "n=%d" % n)


func test_exact_half_is_invalid_and_min_passes() -> void:
	assert_false(GymRules.validate_entries(db, T, _team(1, 1), 6)["ok"], "1 de 2 = 50%")
	assert_true(GymRules.validate_entries(db, T, _team(2, 0), 6)["ok"])
	assert_true(GymRules.validate_entries(db, T, _team(2, 1), 6)["ok"])
	assert_false(GymRules.validate_entries(db, T, _team(2, 2), 6)["ok"])
	assert_true(GymRules.validate_entries(db, T, _team(3, 1), 6)["ok"])
	assert_true(GymRules.validate_entries(db, T, _team(3, 2), 6)["ok"])
	assert_false(GymRules.validate_entries(db, T, _team(2, 3), 6)["ok"])
	assert_true(GymRules.validate_entries(db, T, _team(4, 2), 6)["ok"])
	assert_false(GymRules.validate_entries(db, T, _team(3, 3), 6)["ok"])


func test_wildcard_counts_only_once() -> void:
	var moves: Array[StringName] = [_sig()]
	var r: Dictionary = GymRules.validate_entries(db, T, _team(1, 1, moves), 6)
	assert_true(r["ok"], "1 del tipo + 1 comodin = 2 de 2")
	assert_eq(r["roles"][1]["role"], &"wildcard")
	assert_eq(r["roles"][1]["move"], String(_sig()))
	var r2: Dictionary = GymRules.validate_entries(db, T, _team(1, 2, moves), 6)
	assert_true(r2["ok"], "1 tipo + 1 comodin (el 2o no cuenta) = 2 de 3, necesita 2")
	assert_eq(r2["roles"][2]["role"], &"extra_wildcard")


func test_extra_wildcard_does_not_help() -> void:
	var moves: Array[StringName] = [_sig()]
	var r: Dictionary = GymRules.validate_entries(db, T, _team(1, 3, moves), 6)  # 1 + 1 de 4, necesita 3
	assert_false(r["ok"])
	assert_eq(r["counts"], 1)
	assert_eq(r["wildcards"], 1)
	var keys: Array = (r["reasons"] as Array).map(func(x: Dictionary) -> StringName: return x["key"])
	assert_true(keys.has(&"ui_gym_equipo_mayoria"))
	assert_true(keys.has(&"ui_gym_equipo_comodin_sobrante"))


func test_typed_mon_with_signature_move_is_not_a_wildcard() -> void:
	var moves: Array[StringName] = [_sig()]
	var e: Dictionary = {"species": _of_type(T), "moves": moves}
	var r: Dictionary = GymRules.validate_entries(db, T, [e, e] as Array[Dictionary], 6)
	assert_eq(r["roles"][0]["role"], &"counts")
	assert_eq(r["wildcards"], 0)


func test_wildcard_order_first_in_team_counts() -> void:
	var moves: Array[StringName] = [_sig()]
	var r: Dictionary = GymRules.validate_entries(db, T, [_plain(moves), _plain(moves), _typed()] as Array[Dictionary], 6)
	assert_eq(r["roles"][0]["role"], &"wildcard")
	assert_eq(r["roles"][1]["role"], &"extra_wildcard")
	assert_eq(r["roles"][2]["role"], &"counts")


func test_every_type_has_signature_moves_and_18_types() -> void:
	var types: Array[StringName] = GymRules.types(db)
	assert_eq(types.size(), 18)
	for t: StringName in types:
		assert_false((db.gym_rules()["signature_moves"][String(t)] as Array).is_empty(), String(t))
		assert_ne(GymRules.type_name(db, t), String(t), "nombre es de %s" % t)


func test_reasons_size() -> void:
	var big: Dictionary = GymRules.validate_entries(db, T, _team(3, 0), 2)
	assert_false(big["ok"])
	assert_eq(big["reasons"][0]["key"], &"ui_gym_equipo_tamano_max")
	assert_eq(big["reasons"][0]["vars"]["limit"], 2)
	var small: Dictionary = GymRules.validate_entries(db, T, _team(1, 0), 6)
	assert_false(small["ok"])
	assert_eq(small["reasons"][0]["key"], &"ui_gym_equipo_tamano_min")
	var empty: Dictionary = GymRules.validate_entries(db, T, [] as Array[Dictionary], 6)
	assert_false(empty["ok"])


func test_reason_majority_carries_numbers() -> void:
	var r: Dictionary = GymRules.validate_entries(db, T, _team(2, 2), 6)
	var maj: Dictionary = r["reasons"][0]
	assert_eq(maj["key"], &"ui_gym_equipo_mayoria")
	assert_eq(maj["vars"], {"count": 2, "total": 4, "need": 3})


func test_labels_no_count() -> void:
	var r: Dictionary = GymRules.validate_entries(db, T, _team(1, 1), 6)
	assert_eq(r["roles"][0]["role"], &"counts")
	assert_eq(r["roles"][1]["role"], &"no_count")


func test_limit_by_reputation() -> void:
	var expect: Dictionary = {0: 2, 19: 2, 20: 3, 39: 3, 40: 4, 60: 5, 80: 6}
	for rep: int in expect:
		assert_eq(GymRules.team_limit(db, rep), expect[rep], "rep %d" % rep)


func test_validate_with_real_pokemon_and_player() -> void:
	var p: PlayerState = PlayerState.new_game(db, &"bug_catcher", &"f", _of_type(T), TestFixtures.rng(1))
	p.add_pokemon(PokemonInstance.create(db, _of_type(T), 5, TestFixtures.rng(2)))
	p.gym.type = T
	p.gym.team_uids = [1, 2]
	assert_true(GymRules.validate_player(db, p)["ok"])
	p.gym.team_uids = [1, 77]
	var bad: Dictionary = GymRules.validate_player(db, p)
	assert_false(bad["ok"])
	assert_eq(bad["missing"], [77])


func test_name_options() -> void:
	var a: Array[String] = GymRules.name_options(db, T, 5, 0)
	assert_eq(a.size(), 3)
	assert_eq(a, GymRules.name_options(db, T, 5, 0))
	assert_ne(a, GymRules.name_options(db, T, 5, 1))
	for n: String in a:
		assert_string_contains(n, GymRules.type_name(db, T))
