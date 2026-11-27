extends Control
## Escena de arranque provisional (fase 0): comprueba que datos y sprites cargan.
## Muestra una clase al azar con sus 3 iniciales.


func _ready() -> void:
	var classes: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/classes.json"))["classes"]
	var c: Dictionary = classes.pick_random()
	var names: PackedStringArray = []
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	for id: String in c["starters"]:
		var sp: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/species/%s.json" % id))
		names.append(sp["name_es"])
		var tex := TextureRect.new()
		tex.texture = load(sp["sprites"]["front"])
		tex.custom_minimum_size = Vector2(64, 64)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(tex)
	add_child(row)
	row.position = Vector2((size.x - 192) / 2, 40)
	$Label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	$Label.add_theme_font_size_override("font_size", 10)
	$Label.text = "Ruta 3 · fase 0\n%s / %s\n\n\n\n\n\n%s" % [c["name"]["m"], c["name"]["f"], ", ".join(names)]
