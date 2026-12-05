class_name ClassSelectScreen
extends Screen
## Elegir clase (las de data/classes.json) y chico/chica.

const GRID_COLUMNS := 4

var gender: StringName = &"m"
var _class_buttons: Array[Button] = []
var _classes: Array = []


func _build() -> void:
	_classes = UIKit.db().classes()
	root_box.add_child(title_label("Elige tu clase"))
	var row := HBoxContainer.new()
	root_box.add_child(row)
	var group := ButtonGroup.new()
	for g: Array in [[&"m", "Chico"], [&"f", "Chica"]]:
		var b: Button = UIKit.button(String(g[1]))
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = (g[0] == gender)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_set_gender.bind(g[0]))
		row.add_child(b)
	# Cuadricula sin scroll (en movil el scroll entre botones era incomodo): cabe entera a 512x384.
	var grid := GridContainer.new()
	grid.columns = GRID_COLUMNS
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	root_box.add_child(grid)
	for c: Dictionary in _classes:
		var cid := StringName(c["id"])
		var b: Button = UIKit.button("", _choose_class.bind(cid))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", UITheme.FONT_SMALL - 2)
		b.add_theme_constant_override("h_separation", 2)
		b.clip_text = false
		var sb: StyleBox = b.get_theme_stylebox("normal").duplicate()
		sb.content_margin_left = 3
		sb.content_margin_right = 3
		for st: String in ["normal", "hover", "pressed", "focus", "disabled"]:
			var sbs: StyleBox = b.get_theme_stylebox(st).duplicate()
			sbs.content_margin_left = 3
			sbs.content_margin_right = 3
			b.add_theme_stylebox_override(st, sbs)
		grid.add_child(b)
		_class_buttons.append(b)
	_refresh_names()
	root_box.add_child(UIKit.button("Volver", _on_back))


func _set_gender(g: StringName) -> void:
	gender = g
	_refresh_names()


func _refresh_names() -> void:
	for i: int in _classes.size():
		_class_buttons[i].text = String(_classes[i]["name"][String(gender)])
		_class_buttons[i].icon = _sprite_icon(String(_classes[i].get("sprite", {}).get(String(gender), "")))


## Primer fotograma (quieto mirando abajo) del sprite de mapa de la clase.
func _sprite_icon(sprite_name: String) -> Texture2D:
	var path := CharFrames.sprite_path(sprite_name)
	if sprite_name == "" or not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	var lay: Dictionary = CharFrames.layout(Vector2i(tex.get_size()), CharFrames.definition())
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = Rect2(CharFrames.frame_rect(0, lay["frame"]))
	return at


func _choose_class(class_id: StringName) -> void:
	SceneRouter.goto(&"starter_select", {"class_id": class_id, "gender": gender})


func _on_back() -> void:
	SceneRouter.goto(&"title")
