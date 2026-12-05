class_name ListOverlay
extends Overlay
## Lista modal de filas (equipo, objetos...). Emite picked(indice); -1 = volver.

signal picked(index: int)


## rows: [{"lines": Array[String], "icon": Texture2D (opcional), "disabled": bool}]
func setup(title: String, rows: Array[Dictionary], can_cancel: bool = true) -> void:
	cancelable = can_cancel
	var t: Label = UIKit.label(title, UITheme.FONT_SIZE, UITheme.FOCUS, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var sl: Array = UIKit.scroll_list()
	box.add_child(sl[0])
	var list: VBoxContainer = sl[1]
	for i: int in rows.size():
		var r: Dictionary = rows[i]
		var lines: Array[String] = []
		for s: Variant in r.get("lines", []):
			lines.append(String(s))
		var b: Button = UIKit.rich_button(r.get("icon", null) as Texture2D, 48, lines, 60, UITheme.FONT_SMALL)
		UIKit.dim_button(b, bool(r.get("disabled", false)))
		b.pressed.connect(func() -> void: picked.emit(i))
		list.add_child(b)
	if rows.is_empty():
		list.add_child(UIKit.label("(vacío)", UITheme.FONT_SIZE, UITheme.TEXT_DIM))
	if can_cancel:
		box.add_child(UIKit.button("Volver", func() -> void: picked.emit(-1)))
		cancelled.connect(func() -> void: picked.emit(-1))
