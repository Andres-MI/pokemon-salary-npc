class_name DialogueBox
extends Control
## Caja de dialogo inferior (512x384 nativo, fuera del zoom del mapa): texto letra a letra,
## A / toque avanza (primero completa la pagina), preguntas Si/No y variables.
## `await say_pages(paginas)` -> true si no hubo pregunta o se respondio Si.
## En tests (Dialogs.auto_mode) no espera: las preguntas se responden con `auto_answer`.

signal closed()

const CHARS_PER_S := 60.0
const MARGIN := 8
const PANEL_H := 112

static var auto_answer: bool = true

var active: bool = false
var panel: Panel
var label: Label
var arrow: Label
var yes_no: HBoxContainer
var yes_button: Button
var no_button: Button

var _revealed: float = 0.0
var _full: bool = true
var _advance: bool = false
var _answer: int = -1  # -1 pendiente, 0 no, 1 si
var _opened_frame: int = -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel = Panel.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = MARGIN
	panel.offset_right = -MARGIN
	panel.offset_bottom = -MARGIN
	panel.offset_top = -MARGIN - PANEL_H
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.gui_input.connect(_on_panel_input)
	add_child(panel)
	label = UIKit.label("", UITheme.FONT_SIZE, UITheme.TEXT, true)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.offset_left = 12
	label.offset_top = 8
	label.offset_right = -12
	label.offset_bottom = -8
	panel.add_child(label)
	arrow = UIKit.label("▼", UITheme.FONT_SMALL, UITheme.FOCUS)
	arrow.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	arrow.offset_left = -28
	arrow.offset_top = -26
	arrow.offset_right = -10
	arrow.offset_bottom = -6
	panel.add_child(arrow)
	yes_no = HBoxContainer.new()
	yes_no.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	yes_no.offset_right = -MARGIN
	yes_no.offset_bottom = -MARGIN - PANEL_H - 6
	yes_no.offset_left = -MARGIN - 2 * 112 - 6
	yes_no.offset_top = yes_no.offset_bottom - UIKit.BTN_H
	yes_button = UIKit.button("Sí", _answer_with.bind(1), Vector2(112, UIKit.BTN_H))
	no_button = UIKit.button("No", _answer_with.bind(0), Vector2(112, UIKit.BTN_H))
	yes_no.add_child(yes_button)
	yes_no.add_child(no_button)
	add_child(yes_no)
	panel.visible = false
	yes_no.visible = false


func _process(delta: float) -> void:
	if not active or _full:
		return
	_revealed += delta * CHARS_PER_S
	label.visible_characters = int(_revealed)
	if _revealed >= label.text.length():
		_full = true
		label.visible_characters = -1


## Paginas ya resueltas (con variables). Una que empieza por "?" es pregunta Si/No: "No" corta el
## resto y devuelve false. `ask_questions` = false: las muestra como texto normal (selector propio).
func say_pages(pages: PackedStringArray, ask_questions: bool = true) -> bool:
	if pages.is_empty():
		return true
	_open()
	var result: bool = true
	for page: String in pages:
		var is_q: bool = ask_questions and DialogueText.is_question(page)
		await _show_page(DialogueText.clean(page), is_q)
		if is_q:
			result = _answer == 1
			if not result:
				break
	_close()
	return result


## Una pagina suelta (sin pregunta).
func say(text: String) -> void:
	await say_pages(PackedStringArray([text]), false)


func _open() -> void:
	active = true
	_opened_frame = Engine.get_process_frames()
	panel.visible = true


func _close() -> void:
	active = false
	panel.visible = false
	yes_no.visible = false
	closed.emit()


func _show_page(text: String, question: bool) -> void:
	label.text = text
	_answer = -1
	_advance = false
	if Dialogs.auto_mode:
		if question:
			_answer = 1 if auto_answer else 0
		return
	_revealed = 0.0
	_full = false
	label.visible_characters = 0
	arrow.visible = false
	yes_no.visible = false
	while not _full:
		if _advance:
			_full = true
			label.visible_characters = -1
		await get_tree().process_frame
	_advance = false
	if question:
		yes_no.visible = true
		yes_button.grab_focus()
		while _answer < 0:
			await get_tree().process_frame
		yes_no.visible = false
		return
	arrow.visible = true
	while not _advance:
		await get_tree().process_frame
	_advance = false


func _answer_with(v: int) -> void:
	_answer = v


func _on_panel_input(event: InputEvent) -> void:
	if not active or yes_no.visible:
		return
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
			or (event is InputEventScreenTouch and event.pressed):
		_advance = true
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not active or Engine.get_process_frames() == _opened_frame:
		return
	if yes_no.visible:
		if event.is_action_pressed(&"b") or event.is_action_pressed(&"ui_cancel"):
			_answer = 0
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"a"):  # A tactil: pulsa el boton con foco
			var f: Control = get_viewport().gui_get_focus_owner()
			if f is Button:
				(f as Button).pressed.emit()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"a") or event.is_action_pressed(&"ui_accept"):
		_advance = true
		get_viewport().set_input_as_handled()
