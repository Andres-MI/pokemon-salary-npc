class_name StarterSelectScreen
extends Screen
## Elegir 1 de los 3 iniciales de la clase (nivel 5) y confirmar.

var class_id: StringName = &""
var gender: StringName = &"m"
var starters: Array = []


func _build() -> void:
	var args: Dictionary = SceneRouter.take_args()
	class_id = StringName(args.get("class_id", ""))
	gender = StringName(args.get("gender", "m"))
	var cls: Dictionary = {}
	for c: Dictionary in UIKit.db().classes():
		if StringName(c["id"]) == class_id:
			cls = c
	starters = cls.get("starters", [])
	root_box.add_child(title_label("Elige tu inicial"))
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_child(row)
	for id: Variant in starters:
		var sid := StringName(id)
		var sp: Dictionary = UIKit.db().species(sid)
		var b: Button = UIKit.rich_button(null, 0, [], 240)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_choose.bind(sid))
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3 * UITheme.S)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		for c: Node in b.get_children():
			b.remove_child(c)
			c.queue_free()
		var pic: TextureRect = UIKit.sprite(sid, "front", 144)
		v.add_child(pic)
		var n: Label = UIKit.label(String(sp.get("name_es", "")), UITheme.FONT_SIZE)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(n)
		var t: Label = UIKit.label(UIKit.types_text(sp.get("types", [])), UITheme.FONT_SMALL, UITheme.TEXT_DIM)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(t)
		b.add_child(v)
		row.add_child(b)
	root_box.add_child(UIKit.button("Volver", _on_back))


func _choose(starter_id: StringName) -> void:
	var nm: String = String(UIKit.db().species(starter_id).get("name_es", ""))
	var ok: bool = await Dialogs.confirm(self, "¿Elegir a %s como tu inicial?" % nm, "Sí", "No",
		UIKit.texture(UIKit.sprite_path(starter_id, "front")))
	if ok:
		GameState.new_game(class_id, gender, starter_id)
		SceneRouter.goto(&"overworld")


func _on_back() -> void:
	SceneRouter.goto(&"class_select")
