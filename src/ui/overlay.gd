class_name Overlay
extends CanvasLayer
## Modal a pantalla completa. Vive en su propia CanvasLayer: el foco por flechas no se
## escapa a la pantalla de debajo. Esc/X cierran si `cancelable`.

signal cancelled()

var root: Control
var panel: Panel
var box: VBoxContainer
var cancelable: bool = true


func _init() -> void:
	layer = 10
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	panel = Panel.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(panel)
	box = VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5 * UITheme.S)
	root.add_child(box)


func open(host: Node) -> void:
	host.add_child(self)
	UIKit.focus_first.call_deferred(root)


func _cancel() -> void:
	if cancelable:
		cancelled.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_cancel()
		root.get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_X:
		_cancel()
		root.get_viewport().set_input_as_handled()
