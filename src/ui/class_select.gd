class_name ClassSelectScreen
extends Screen
## Elegir clase (las de data/classes.json) y chico/chica.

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
	var sl: Array = UIKit.scroll_list()
	root_box.add_child(sl[0])
	for c: Dictionary in _classes:
		var cid := StringName(c["id"])
		var b: Button = UIKit.button("", _choose_class.bind(cid))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		(sl[1] as VBoxContainer).add_child(b)
		_class_buttons.append(b)
	_refresh_names()
	root_box.add_child(UIKit.button("Volver", _on_back))


func _set_gender(g: StringName) -> void:
	gender = g
	_refresh_names()


func _refresh_names() -> void:
	for i: int in _classes.size():
		_class_buttons[i].text = String(_classes[i]["name"][String(gender)])


func _choose_class(class_id: StringName) -> void:
	SceneRouter.goto(&"starter_select", {"class_id": class_id, "gender": gender})


func _on_back() -> void:
	SceneRouter.goto(&"title")
