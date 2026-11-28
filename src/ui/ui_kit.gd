class_name UIKit
extends RefCounted
## Utilidades para construir interfaz en codigo (512x384, botones >= 48 px).

const BTN_H := 24 * UITheme.S


static func db() -> GameData:
	return DataDB.data


static func button(text: String, cb: Callable = Callable(), min_size: Vector2 = Vector2(0, BTN_H)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.clip_text = true
	b.focus_mode = Control.FOCUS_ALL
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


static func label(text: String, size: int = UITheme.FONT_SIZE, color: Color = UITheme.TEXT, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## Texto de fase 3 / overworld por id (paginas unidas con salto de linea, sin el "?" de pregunta).
static func text(id: String, vars: Dictionary = {}) -> String:
	var out: PackedStringArray = []
	for p: String in DialogueText.resolve(db().world_text(), id, vars):
		out.append(DialogueText.clean(p))
	return "\n".join(out)


static func texture(path: String) -> Texture2D:
	if path != "" and ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


## side: "front" | "back"
static func sprite_path(species_id: StringName, side: String) -> String:
	return String(db().species(species_id).get("sprites", {}).get(side, ""))


static func sprite(species_id: StringName, side: String, px: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = texture(sprite_path(species_id, side))
	t.custom_minimum_size = Vector2(px, px)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func type_name(type_id: String) -> String:
	return String(db().dialogue(&"ui_es").get("types", {}).get(type_id, type_id))


static func types_text(types: Array) -> String:
	var out: PackedStringArray = []
	for t: Variant in types:
		out.append(type_name(String(t)))
	return "/".join(out)


static func status_text(status: StringName) -> String:
	if status == &"":
		return ""
	return String(db().dialogue(&"ui_es").get("status", {}).get(String(status), String(status)))


static func fill(tpl: String, params: Dictionary) -> String:
	var out: String = tpl
	for k: Variant in params.keys():
		out = out.replace("{%s}" % String(k), str(params[k]))
	return out


## Plantilla de data/dialogue/battle_es.json -> messages.
static func msg(key: String, params: Dictionary = {}) -> String:
	var tpl: String = String(db().dialogue(&"battle_es").get("messages", {}).get(key, key))
	return fill(tpl, params)


static func move_name(move_id: StringName) -> String:
	return String(db().move(move_id).get("name_es", String(move_id)))


## "Nombre Nv5  PS 12/19 PAR"
static func party_line(p: PokemonInstance) -> String:
	var s: String = "%s  Nv%d\nPS %d/%d" % [p.name_es(db()), p.level, p.hp, p.max_hp()]
	if p.is_fainted():
		s += "  DEBILITADO"
	elif p.status != &"":
		s += "  " + status_text(p.status)
	return s


## Boton alto con icono opcional y varias lineas (los hijos no capturan el raton).
static func rich_button(icon: Texture2D, icon_px: int, lines: Array[String], height: int = 32 * UITheme.S, font_size: int = UITheme.FONT_SIZE) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, height)
	b.focus_mode = Control.FOCUS_ALL
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3 * UITheme.S)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	if icon != null:
		var tr := TextureRect.new()
		tr.texture = icon
		tr.custom_minimum_size = Vector2(icon_px, icon_px)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(tr)
	var l := label("\n".join(lines), font_size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	row.add_child(l)
	b.add_child(row)
	return b


static func dim_button(b: Button, disabled: bool) -> void:
	b.disabled = disabled
	for c: Node in b.get_children():
		if c is Control:
			(c as Control).modulate = Color(1, 1, 1, 0.45 if disabled else 1.0)


## Lista desplazable (arrastre tactil, rueda, foco). Devuelve [scroll, vbox].
const SCROLL_DEADZONE := 8


static func scroll_list() -> Array:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	sc.scroll_deadzone = SCROLL_DEADZONE
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	# Arrastrar con el dedo SOBRE los botones tambien desplaza la lista (no solo en los huecos):
	# los hijos dejan pasar el evento al ScrollContainer.
	v.child_entered_tree.connect(_pass_mouse_recursive)
	return [sc, v]


static func _pass_mouse_recursive(n: Node) -> void:
	if n is Control and (n as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	for c: Node in n.get_children():
		_pass_mouse_recursive(c)


static func clear(node: Node) -> void:
	for c: Node in node.get_children():
		node.remove_child(c)
		c.queue_free()


static func first_focusable(root: Node) -> Control:
	if root is Button and not (root as Button).disabled and (root as Control).is_visible_in_tree() \
			and (root as Control).focus_mode != Control.FOCUS_NONE:
		return root as Control
	for c: Node in root.get_children():
		var f: Control = first_focusable(c)
		if f != null:
			return f
	return null


static func focus_first(root: Node) -> void:
	var f: Control = first_focusable(root)
	if f != null and f.is_inside_tree():
		f.grab_focus()
