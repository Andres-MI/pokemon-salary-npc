class_name PauseMenu
extends Control
## Menu de pausa del overworld: Pokemon, Mochila, Guardar (con confirmacion), Opciones de prueba,
## Salir al titulo. Las pantallas de fase 1 se abren por SceneRouter con return_to = overworld.

signal closed()

const RETURN_TO: StringName = &"overworld"

var dialogue: DialogueBox
var panel: PanelContainer
var box: VBoxContainer
var info_panel: PanelContainer
var date_label: Label
var money_label: Label
var elegido_label: Label
var gym_label: Label
var gym_button: Button
var menu_list: VBoxContainer
var menu_scroll: ScrollContainer
var savings: SavingsBar
var is_open: bool = false
var busy: bool = false
var _opened_frame: int = -1
var _table: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_table = DataDB.data.dialogue(&"overworld_es")
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	panel = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_left = -236
	panel.offset_top = 8
	panel.offset_right = -8
	panel.anchor_bottom = 1.0  # alto de la pantalla: la lista de botones se desplaza si no cabe
	panel.offset_bottom = -8
	add_child(panel)
	box = VBoxContainer.new()
	panel.add_child(box)
	_build_info()
	box.add_child(UIKit.label("Menú", UITheme.FONT_TITLE, UITheme.FOCUS))
	var sl: Array = UIKit.scroll_list()
	box.add_child(sl[0])
	menu_scroll = sl[0]
	menu_list = sl[1]
	_add("Pokémon", func() -> void: _goto(&"team_view"))
	_add("Mochila", func() -> void: _goto(&"bag"))
	_add(UIKit.text("ui_mc_pausa_entrada"), _open_board)
	gym_button = _add(UIKit.text("ui_gym_pausa_boton"), _open_gym)
	_add("Guardar", _save)
	_add("Opciones de prueba", func() -> void: _goto(&"debug_options"))
	_add("Salir al título", _exit_to_title)
	_add("Cerrar", close)
	visible = false


## Tarjeta de la izquierda: fecha y franja, dinero y barra de ahorro (meta o proximo alquiler).
func _build_info() -> void:
	info_panel = PanelContainer.new()
	info_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	info_panel.offset_left = 8
	info_panel.offset_top = 8
	info_panel.offset_right = 8 + 232
	add_child(info_panel)
	var v := VBoxContainer.new()
	info_panel.add_child(v)
	date_label = UIKit.label("", UITheme.FONT_SIZE, UITheme.FOCUS, true)
	v.add_child(date_label)
	money_label = UIKit.label("", UITheme.FONT_SIZE, UITheme.TEXT)
	v.add_child(money_label)
	savings = SavingsBar.new()
	v.add_child(savings)
	elegido_label = UIKit.label("", UITheme.FONT_SMALL, UITheme.TEXT_DIM, true)
	v.add_child(elegido_label)
	gym_label = UIKit.label("", UITheme.FONT_SMALL, UITheme.TEXT, true)
	v.add_child(gym_label)
	GameState.money_changed.connect(func(_m: int) -> void: refresh_info())
	GameState.slot_changed.connect(func(_s: StringName) -> void: refresh_info())
	GameState.day_changed.connect(func(_d: int) -> void: refresh_info())


func refresh_info() -> void:
	date_label.text = GameState.date_text()
	money_label.text = "%d ₽" % GameState.player.money
	savings.refresh()
	elegido_label.text = McBoard.status_line()
	var has_gym: bool = GameState.player.gym.open
	gym_label.visible = has_gym
	gym_button.visible = has_gym
	gym_label.text = gym_status(GameState.player, DataDB.data, GameState.calendar_cfg()) if has_gym else ""


## Estado del gimnasio para la pausa (puro respecto a los nodos): linea de rep y semana, jornada, abierto/cerrado,
## proximo pago y deuda.
static func gym_status(p: PlayerState, db: GameData, cal_cfg: Dictionary) -> String:
	var g: GymState = p.gym
	var lines: PackedStringArray = [UIKit.text("ui_gym_pausa_linea", {"name": g.name, "rep": p.reputation,
		"expense": GymEconomy.weekly_expense(p, db), "income": GymEconomy.weekly_income(p)})]
	lines.append(UIKit.text("ui_gym_jornada_hecha" if g.jornada_done_day == p.calendar.day_index else "ui_gym_jornada_pendiente"))
	var av: Dictionary = GymEconomy.availability(p, db, cal_cfg)
	if GymEconomy.evicted(p, db):
		lines.append(UIKit.text("ui_gym_pausa_estado_desalojo"))
	else:
		lines.append(UIKit.text("ui_gym_pausa_estado_abierto" if bool(av["open"]) else "ui_gym_pausa_estado_cerrado"))
	if p.rent != null:
		lines.append(UIKit.text("ui_gym_pausa_proximo_pago", {"day": Calendar.short_day_text(cal_cfg, p.rent.next_due)}))
	var debt: int = (p.rent.debt if p.rent != null else 0) + g.wage_debt()
	if debt > 0:
		lines.append(UIKit.text("ui_gym_pausa_deuda", {"amount": debt}))
	return "\n".join(lines)


func _open_gym() -> void:
	if busy:
		return
	busy = true
	var o := GymMenu.new()
	add_child(o)
	o.open_screen(GymMenu.Tab.TEAM, false)
	await o.finished
	o.queue_free()
	busy = false
	refresh_info()
	UIKit.focus_first(box)


func _add(text: String, cb: Callable) -> Button:
	var b: Button = UIKit.button(text, cb)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	menu_list.add_child(b)
	return b


func open() -> void:
	is_open = true
	visible = true
	refresh_info()
	_opened_frame = Engine.get_process_frames()
	UIKit.focus_first(box)
	menu_scroll.scroll_vertical = 0.0


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	closed.emit()


## Tablon Pokenews desde la pausa (Actual / Historial).
func _open_board() -> void:
	if busy:
		return
	busy = true
	var o := McBoard.new()
	o.open(self)
	await o.closed
	busy = false
	UIKit.focus_first(box)


func _goto(scene: StringName) -> void:
	SceneRouter.goto(scene, {"return_to": RETURN_TO})


func _pages(id: String) -> PackedStringArray:
	return DialogueText.resolve(_table, id, DialogueText.base_vars(GameState.player, DataDB.data))


func _save() -> void:
	if busy:
		return
	busy = true
	if await dialogue.say_pages(_pages("dlg_confirmar_guardar")):
		if SaveSystem.save_game():
			await dialogue.say_pages(_pages("dlg_guardado"))
		else:
			await dialogue.say("No se pudo guardar: %s." % SaveSystem.last_error)
	busy = false
	UIKit.focus_first(box)


func _exit_to_title() -> void:
	if busy:
		return
	busy = true
	if await dialogue.say_pages(_pages("dlg_confirmar_salir")):
		SceneRouter.goto(&"title")
	busy = false
	UIKit.focus_first(box)


func _unhandled_input(event: InputEvent) -> void:
	if not is_open or busy or Engine.get_process_frames() == _opened_frame:
		return
	if event.is_action_pressed(&"b") or event.is_action_pressed(&"menu") or event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
