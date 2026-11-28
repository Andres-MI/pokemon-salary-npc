extends GutTest
## Los textos de Elegidos/MC caben en la caja de dialogo: la etiqueta hace autowrap y ninguna pagina
## (con las variables sustituidas por valores largos) pasa del alto de la caja.

var _host: Control
var _box: DialogueBox


func before_each() -> void:
	_host = Control.new()
	_host.custom_minimum_size = Vector2(512, 384)
	_host.size = Vector2(512, 384)
	add_child_autofree(_host)
	_box = DialogueBox.new()
	_host.add_child(_box)
	await get_tree().process_frame


func _fits(text: String) -> bool:
	_box.label.text = text
	_box.panel.visible = true
	await get_tree().process_frame
	var need: float = float(_box.label.get_line_count()) * float(_box.label.get_line_height())
	return need <= _box.panel.size.y - 16.0  # margenes de la etiqueta dentro del panel


func test_measure_is_meaningful() -> void:
	assert_gt(_box.panel.size.y, 60.0, "la caja tiene alto")
	_box.label.text = "palabra ".repeat(80)
	await get_tree().process_frame
	assert_gt(_box.label.get_line_count(), 3, "un texto largo se parte en varias lineas")
	assert_false(await _fits("palabra ".repeat(80)), "y el medidor detecta el desborde")


func test_label_wraps_words() -> void:
	assert_ne(_box.label.autowrap_mode, TextServer.AUTOWRAP_OFF)


func test_every_mc_page_fits_the_dialogue_box_with_long_variables() -> void:
	var db: GameData = DataDB.data
	var longest_name: String = ""
	for list: Variant in (db.dialogue(&"elegidos_es")["names"] as Dictionary).values():
		for n: Variant in list:
			if String(n).length() > longest_name.length():
				longest_name = String(n)
	var vars: Dictionary = {"name": longest_name, "archetype": "Coleccionista", "badges": 8, "day": 21, "cycle": 12, "level": 50,
		"player_title": "Entrenador", "player": "Entrenador"}
	var table: Dictionary = db.dialogue(&"elegidos_es")
	var checked: int = 0
	for id: String in DialogueText.ids(table):
		if not (table[id] is Array):
			continue
		for page: String in DialogueText.resolve(table, id, vars):
			checked += 1
			var ok: bool = await _fits(DialogueText.clean(page))
			assert_true(ok, "%s no cabe en la caja: %s (%d lineas)" % [id, page, _box.label.get_line_count()])
	assert_gt(checked, 100)
