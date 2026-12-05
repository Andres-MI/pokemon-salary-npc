class_name TitleScreen
extends Screen
## Titulo: "Ruta 3", Continuar (si hay guardado cargable) y Nueva partida.

var start_button: Button
var continue_button: Button
var info: Label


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
	var has_save: bool = SaveSystem.has_save()
	continue_button = UIKit.button("Continuar", _on_continue, Vector2(0, 56))
	continue_button.disabled = not has_save
	root_box.add_child(continue_button)
	start_button = UIKit.button("Nueva partida", _on_start, Vector2(0, 56))
	root_box.add_child(start_button)
	info = UIKit.label("", UITheme.FONT_SMALL, UITheme.TEXT_DIM, true)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not has_save and SaveSystem.last_error != "sin guardado":
		info.text = "No se puede continuar: %s." % SaveSystem.last_error
	root_box.add_child(info)
	var ver: Label = UIKit.label("Prototipo - fase 4", UITheme.FONT_SMALL, UITheme.TEXT_DIM)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_box.add_child(ver)
	if has_save:
		continue_button.grab_focus.call_deferred()


func _on_continue() -> void:
	if SaveSystem.load_game():
		SceneRouter.goto(&"overworld")
	else:
		info.text = "No se puede continuar: %s." % SaveSystem.last_error
		continue_button.disabled = true


func _on_start() -> void:
	if SaveSystem.has_save():
		var text: PackedStringArray = []
		for page: String in DialogueText.pages(DataDB.data.dialogue(&"overworld_es"), "dlg_confirmar_nueva_partida"):
			text.append(DialogueText.clean(page))
		var ok: bool = await Dialogs.confirm(self, " ".join(text), "Sí", "No")
		if not ok:
			return
	SceneRouter.goto(&"class_select")
