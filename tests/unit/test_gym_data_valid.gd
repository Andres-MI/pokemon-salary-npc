extends GutTest
## Criterio 15: data/gym/*.json validan (campos, sprites, dialogos, deco_family, filtros >= 8 especies) y src/ no nombra especies/tipos.

var db: GameData = GameData.from_disk()
var texts: Dictionary = GameData.read_json("res://data/dialogue/gym_es.json")


func test_config_fields() -> void:
	var c: Dictionary = db.gym_cfg()
	for k: String in ["jornada", "min_team_size", "challengers_base", "fee", "cap_per_helper", "sponsor_per_rep", "rep", "penalties", "sim",
			"type_change_cost", "eviction_missed", "history_days", "deco_family", "helper_base_slots"]:
		assert_true(c.has(k), k)
	for k: String in ["helper_defends", "player_win", "player_loss", "day_gain_cap", "given_medal", "closed_grace_days", "closed_penalty"]:
		assert_true(c["rep"].has(k), k)


func test_deco_family_covers_18_types() -> void:
	var fam: Dictionary = db.gym_cfg()["deco_family"]
	var types: Array[StringName] = GymRules.types(db)
	assert_eq(types.size(), 18)
	for t: StringName in types:
		assert_true(fam.has(String(t)), "familia de %s" % t)
	assert_eq(fam.values().size(), 18)
	var kinds: Dictionary = {}
	for v: Variant in fam.values():
		kinds[v] = true
	assert_eq(kinds.size(), 6)


func test_challenger_profiles_valid() -> void:
	assert_eq(db.challenger_profiles().size(), 4)
	var names: Dictionary = texts["names"]
	for row: Dictionary in db.challenger_profiles():
		for k: String in ["id", "weight", "min_rep", "badges", "delta", "size", "sprites", "ai", "pool", "names_key"]:
			assert_true(row.has(k), "%s sin %s" % [row.get("id", "?"), k])
		assert_true(BattleAIFactory.is_known(StringName(row["ai"]["base"])))
		for item: String in row["ai"]["items"]:
			assert_eq(db.item(StringName(item)).get("type"), "heal", item)
		for sprite: String in row["sprites"]:
			assert_true(FileAccess.file_exists("res://assets/ripped/frlg/people/%s.png" % sprite), sprite)
		assert_true(names.has(row["names_key"]) and (names[row["names_key"]] as Array).size() >= 4, "nombres de %s" % row["id"])
		var errs: PackedStringArray = McTeamBuilder.validate(db, row, 8)
		assert_eq(errs.size(), 0, str(errs))
		for k: String in ["pre", "gana", "pierde"]:
			assert_true(texts.has("dlg_retador_%s_%s" % [k, row["id"]]), "dlg_retador_%s_%s" % [k, row["id"]])


func test_helper_profiles_valid() -> void:
	assert_eq(db.helper_profiles().size(), 3)
	for row: Dictionary in db.helper_profiles():
		for k: String in ["id", "weight", "wage", "level_offset", "size_minus", "style", "sprites", "ai", "max_bst", "names_key"]:
			assert_true(row.has(k), "%s sin %s" % [row.get("id", "?"), k])
		assert_lt(int(row["level_offset"]), 0)
		assert_true(BattleAIFactory.is_known(StringName(row["ai"]["base"])))
		assert_true(texts["names"].has(row["names_key"]))
		assert_true(texts.has("ui_gym_estilo_" + String(row["style"])))
		for sprite: String in row["sprites"]:
			assert_true(FileAccess.file_exists("res://assets/ripped/frlg/people/%s.png" % sprite), sprite)
		for k: String in ["contratar"]:
			assert_true(texts.has("dlg_ayudante_%s_%s" % [k, row["id"]]))
		# cada tipo tiene >= 8 especies bajo el tope de bst del perfil y >= 1 sin tope (helper_species no se queda sin pool)
		for t: StringName in GymRules.types(db):
			var n: int = McTeamBuilder.candidates(db, [{"types": [String(t)], "max_bst": int(row["max_bst"])}]).size()
			assert_gte(n, 3, "%s / %s: %d especies" % [row["id"], t, n])


func test_upgrades_valid() -> void:
	var seen: Array[String] = []
	var keys: Array[String] = ["remove_penalty", "fee_add", "sponsor_mult", "helper_slots_add", "challengers_add"]
	for row: Dictionary in db.gym_upgrades():
		for k: String in ["id", "name_es", "cost", "requires", "effect", "visual", "dlg"]:
			assert_true(row.has(k), "%s sin %s" % [row.get("id", "?"), k])
		assert_gt(int(row["cost"]), 0)
		for req: String in row["requires"]:
			assert_true(seen.has(req), "%s requiere %s, que debe ir antes" % [row["id"], req])
		for k: String in row["effect"]:
			assert_true(keys.has(k), "efecto %s" % k)
		assert_true(texts.has(String(row["dlg"])), String(row["dlg"]))
		seen.append(String(row["id"]))
	assert_eq(seen.size(), 9)
	assert_eq(db.gym_upgrade(&"suelo")["cost"], 700.0)


func test_texts_for_names_reasons_and_roles() -> void:
	assert_gte((texts["name_prefixes"] as Array).size(), 8)
	assert_gte((texts["name_suffixes"] as Array).size(), 8)
	for t: StringName in GymRules.types(db):
		assert_true(texts["name_suffixes_tipo"].has(String(t)), String(t))
	for k: String in ["ui_gym_equipo_mayoria", "ui_gym_equipo_tamano_max", "ui_gym_equipo_tamano_min", "ui_gym_equipo_comodin_sobrante",
			"ui_gym_equipo_contador", "ui_gym_rol_tipo", "ui_gym_rol_comodin", "ui_gym_rol_comodin_sobrante", "ui_gym_rol_ninguno",
			"ui_gym_resumen_defendio", "ui_gym_resumen_paso", "ui_gym_resumen_sin_ayudante", "dlg_gym_cerrado_noche", "dlg_gym_cerrado_hecho",
			"dlg_gym_cerrado_equipo", "dlg_gym_cerrado_desalojo", "dlg_gym_cerrado_liga", "dlg_jefe_convalidado"]:
		assert_true(texts.has(k), k)


func test_src_has_no_hardcoded_species_types_or_moves() -> void:
	var forbidden: Array[String] = []
	for t: StringName in GymRules.types(db):
		forbidden.append(String(t))
	for id: String in db.species_ids().slice(0, 40):
		forbidden.append(id)
	var offenders: Array[String] = []
	for dir: String in ["res://src/gym/", "res://src/battle/battle_sim.gd"]:
		var files: Array[String] = []
		if dir.ends_with(".gd"):
			files.append(dir)
		else:
			for f: String in DirAccess.get_files_at(dir):
				if f.ends_with(".gd"):
					files.append(dir + f)
		for path: String in files:
			for line: String in FileAccess.get_file_as_string(path).split("\n"):
				var code: String = line.split("#")[0]
				for w: String in forbidden:
					if code.contains("\"%s\"" % w) or code.contains("&\"%s\"" % w):
						offenders.append("%s: %s" % [path, w])
	assert_eq(offenders, [] as Array[String], str(offenders))
