class_name ConfirmDialog
extends Overlay
## Pregunta si/no. Emite answered(bool).

signal answered(yes: bool)


func setup(text: String, yes_text: String = "Sí", no_text: String = "No", icon: Texture2D = null) -> void:
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	if icon != null:
		var tr := TextureRect.new()
		tr.texture = icon
		tr.custom_minimum_size = Vector2(128, 128)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		box.add_child(tr)
	var l: Label = UIKit.label(text, UITheme.FONT_SIZE, UITheme.TEXT, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	var row := HBoxContainer.new()
	box.add_child(row)
	var yes: Button = UIKit.button(yes_text, func() -> void: answered.emit(true))
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var no: Button = UIKit.button(no_text, func() -> void: answered.emit(false))
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(yes)
	row.add_child(no)
	cancelled.connect(func() -> void: answered.emit(false))
