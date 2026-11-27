class_name EvolutionDialog
extends Overlay
## "¿Qué? ¡X está evolucionando!" con confirmacion. Emite finished(evolved: bool).

signal finished(evolved: bool)

var _p: PokemonInstance
var _to: StringName


func setup(p: PokemonInstance, to: StringName) -> void:
	cancelable = false
	_p = p
	_to = to
	_ask()


func _ask() -> void:
	UIKit.clear(box)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var pics := HBoxContainer.new()
	pics.alignment = BoxContainer.ALIGNMENT_CENTER
	pics.add_child(UIKit.sprite(_p.species_id, "front", 128))
	var arrow: Label = UIKit.label("->", UITheme.FONT_TITLE, UITheme.FOCUS)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pics.add_child(arrow)
	pics.add_child(UIKit.sprite(_to, "front", 128))
	box.add_child(pics)
	var l: Label = UIKit.label(UIKit.msg("evolving", {"name": _p.name_es(UIKit.db())}), UITheme.FONT_SIZE, UITheme.TEXT, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	var row := HBoxContainer.new()
	box.add_child(row)
	var yes: Button = UIKit.button("Evolucionar", _on_yes)
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var no: Button = UIKit.button("No", _on_no)
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(yes)
	row.add_child(no)
	UIKit.focus_first.call_deferred(root)


func _on_yes() -> void:
	var old_name: String = _p.name_es(UIKit.db())
	Progression.evolve(_p, _to, UIKit.db())
	UIKit.clear(box)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var pic := UIKit.sprite(_p.species_id, "front", 128)
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(pic)
	var l: Label = UIKit.label(UIKit.msg("evolved_into", {"name": old_name, "to": _p.name_es(UIKit.db())}), UITheme.FONT_SIZE, UITheme.TEXT, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	box.add_child(UIKit.button("Continuar", func() -> void: finished.emit(true)))
	UIKit.focus_first.call_deferred(root)


func _on_no() -> void:
	UIKit.clear(box)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	var l: Label = UIKit.label(UIKit.msg("evolve_cancel", {"name": _p.name_es(UIKit.db())}), UITheme.FONT_SIZE, UITheme.TEXT, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	box.add_child(UIKit.button("Continuar", func() -> void: finished.emit(false)))
	UIKit.focus_first.call_deferred(root)
