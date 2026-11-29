class_name GymMenu
extends Overlay
## Gestion del gimnasio (mostrador y pausa): pestanas Equipo, Ayudantes (contratar/despedir), Mejoras (comprar), Cambiar tipo
## e Informe, y el boton "Abrir jornada". Todo el estado lo cambia GameState; aqui solo se pinta y se confirma.
## Emite finished({open, purchased: [id], hired: [{name, wage, profile}], fired: [{name}], type_changed, map_changed}).

signal finished(result: Dictionary)

enum Tab { TEAM, HELPERS, UPGRADES, TYPE, REPORT }

const BAD := Color(1.0, 0.45, 0.4)
const GOOD := Color(0.55, 0.95, 0.55)

static var auto_open: bool = false  # tests (Dialogs.auto_mode): el mostrador "elige" abrir jornada

var tab: int = Tab.TEAM
var allow_open: bool = true  # false desde la pausa (la jornada se abre en el mostrador)
var result: Dictionary = {"open": false, "purchased": [], "hired": [], "fired": [], "type_changed": false}
var editor: GymTeamEditor
var _header: Label
var _body: VBoxContainer
var _tab_buttons: Array[Button] = []
var _status: Label
var _open_btn: Button
var _history: bool = false


func open_screen(start_tab: int = Tab.TEAM, can_open: bool = true) -> void:
	allow_open = can_open
	cancelable = true
	cancelled.connect(_close)
	_header = UIKit.label("", UITheme.FONT_SIZE, UITheme.FOCUS)
	_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_header)
	var tabs := HBoxContainer.new()
	box.add_child(tabs)
	var ids: Array[String] = ["ui_gym_tab_equipo", "ui_gym_tab_ayudantes", "ui_gym_tab_mejoras", "ui_gym_tab_tipo_corto", "ui_gym_tab_informe"]
	for i: int in ids.size():
		var b: Button = UIKit.button(UIKit.text(ids[i]), _select.bind(i))
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", UITheme.FONT_SMALL - 1)
		b.clip_text = false
		tabs.add_child(b)
		_tab_buttons.append(b)
	_body = VBoxContainer.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_body)
	_status = UIKit.label("", UITheme.FONT_SMALL, UITheme.TEXT, true)
	box.add_child(_status)
	var row := HBoxContainer.new()
	box.add_child(row)
	_open_btn = UIKit.button(UIKit.text("ui_gym_abrir_jornada"), _open_day)
	_open_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_open_btn)
	var back: Button = UIKit.button(UIKit.text("ui_gym_volver"), _close)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(back)
	_select(start_tab)


func _refresh_header() -> void:
	var p: PlayerState = GameState.player
	_header.text = "%s - %d ₽ - rep %d" % [p.gym.name, p.money, p.reputation]
	var av: Dictionary = GameState.gym_availability()
	_open_btn.visible = allow_open
	_open_btn.disabled = not bool(av["open"])
	if allow_open and not bool(av["open"]):
		_status.text = UIKit.text("ui_gym_razon_" + String(av["reason"]))
		if String(av["reason"]) == "team":
			var lines: Array[String] = GymTeamEditor.reason_lines(DataDB.data, av["check"])
			if not lines.is_empty():
				_status.text = "\n".join(lines)
		_status.add_theme_color_override("font_color", BAD)
	else:
		_status.text = ""


func _select(i: int, note: String = "") -> void:
	tab = i
	editor = null
	_history = false
	UIKit.clear(_body)
	for k: int in _tab_buttons.size():
		_tab_buttons[k].set_pressed_no_signal(k == i)
	match i:
		Tab.TEAM:
			_build_team()
		Tab.HELPERS:
			_build_helpers()
		Tab.UPGRADES:
			_build_upgrades()
		Tab.TYPE:
			_build_type()
		_:
			_build_report()
	_refresh_header()
	if note != "":
		_status.text = note
		_status.add_theme_color_override("font_color", UITheme.TEXT)
	_focus.call_deferred(_body)


func _focus(n: Node) -> void:
	if is_inside_tree() and is_instance_valid(n) and n.is_inside_tree():
		UIKit.focus_first(n)


func _say(text: String, good: bool = true) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", GOOD if good else BAD)


## Primer fotograma (de frente) de la hoja de un personaje, como icono.
static func portrait(sprite_name: String) -> Texture2D:
	var tex: Texture2D = UIKit.texture(CharFrames.sprite_path(sprite_name))
	if tex == null:
		return null
	var def: Dictionary = CharFrames.definition()
	var lay: Dictionary = CharFrames.layout(Vector2i(tex.get_size()), def)
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = Rect2(CharFrames.frame_rect(int(def.get("idle", {}).get("down", 0)), lay["frame"] as Vector2i))
	return at


# ---------------------------------------------------------------- Equipo

func _build_team() -> void:
	editor = GymTeamEditor.new()
	_body.add_child(editor)
	editor.setup(GameState.player.gym.type, GameState.player.gym.team_uids)
	_body.add_child(UIKit.button(UIKit.text("ui_gym_equipo_guardar"), _save_team))


func _save_team() -> void:
	var r: Dictionary = GameState.set_gym_team(editor.uids)
	if bool(r["ok"]):
		_refresh_header()
		_say(UIKit.text("ui_gym_equipo_guardado"))
	else:
		_say(UIKit.text("ui_gym_equipo_rechazado"), false)


# ---------------------------------------------------------------- Ayudantes

func _build_helpers() -> void:
	var db: GameData = DataDB.data
	var p: PlayerState = GameState.player
	var sl: Array = UIKit.scroll_list()
	_body.add_child(sl[0])
	var list: VBoxContainer = sl[1]
	var slots: int = p.gym.helper_slots(db)
	list.add_child(UIKit.label(UIKit.text("ui_gym_ayudantes_plantilla", {"count": p.gym.helpers.size(), "limit": slots,
		"total": GymEconomy.weekly_wages(p, db)}), UITheme.FONT_SMALL, UITheme.FOCUS, true))
	var avg: int = p.gym.leader_avg(p)
	for i: int in p.gym.helpers.size():
		var h: Dictionary = p.gym.helpers[i]
		var info: Dictionary = ChallengerGenerator.helper_info(db, h)
		var prof: Dictionary = info["profile"]
		var lines: Array[String] = []
		if int(h.get("wage_unpaid", 0)) > 0:
			lines.append(UIKit.text("ui_gym_ayudante_huelga", {"name": info["name"], "amount": int(h["wage_unpaid"])}))
		else:
			lines.append(UIKit.text("ui_gym_ayudante_linea", {"name": info["name"], "level": ChallengerGenerator.helper_level(prof, avg),
				"style": UIKit.text("ui_gym_estilo_" + String(prof.get("style", "ofensivo"))), "wage": int(prof.get("wage", 0))}))
		lines.append(UIKit.text("ui_gym_ayudante_estado_ok") + "  -  " + UIKit.text("ui_gym_ayudante_despedir"))
		var b: Button = UIKit.rich_button(portrait(String(info["sprite"])), 40, lines, 60, UITheme.FONT_SMALL)
		b.pressed.connect(_fire.bind(i))
		list.add_child(b)
	list.add_child(UIKit.label(UIKit.text("ui_gym_ayudantes_tablon", {"day": p.calendar.day_index / 7 + 1}), UITheme.FONT_SMALL, UITheme.FOCUS, true))
	var shown: int = 0
	for cand: Dictionary in GymEconomy.hire_candidates(db, p.mc.rng_seed, p.calendar.day_index):
		var hired: bool = false
		for h: Dictionary in p.gym.helpers:
			if int(h["seed"]) == int(cand["seed"]) and String(h["profile"]) == String(cand["profile"]):
				hired = true
		if hired:
			continue
		shown += 1
		var prof2: Dictionary = db.helper_profile(StringName(cand["profile"]))
		var lines2: Array[String] = [UIKit.text("ui_gym_ayudante_linea", {"name": cand["name"], "level": ChallengerGenerator.helper_level(prof2, avg),
			"style": UIKit.text("ui_gym_estilo_" + String(cand["style"])), "wage": int(cand["wage"])}),
			UIKit.text("ui_gym_ayudante_contratar") if p.gym.helpers.size() < slots else UIKit.text("ui_gym_ayudante_sin_cupo")]
		var b2: Button = UIKit.rich_button(portrait(String(cand["sprite"])), 40, lines2, 60, UITheme.FONT_SMALL)
		UIKit.dim_button(b2, p.gym.helpers.size() >= slots or p.money < int(cand["wage"]))
		b2.pressed.connect(_hire.bind(cand))
		list.add_child(b2)
	if shown == 0:
		list.add_child(UIKit.label(UIKit.text("ui_gym_ayudante_sin_candidatos"), UITheme.FONT_SMALL, UITheme.TEXT_DIM))


func _hire(cand: Dictionary) -> void:
	if GameState.hire_helper(cand):
		(result["hired"] as Array).append({"name": String(cand["name"]), "wage": int(cand["wage"]), "profile": String(cand["profile"])})
		result["map_changed"] = true
		_select(Tab.HELPERS, UIKit.text("ui_gym_ayudante_contratar") + ": " + String(cand["name"]))


func _fire(i: int) -> void:
	var p: PlayerState = GameState.player
	if i >= p.gym.helpers.size():
		return
	var info: Dictionary = ChallengerGenerator.helper_info(DataDB.data, p.gym.helpers[i])
	if not await Dialogs.confirm(self, UIKit.text("ui_gym_ayudante_confirma_despedir", {"name": info["name"]}), UIKit.text("ui_gym_ayudante_despedir"), "No"):
		_select(Tab.HELPERS)
		return
	if GameState.fire_helper(i):
		(result["fired"] as Array).append({"name": String(info["name"])})
		result["map_changed"] = true
	_select(Tab.HELPERS)


# ---------------------------------------------------------------- Mejoras

## Frase de los efectos de una mejora (desde sus claves de `effect`).
static func effect_text(upg: Dictionary) -> String:
	var out: PackedStringArray = []
	var eff: Dictionary = upg.get("effect", {})
	for k: Variant in eff:
		var key: String = String(k)
		var id: String = "ui_gym_mejora_efecto_" + key
		if key == "remove_penalty":
			id += "_" + String(eff[k])
		var v: Variant = eff[k]
		if v is float and is_equal_approx(float(v), roundf(float(v))):
			v = int(v)  # 10.0 -> 10
		out.append(UIKit.text(id, {"value": v}))
	return ", ".join(out)


static func upgrade_lines(p: PlayerState, db: GameData, upg: Dictionary) -> Array[String]:
	var id: StringName = StringName(upg["id"])
	var st: StringName = GymEconomy.upgrade_state(p, db, id)
	var state_text: String
	match st:
		&"owned":
			state_text = UIKit.text("ui_gym_mejora_estado_owned")
		&"locked":
			var names: PackedStringArray = []
			for r: Variant in upg.get("requires", []):
				if not p.gym.has_upgrade(StringName(r)):
					names.append(String(db.gym_upgrade(StringName(r)).get("name_es", r)))
			state_text = UIKit.text("ui_gym_mejora_estado_locked", {"requires": ", ".join(names)})
		&"unaffordable":
			state_text = UIKit.text("ui_gym_mejora_estado_unaffordable", {"missing": int(upg.get("cost", 0)) - p.money})
		_:
			state_text = UIKit.text("ui_gym_mejora_estado_available")
	return [UIKit.text("ui_gym_mejora_linea", {"name": upg.get("name_es", id), "cost": int(upg.get("cost", 0))}) + "  -  " + state_text, effect_text(upg)]


func _build_upgrades() -> void:
	var db: GameData = DataDB.data
	var p: PlayerState = GameState.player
	var sl: Array = UIKit.scroll_list()
	_body.add_child(sl[0])
	for row: Dictionary in db.gym_upgrades():
		var st: StringName = GymEconomy.upgrade_state(p, db, StringName(row["id"]))
		var b: Button = UIKit.rich_button(null, 0, upgrade_lines(p, db, row), 60, UITheme.FONT_SMALL)
		UIKit.dim_button(b, st == &"owned" or st == &"locked")
		b.pressed.connect(_buy.bind(row))
		(sl[1] as VBoxContainer).add_child(b)


func _buy(row: Dictionary) -> void:
	var db: GameData = DataDB.data
	var id: StringName = StringName(row["id"])
	var st: StringName = GymEconomy.upgrade_state(GameState.player, db, id)
	if st == &"unaffordable":
		_say(UIKit.text("dlg_mejora_sin_dinero", {"amount": int(row["cost"]) - GameState.player.money}), false)
		return
	if st != &"available":
		return
	if not await Dialogs.confirm(self, UIKit.text("ui_gym_mejora_confirma", {"name": row.get("name_es", id), "cost": int(row["cost"])}), "Comprar", "No"):
		_select(Tab.UPGRADES)
		return
	if GameState.buy_gym_upgrade(id):
		(result["purchased"] as Array).append(String(id))
		_select(Tab.UPGRADES, "%s: %s" % [UIKit.text("ui_gym_mejora_estado_owned"), String(row.get("name_es", id))])


# ---------------------------------------------------------------- Cambiar tipo

func _build_type() -> void:
	var db: GameData = DataDB.data
	var p: PlayerState = GameState.player
	_body.add_child(UIKit.label(UIKit.text("ui_gym_tipo_actual", {"type": GymRules.type_name(db, p.gym.type),
		"amount": int(db.gym_cfg().get("type_change_cost", 0))}), UITheme.FONT_SMALL, UITheme.TEXT, true))
	var sl: Array = UIKit.scroll_list()
	_body.add_child(sl[0])
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(sl[1] as VBoxContainer).add_child(grid)
	var types: Array[StringName] = GymRules.types(db)
	types.sort_custom(func(a: StringName, b: StringName) -> bool: return GymRules.type_name(db, a) < GymRules.type_name(db, b))
	for t: StringName in types:
		var b: Button = UIKit.button(GymRules.type_name(db, t), _change_type.bind(t))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIKit.dim_button(b, t == p.gym.type)
		grid.add_child(b)


func _change_type(t: StringName) -> void:
	var db: GameData = DataDB.data
	var cost: int = int(db.gym_cfg().get("type_change_cost", 0))
	if GameState.player.money < cost:
		_say(UIKit.text("ui_gym_tipo_sin_dinero", {"amount": cost}), false)
		return
	if not await Dialogs.confirm(self, UIKit.text("dlg_gym_tipo_confirma", {"type": GymRules.type_name(db, t), "amount": cost}), "Cambiar", "No"):
		_select(Tab.TYPE)
		return
	if GameState.change_gym_type(t):
		result["type_changed"] = true
		result["map_changed"] = true
		_select(Tab.TEAM, UIKit.text("ui_gym_tipo_cambiado", {"type": GymRules.type_name(db, t)}))


# ---------------------------------------------------------------- Informe

func _build_report() -> void:
	var p: PlayerState = GameState.player
	var sl: Array = UIKit.scroll_list()
	_body.add_child(sl[0])
	var list: VBoxContainer = sl[1]
	if p.gym.history.is_empty():
		list.add_child(UIKit.label(UIKit.text("ui_gym_informe_vacio"), UITheme.FONT_SIZE, UITheme.TEXT_DIM, true))
		return
	if not _history:
		var last: Dictionary = p.gym.history.back()
		list.add_child(UIKit.label(UIKit.text("ui_gym_informe_titulo", {"day": int(last.get("day", 0)) + 1}), UITheme.FONT_SIZE, UITheme.FOCUS))
		for ln: Dictionary in GymReport.report_lines(last):
			list.add_child(UIKit.label(String(ln["text"]), UITheme.FONT_SMALL, ln["color"], true))
		list.add_child(UIKit.button(UIKit.text("ui_gym_informe_historial"), func() -> void:
			_history = true
			UIKit.clear(_body)
			_build_report()))
	else:
		for i: int in range(p.gym.history.size() - 1, -1, -1):
			list.add_child(UIKit.label(GymReport.history_line(p.gym.history[i]), UITheme.FONT_SMALL, UITheme.TEXT, true))


# ---------------------------------------------------------------- salida

func _open_day() -> void:
	result["open"] = true
	finished.emit(result)


func _close() -> void:
	finished.emit(result)
