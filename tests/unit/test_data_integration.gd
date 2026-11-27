extends GutTest
## Humo con datos reales, textos y criterio 29 (nada de especies/movimientos en src/).

var real: GameData = GameData.from_disk()


func _gd_files(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir + f)
	for d: String in DirAccess.get_directories_at(dir):
		out.append_array(_gd_files(dir + d + "/"))
	return out


func test_new_data_files_load_and_reference_existing_species() -> void:
	assert_eq(real.item(&"poke_ball")["type"], "ball")
	assert_eq(real.item(&"potion")["amount"], 20)
	assert_eq(real.item(&"hyper_potion")["amount"], 200)
	for id: String in real.trainer(&"elegido_prueba")["pool"]:
		assert_gt(real.species(StringName(id))["learnset_level"].size(), 0, id)
	assert_eq(real.trainer(&"elegido_prueba")["items"]["hyper_potion"], 1)


func test_src_names_no_species_moves_or_classes() -> void:
	var texts: Array[String] = []
	for f: String in _gd_files("res://src/"):
		texts.append(FileAccess.get_file_as_string(f))
	var blob: String = "\n".join(texts)
	var ids: Array[String] = real.species_ids()
	for c: Dictionary in real.classes():
		ids.append(String(c["id"]))
	for k: Variant in (GameData.read_json("res://data/moves.json") as Dictionary).keys():
		ids.append(String(k))
	var offenders: Array[String] = []
	for id: String in ids:
		if blob.contains("\"%s\"" % id):
			offenders.append(id)
	# Coincidencias legitimas: mecanicas del motor (volatil "confusion", curva "medium"), no contenido.
	var allowed: Array[String] = ["confusion", "medium"]
	var bad: Array[String] = []
	for id: String in offenders:
		if not allowed.has(id):
			bad.append(id)
	assert_eq(bad, [] as Array[String], "ids de datos citados en src/")


func test_every_message_key_used_in_src_exists_in_dialogue() -> void:
	var tpl: Dictionary = real.dialogue(&"battle_es")["messages"]
	var re := RegEx.new()
	re.compile("_msg\\(\"([a-z0-9_]+)\"")
	var missing: Array[String] = []
	for f: String in _gd_files("res://src/"):
		for m: RegExMatch in re.search_all(FileAccess.get_file_as_string(f)):
			if not tpl.has(m.get_string(1)):
				missing.append(m.get_string(1))
	var dynamic: Array[String] = ["status_par", "status_brn", "status_psn", "status_tox", "status_slp", "status_frz",
		"hurt_by_brn", "hurt_by_psn", "hurt_by_tox", "shake_0", "shake_1", "shake_2", "shake_3",
		"stat_rose", "stat_rose_sharply", "stat_fell", "stat_fell_sharply", "fully_paralyzed", "is_asleep",
		"woke_up", "thawed", "is_frozen", "drained", "recoil", "healed", "fainted_foe", "fainted_trainer_mon"]
	for k: String in dynamic:
		if not tpl.has(k):
			missing.append(k)
	assert_eq(missing, [] as Array[String])


func test_dialogue_templates_use_known_placeholders() -> void:
	var known: Array[String] = ["name", "move", "n", "item", "trainer", "stat", "old_move", "cost", "money", "to"]
	var re := RegEx.new()
	re.compile("\\{([a-z_]+)\\}")
	var tpl: Dictionary = real.dialogue(&"battle_es")["messages"]
	for k: String in tpl:
		for m: RegExMatch in re.search_all(String(tpl[k])):
			assert_true(known.has(m.get_string(1)), "%s: {%s}" % [k, m.get_string(1)])


func test_fuzz_real_battles_terminate_without_errors() -> void:
	var r := TestFixtures.rng(123)
	var finished: int = 0
	for n: int in 60:
		var party: Array[PokemonInstance] = []
		for i: int in 3:
			party.append(PokemonInstance.create(real, StringName(["pidgey", "rattata", "machop", "oddish"][r.randi_range(0, 3)]), r.randi_range(5, 20), r))
		var wild: bool = n % 2 == 0
		var eng: BattleEngine
		var bag: Dictionary = {"poke_ball": 3, "potion": 2}
		if wild:
			eng = BattleFactory.wild(real, &"ruta3_prueba", party, bag, r)
		else:
			var picked: Array[PokemonInstance] = BattleFactory.pick_team(party, [0, 1] as Array[int], 2)
			eng = BattleFactory.trainer(real, &"elegido_prueba", party, picked, bag, r)
		eng.start()
		var guard: int = 0
		while not eng.is_over() and guard < 300:
			guard += 1
			var actions: Array[BattleAction] = eng.legal_actions(0)
			var ev: Array[BattleEvent]
			if eng.state.side(0).pending_switch:
				ev = eng.resolve_forced_switch(0, (actions[0] as BattleAction).party_index)
			else:
				ev = eng.resolve_turn_auto(actions[r.randi_range(0, actions.size() - 1)])
			for e: BattleEvent in ev:
				if e.type == BattleEvent.Type.MOVE_LEARN_PROMPT:
					Progression.learn_move(e.data["pokemon"], e.data["move_id"], -1, real)
		if eng.is_over():
			finished += 1
			BattleMessages.text(BattleEvent.make(BattleEvent.Type.MESSAGE, {"key": "caught", "name": "x"}), real.dialogue(&"battle_es"))
	assert_eq(finished, 60)
