class_name GymTeamEditor
extends VBoxContainer
## Editor del equipo de gimnasio (lo usan el registro y la gestion): lista tus Pokemon (equipo y PC), los marcas/desmarcas
## y ves el rol de cada uno (Cuenta / Comodin / Comodin sobrante / No cuenta), el contador y los motivos en rojo.
## Todo el calculo es GymRules.validate (pura); aqui solo se pinta. Emite changed(check).

signal changed(check: Dictionary)

const BAD := Color(1.0, 0.45, 0.4)
const GOOD := Color(0.55, 0.95, 0.55)

var type: StringName = &""
var uids: Array[int] = []  # equipo elegido, en orden (el orden decide que comodin cuenta)
var check: Dictionary = {}
var limit: int = 2

var _counter: Label
var _reasons: Label
var _list: VBoxContainer
var _buttons: Dictionary = {}  # uid -> Button


func setup(gym_type: StringName, initial: Array[int]) -> void:
	type = gym_type
	uids = initial.duplicate()
	limit = GymRules.team_limit(DataDB.data, GameState.player.reputation)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_counter = UIKit.label("", UITheme.FONT_SMALL, UITheme.FOCUS, true)
	add_child(_counter)
	_reasons = UIKit.label("", UITheme.FONT_SMALL, BAD, true)
	add_child(_reasons)
	var sl: Array = UIKit.scroll_list()
	add_child(sl[0])
	_list = sl[1]
	_rebuild()


## Todos tus Pokemon: equipo de aventura y luego la PC.
static func candidates(p: PlayerState) -> Array[PokemonInstance]:
	var out: Array[PokemonInstance] = []
	out.append_array(p.party)
	out.append_array(p.box)
	return out


func team() -> Array[PokemonInstance]:
	var out: Array[PokemonInstance] = []
	for uid: int in uids:
		var m: PokemonInstance = GameState.player.find_by_uid(uid)
		if m != null:
			out.append(m)
	return out


func _toggle(uid: int) -> void:
	if uids.has(uid):
		uids.erase(uid)
	else:
		uids.append(uid)
	_rebuild()
	_regrab.call_deferred(uid)


func _regrab(uid: int) -> void:
	var b: Button = _buttons.get(uid)
	if b != null and is_instance_valid(b) and b.is_inside_tree():
		b.grab_focus()


## Etiqueta de rol (texto) segun GymRules: {role, move} -> "Cuenta: Fuego" ...
static func role_text(db: GameData, gym_type: StringName, role: Dictionary) -> String:
	match StringName(role["role"]):
		&"counts":
			return UIKit.text("ui_gym_rol_tipo", {"type": GymRules.type_name(db, gym_type)})
		&"wildcard":
			return UIKit.text("ui_gym_rol_comodin", {"move": UIKit.move_name(StringName(role["move"]))})
		&"extra_wildcard":
			return UIKit.text("ui_gym_rol_comodin_sobrante")
	return UIKit.text("ui_gym_rol_ninguno")


## Frases de los motivos de fallo de una validacion (claves y variables de GymRules).
static func reason_lines(db: GameData, check_value: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for r: Dictionary in check_value.get("reasons", []):
		var vars: Dictionary = (r.get("vars", {}) as Dictionary).duplicate()
		out.append(UIKit.text(String(r["key"]), vars))
	return out


func _rebuild() -> void:
	var db: GameData = DataDB.data
	var picked: Array[PokemonInstance] = team()
	check = GymRules.validate(db, type, picked, limit)
	if picked.size() < uids.size():  # uid que ya no existe
		check["ok"] = false
	var n: int = picked.size()
	_counter.text = "%s  |  %s" % [UIKit.text("ui_gym_equipo_limite", {"count": n, "limit": limit}),
		UIKit.text("ui_gym_equipo_contador", {"count": int(check["counts"]) + int(check["wildcards"]), "total": n, "need": int(check["need"])})]
	_counter.add_theme_color_override("font_color", GOOD if bool(check["ok"]) else UITheme.FOCUS)
	_reasons.text = "\n".join(reason_lines(db, check))
	_reasons.visible = _reasons.text != ""
	UIKit.clear(_list)
	_buttons.clear()
	var roles: Array = check["roles"]
	for m: PokemonInstance in candidates(GameState.player):
		var pos: int = uids.find(m.uid)
		var mv: Array[StringName] = []
		for s: MoveSlot in m.moves:
			mv.append(s.id)
		var tag: String
		if pos >= 0 and pos < roles.size():
			tag = "[x] " + role_text(db, type, roles[pos])
		else:
			var kind: StringName = GymRules.classify(db, type, m.species_id, mv)
			var hint: String = {&"type": "ui_gym_rol_tipo", &"wildcard": "ui_gym_rol_comodin"}.get(kind, "ui_gym_rol_ninguno")
			tag = "[ ] " + UIKit.text(hint, {"type": GymRules.type_name(db, type), "move": UIKit.move_name(StringName(GymRules.signature_move(db, type, mv)))
				if kind == &"wildcard" else ""})
		var lines: Array[String] = ["%s  Nv%d" % [m.name_es(db), m.level], tag]
		var b: Button = UIKit.rich_button(UIKit.texture(UIKit.sprite_path(m.species_id, "front")), 40, lines, 52, UITheme.FONT_SMALL)
		if pos >= 0:
			b.modulate = Color(1.0, 1.0, 0.8)
		b.pressed.connect(_toggle.bind(m.uid))
		_list.add_child(b)
		_buttons[m.uid] = b
	changed.emit(check)
