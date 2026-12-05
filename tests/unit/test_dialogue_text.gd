extends GutTest
## DialogueText: busqueda de ids, paginas, preguntas "?" y variables.

const TABLE := {
	"a": ["Hola {player_title}.", "Tienes {money} ₽."],
	"b": "Una sola linea.",
	"q": ["?¿Pagas {price} ₽ por {item}?", "Gracias."],
	"_notas": {"x": 1},
}


func test_pages_from_array_string_and_unknown() -> void:
	assert_eq(DialogueText.pages(TABLE, "a").size(), 2)
	assert_eq(DialogueText.pages(TABLE, "b")[0], "Una sola linea.")
	assert_eq(DialogueText.pages(TABLE, "nope")[0], "nope", "id desconocido: devuelve el id")
	assert_eq(DialogueText.pages(TABLE, "_notas")[0], "_notas", "las claves _ no son dialogos")


func test_variables_are_replaced() -> void:
	var out: PackedStringArray = DialogueText.resolve(TABLE, "a", {"player_title": "Cazabichos", "money": 1000})
	assert_eq(out[0], "Hola Cazabichos.")
	assert_eq(out[1], "Tienes 1000 ₽.")
	var q: PackedStringArray = DialogueText.resolve(TABLE, "q", {"price": 200, "item": "Poké Ball"})
	assert_eq(q[0], "?¿Pagas 200 ₽ por Poké Ball?")


func test_question_detection_and_clean() -> void:
	assert_true(DialogueText.is_question("?¿Seguro?"))
	assert_false(DialogueText.is_question("¿Seguro?"))
	assert_eq(DialogueText.clean("?¿Seguro?"), "¿Seguro?")
	assert_eq(DialogueText.clean("Hola"), "Hola")


func test_ids_skip_underscore_keys() -> void:
	var ids: Array[String] = DialogueText.ids(TABLE)
	assert_eq(ids.size(), 3)
	assert_false(ids.has("_notas"))


func test_base_vars_use_class_title_by_gender() -> void:
	var db: GameData = DataDB.data
	var cls: Dictionary = db.classes()[0]
	GameState.new_game(StringName(cls["id"]), &"f", StringName(cls["starters"][0]))
	var v: Dictionary = DialogueText.base_vars(GameState.player, db)
	assert_eq(v["player_title"], String(cls["name"]["f"]))
	assert_eq(v["money"], GameState.player.money)


func test_real_overworld_dialogue_has_no_unknown_placeholders() -> void:
	var table: Dictionary = DataDB.data.dialogue(&"overworld_es")
	var known: Array[String] = ["player_title", "player", "price", "money", "item", "pokemon"]
	var re := RegEx.create_from_string("\\{([a-z_]+)\\}")
	for id: String in DialogueText.ids(table):
		for page: String in DialogueText.pages(table, id):
			for m: RegExMatch in re.search_all(page):
				assert_true(known.has(m.get_string(1)), "%s: variable {%s}" % [id, m.get_string(1)])
