class_name Screen
extends Control
## Base de las pantallas: fondo, construccion en _build(), atras con Esc/X y aceptar con Z.

var bg: ColorRect
var root_box: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg = ColorRect.new()
	bg.color = UITheme.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	root_box = VBoxContainer.new()
	root_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4 * UITheme.S)
	add_child(root_box)
	_build()
	_focus_first.call_deferred()


## Las pantallas rellenan root_box aqui.
func _build() -> void:
	pass


func _on_back() -> void:
	pass


func _focus_first() -> void:
	if is_inside_tree() and get_viewport().gui_get_focus_owner() == null:
		UIKit.focus_first(self)


func title_label(text: String) -> Label:
	var l: Label = UIKit.label(text, UITheme.FONT_TITLE, UITheme.FOCUS)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.keycode == KEY_X:
		_on_back()
		get_viewport().set_input_as_handled()
	elif k.keycode == KEY_Z:
		var f: Control = get_viewport().gui_get_focus_owner()
		if f is Button and not (f as Button).disabled:
			(f as Button).pressed.emit()
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_on_back()
		get_viewport().set_input_as_handled()
