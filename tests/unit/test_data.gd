extends GutTest
## Comprueba que los datos generados por tools/build_data.mjs son coherentes.

const TYPES_PATH := "res://data/types.json"
const CLASSES_PATH := "res://data/classes.json"
const SPECIES_DIR := "res://data/species/"


func _load_json(path: String) -> Variant:
	var text := FileAccess.get_file_as_string(path)
	assert_ne(text, "", "No se pudo leer %s" % path)
	return JSON.parse_string(text)


func test_type_chart_has_18_types() -> void:
	var data: Dictionary = _load_json(TYPES_PATH)
	assert_eq(data["types"].size(), 18)


func test_type_chart_known_matchups() -> void:
	var chart: Dictionary = _load_json(TYPES_PATH)["chart"]
	assert_eq(chart["fire"]["grass"], 2.0)
	assert_eq(chart["ghost"]["normal"], 0.0)
	assert_eq(chart["dragon"]["fairy"], 0.0)
	assert_eq(chart["water"]["water"], 0.5)


func test_species_count() -> void:
	var files := DirAccess.get_files_at(SPECIES_DIR)
	assert_eq(files.size(), 191)


func test_every_class_has_three_existing_starters() -> void:
	var classes: Array = _load_json(CLASSES_PATH)["classes"]
	assert_eq(classes.size(), 16)
	for c: Dictionary in classes:
		assert_eq(c["starters"].size(), 3, "Clase %s" % c["id"])
		for starter: String in c["starters"]:
			assert_true(FileAccess.file_exists(SPECIES_DIR + starter + ".json"), "Falta %s" % starter)


func test_species_have_official_data_and_sprites() -> void:
	for file: String in DirAccess.get_files_at(SPECIES_DIR):
		var sp: Dictionary = _load_json(SPECIES_DIR + file)
		assert_not_null(sp["name_es"], "%s sin name_es" % file)
		assert_gt(sp["catch_rate"], 0, "%s sin catch_rate" % file)
		assert_true(ResourceLoader.exists(sp["sprites"]["front"]), "%s sin sprite front" % file)
		assert_true(ResourceLoader.exists(sp["sprites"]["back"]), "%s sin sprite back" % file)
