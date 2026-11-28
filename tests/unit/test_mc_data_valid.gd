extends GutTest
## Criterio 9: cada data/mc valido (campos, sprites, dialogos, estrategia), filtros con >= 8 especies,
## calendario/balance coherentes y ninguna especie/arquetipo nombrados en src/.

var db: GameData = GameData.from_disk()
const REQUIRED: Array[String] = ["id", "name_es", "weight", "classic", "sprites", "names_key", "weakness", "ai", "team", "pool",
	"prize_mult", "exam_skill", "dlg"]


func test_at_least_one_classic_and_first_cycle_exists() -> void:
	var sched: Dictionary = db.elegidos_schedule()
	assert_false(db.mc(StringName(sched["first_cycle_archetype"])).is_empty())
	assert_true(bool(db.mc(StringName(sched["first_cycle_archetype"]))["classic"]))
	var non_classic: int = 0
	for id: String in db.mc_ids():
		non_classic += int(not bool(db.mc(StringName(id))["classic"]))
	assert_gte(non_classic, 2, "el MC secundario necesita opciones")


func test_each_archetype_is_valid() -> void:
	var texts: Dictionary = db.world_text()
	var names: Dictionary = db.dialogue(&"elegidos_es").get("names", {})
	var ids: Array[String] = db.mc_ids()
	assert_gte(ids.size(), 5)
	for id: String in ids:
		var row: Dictionary = db.mc(StringName(id))
		for k: String in REQUIRED:
			assert_true(row.has(k), "%s sin %s" % [id, k])
		assert_eq(row["id"], id)
		assert_gt(float(row["weight"]), 0.0, id)
		assert_true(BattleAIFactory.is_known(StringName(row["ai"]["base"])), "%s estrategia" % id)
		assert_true(row["ai"].has("heal_below") and row["ai"].has("items"))
		for item: String in row["ai"]["items"]:
			assert_eq(db.item(StringName(item)).get("type"), "heal", "%s item %s" % [id, item])
		assert_true(names.has(row["names_key"]) and not (names[row["names_key"]] as Array).is_empty(), "%s nombres" % id)
		for sprite: String in row["sprites"]:
			assert_true(FileAccess.file_exists("res://assets/ripped/frlg/people/%s.png" % sprite), "%s sprite %s" % [id, sprite])
		for k: String in row["dlg"]:
			assert_true(texts.has(row["dlg"][k]), "%s dialogo %s" % [id, row["dlg"][k]])
		for s: String in row["pool"].get("prefer", []):
			assert_false(db.species(StringName(s)).is_empty(), "%s prefer %s" % [id, s])
		assert_true(row["team"]["size"] is String or row["team"]["size"] is float)


func test_each_filter_has_at_least_8_base_species() -> void:
	for id: String in db.mc_ids():
		var errs: PackedStringArray = McTeamBuilder.validate(db, db.mc(StringName(id)), 8)
		assert_eq(errs.size(), 0, str(errs))
		for f: Variant in db.mc(StringName(id))["pool"]["filters"]:
			for sp: StringName in McTeamBuilder.candidates(db, [f]):
				assert_true(bool(db.species(sp)["in_base_game"]))


func test_names_have_enough_variety() -> void:
	var names: Dictionary = db.dialogue(&"elegidos_es")["names"]
	for id: String in db.mc_ids():
		if not bool(db.mc(StringName(id))["classic"]):
			assert_gte((names[db.mc(StringName(id))["names_key"]] as Array).size(), 6, id)


func test_schedule_and_balance_consistent() -> void:
	var sched: Dictionary = db.elegidos_schedule()
	var cfg: Dictionary = db.elegidos_cfg()
	assert_eq((sched["medal_day"] as Array).size(), 7)
	assert_eq((cfg["delta"] as Array).size(), 7)
	var days: Array = []
	for k: String in ["elegido", "mc"]:
		days.append_array(sched["visits"]["ruta3"][k])
	days.append_array(sched["visits"]["ayuntamiento"]["elegido"])
	var seen: Dictionary = {}
	for d: Variant in days:
		assert_false(seen.has(int(d)), "max. 1 visita por dia")
		seen[int(d)] = true
		assert_lt(int(d), int(sched["cycle_days"]))
	assert_eq(float(db.exam()["elegido_chance"]), 0.0)
	for p: String in cfg["sim_profiles"]:
		assert_true(cfg["sim_profiles"][p].has("level_delta"))


func test_src_names_no_species_moves_or_archetypes() -> void:
	var words: Array[String] = []
	for id: String in db.mc_ids():
		if id != "elegido":  # "elegido" es tambien el rol (concepto), no solo un arquetipo
			words.append(id)
	for id: String in ["pidgey", "rattata", "charizard", "pikachu", "bulbasaur", "charmander", "squirtle", "tackle", "ember"]:
		words.append(id)
	var offenders: Array[String] = []
	var stack: Array[String] = ["res://src/league", "res://src/battle", "res://src/core", "res://src/economy"]
	while not stack.is_empty():
		var dir: String = stack.pop_back()
		for sub: String in DirAccess.get_directories_at(dir):
			stack.append(dir + "/" + sub)
		for f: String in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				var code: String = FileAccess.get_file_as_string(dir + "/" + f).to_lower()
				for w: String in words:
					if code.contains('"%s"' % w) or code.contains("&\"%s\"" % w):
						offenders.append("%s/%s: %s" % [dir, f, w])
	assert_eq(offenders, [], "nombres de datos en src/")
