class_name TitleScreen
extends Screen
## Titulo: "Ruta 3" y Nueva partida.

var start_button: Button


func _build() -> void:
	root_box.alignment = BoxContainer.ALIGNMENT_CENTER
	var t: Label = UIKit.label("Ruta 3", UITheme.FONT_BIG, UITheme.FOCUS)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_box.add_child(t)
	var sub: Label = UIKit.label("Eres un NPC con nómina.\nAhorra para abrir tu gimnasio.", UITheme.FONT_SMALL, UITheme.TEXT_DIM, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_box.add_child(sub)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(0, 32)
	root_box.add_child(pad)
	start_button = UIKit.button("Nueva partida", _on_start, Vector2(0, 56))
	root_box.add_child(start_button)
	var ver: Label = UIKit.label("Prototipo - fase 1", UITheme.FONT_SMALL, UITheme.TEXT_DIM)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_box.add_child(ver)


func _on_start() -> void:
	SceneRouter.goto(&"class_select")
