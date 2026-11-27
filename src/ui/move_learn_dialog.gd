class_name MoveLearnDialog
extends Overlay
## "¿Olvidar cuál?": 4 movimientos + No aprender. Emite chosen(slot); -1 = no aprender.

signal chosen(slot: int)


func setup(p: PokemonInstance, move_id: StringName) -> void:
	cancelable = false
	var prompt: String = UIKit.msg("learn_prompt", {"name": p.name_es(UIKit.db()), "move": UIKit.move_name(move_id)})
	var l: Label = UIKit.label(prompt, UITheme.FONT_SIZE, UITheme.TEXT, true)
	box.add_child(l)
	var new_mv: Dictionary = UIKit.db().move(move_id)
	box.add_child(UIKit.label("Nuevo: %s (%s)" % [UIKit.move_name(move_id), UIKit.type_name(String(new_mv.get("type", "")))],
		UITheme.FONT_SMALL, UITheme.FOCUS))
	for i: int in p.moves.size():
		var s: MoveSlot = p.moves[i]
		var t: String = UIKit.type_name(String(UIKit.db().move(s.id).get("type", "")))
		var b: Button = UIKit.button("Olvidar %s  (%s, PP %d)" % [UIKit.move_name(s.id), t, s.max_pp], func() -> void: chosen.emit(i))
		b.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
		box.add_child(b)
	box.add_child(UIKit.button("No aprender", func() -> void: chosen.emit(-1)))
