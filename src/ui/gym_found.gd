class_name GymFound
extends Overlay
## Registro del gimnasio en el despacho: 1) tipo (los de GymRules.types), 2) equipo con validacion legible, 3) nombre entre
## 3 propuestas ("otra tanda" gratis). Firmar -> GameState.found_gym. Emite finished(true) si se registro.

signal finished(founded: bool)

var type: StringName = &""
var name_choice: String = ""
var batch: int = 0
var editor: GymTeamEditor
var _step: int = 0
var _kept_uids: Array[int] = []
var _next_btn: Button
var _msg: Label


func open_screen() -> void:
	cancelable = true
	cancelled.connect(_cancel_pressed)
	_show_step(0)


func _title(step_id: String) -> void:
	var t: Label = UIKit.label(UIKit.text("ui_gym_found_titulo"), UITheme.FONT_TITLE, UITheme.FOCUS)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var s: Label = UIKit.label(UIKit.text(step_id, {"type": GymRules.type_name(DataDB.data, type) if type != &"" else ""}), UITheme.FONT_SMALL, UITheme.TEXT, true)
	box.add_child(s)


func _show_step(step: int) -> void:
	_step = step
	UIKit.clear(box)
	editor = null
	_next_btn = null
	match step:
		0:
			_build_type()
		1:
			_build_team()
		_:
			_build_name()
	_focus.call_deferred()


func _focus() -> void:
	if is_inside_tree():
		UIKit.focus_first(root)


func _build_type() -> void:
	_title("ui_gym_found_paso_tipo")
	var db: GameData = DataDB.data
	var sl: Array = UIKit.scroll_list()
	box.add_child(sl[0])
	var types: Array[StringName] = GymRules.types(db)
	types.sort_custom(func(a: StringName, b: StringName) -> bool: return GymRules.type_name(db, a) < GymRules.type_name(db, b))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(sl[1] as VBoxContainer).add_child(grid)
	for t: StringName in types:
		var b: Button = UIKit.button(GymRules.type_name(db, t), _pick_type.bind(t))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)
	box.add_child(UIKit.button(UIKit.text("ui_gym_found_cancelar"), _cancel_pressed))


func _pick_type(t: StringName) -> void:
	if t != type:
		_kept_uids = []
	type = t
	_show_step(1)


func _build_team() -> void:
	_title("ui_gym_found_paso_equipo")
	editor = GymTeamEditor.new()
	box.add_child(editor)
	editor.setup(type, _kept_uids)
	editor.changed.connect(_on_team_changed)
	var row := HBoxContainer.new()
	box.add_child(row)
	var back: Button = UIKit.button(UIKit.text("ui_gym_found_atras"), func() -> void:
		_kept_uids = editor.uids.duplicate()
		_show_step(0))
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(back)
	_next_btn = UIKit.button(UIKit.text("ui_gym_found_siguiente"), func() -> void:
		_kept_uids = editor.uids.duplicate()
		_show_step(2))
	_next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_next_btn)
	_on_team_changed(editor.check)


func _on_team_changed(check: Dictionary) -> void:
	if _next_btn != null:
		_next_btn.disabled = not bool(check.get("ok", false))


func _build_name() -> void:
	_title("ui_gym_found_paso_nombre")
	var sl: Array = UIKit.scroll_list()
	box.add_child(sl[0])
	var names: Array[String] = GymRules.name_options(DataDB.data, type, GameState.player.mc.rng_seed, batch)
	if name_choice == "" or not names.has(name_choice):
		name_choice = names[0] if not names.is_empty() else ""
	for nm: String in names:
		var b: Button = UIKit.button(("> " if nm == name_choice else "  ") + nm, _pick_name.bind(nm))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		(sl[1] as VBoxContainer).add_child(b)
	(sl[1] as VBoxContainer).add_child(UIKit.button(UIKit.text("ui_gym_otra_tanda"), func() -> void:
		batch += 1
		name_choice = ""
		_show_step(2)))
	_msg = UIKit.label("", UITheme.FONT_SMALL, GymTeamEditor.BAD, true)
	box.add_child(_msg)
	var row := HBoxContainer.new()
	box.add_child(row)
	var back: Button = UIKit.button(UIKit.text("ui_gym_found_atras"), func() -> void: _show_step(1))
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(back)
	var sign_btn: Button = UIKit.button(UIKit.text("ui_gym_found_firmar"), _sign)
	sign_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sign_btn.disabled = name_choice == ""
	row.add_child(sign_btn)


func _pick_name(nm: String) -> void:
	name_choice = nm
	_show_step(2)


func _sign() -> void:
	var r: Dictionary = GameState.found_gym(type, name_choice, _kept_uids)
	if bool(r["ok"]):
		finished.emit(true)
		return
	_msg.text = "\n".join(GymTeamEditor.reason_lines(DataDB.data, r.get("check", {})))
	if _msg.text == "":
		_msg.text = UIKit.text("ui_gym_razon_" + String(r.get("reason", "team")))


func _cancel_pressed() -> void:
	finished.emit(false)
