class_name ExamOverlay
extends Control
## Pantalla del turno de examinador sobre el overworld (como ShopMenu: `await`).
## run_quiz: pregunta + respuesta del aspirante + Correcta/Incorrecta (devuelve las marcas del jugador).
## show_receipt: recibo de nomina con desglose. Teclado/mando: izquierda/derecha + A; tactil: botones >= 48 px.
## En auto_mode (tests) no espera: marca lo cierto (auto_truthful) o todo "Correcta".

signal answered(correct: bool)
signal signed()

## Tests: las marcas automaticas coinciden con la realidad (examen perfecto).
static var auto_truthful: bool = true

var rng := RandomNumberGenerator.new()
var content: VBoxContainer
var _flavor: Label
var _guard_until: int = 0


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := Panel.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	content = VBoxContainer.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6 * UITheme.S)
	content.add_theme_constant_override("separation", 4 * UITheme.S)
	add_child(content)


func _mark(v: bool) -> void:
	if Time.get_ticks_msec() >= _guard_until:
		_guard_until = Time.get_ticks_msec() + 180
		answered.emit(v)


## Marcas del jugador para el aspirante n (true = "Correcta").
func run_quiz(shift: ExamShift, n: int, aspirant_name: String) -> Array[bool]:
	var qs: Array[Dictionary] = shift.questions(n)
	var out: Array[bool] = []
	if Dialogs.auto_mode:
		for q: Dictionary in qs:
			out.append(is_equal_approx(float(q["answer"]), float(q["truth"])) if auto_truthful else true)
		return out
	rng.randomize()
	_build()
	var head := HBoxContainer.new()
	content.add_child(head)
	var title: Label = UIKit.label(UIKit.text("ui_aspirante", {"i": n + 1, "count": shift.aspirant_count(), "name": aspirant_name}),
		UITheme.FONT_SMALL, UITheme.TEXT_DIM)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var counter: Label = UIKit.label("", UITheme.FONT_TITLE, UITheme.FOCUS)
	head.add_child(counter)
	var statement: Label = UIKit.label("", UITheme.FONT_TITLE, UITheme.TEXT, true)
	statement.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	statement.size_flags_vertical = Control.SIZE_EXPAND_FILL
	statement.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	content.add_child(statement)
	var caption: Label = UIKit.label("", UITheme.FONT_SIZE, UITheme.TEXT_DIM, true)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(caption)
	var answer: Label = UIKit.label("", UITheme.FONT_BIG, UITheme.FOCUS)
	answer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(answer)
	_flavor = UIKit.label("", UITheme.FONT_SMALL, UITheme.TEXT_DIM, true)
	_flavor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_flavor.custom_minimum_size = Vector2(0, 40)
	content.add_child(_flavor)
	var row := HBoxContainer.new()
	content.add_child(row)
	var ok: Button = UIKit.button(UIKit.text("ui_correcta"), _mark.bind(true), Vector2(0, 28 * UITheme.S))
	var ko: Button = UIKit.button(UIKit.text("ui_incorrecta"), _mark.bind(false), Vector2(0, 28 * UITheme.S))
	for b: Button in [ok, ko]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	var texts: Dictionary = DataDB.data.exam().get("texts", {})
	for i: int in qs.size():
		var v: Dictionary = ExamTexts.question_vars(qs[i], i + 1, qs.size(), UIKit.type_name)
		counter.text = UIKit.text("ui_examen_pregunta", v)
		statement.text = UIKit.text("ui_examen_enunciado", v)
		caption.text = UIKit.text("ui_examen_respuesta", v)
		answer.text = String(v["answer"])
		_guard_until = Time.get_ticks_msec() + 250
		UIKit.focus_first(row)
		var verdict: bool = await answered
		out.append(verdict)
		var pages: PackedStringArray = DialogueText.pages(DataDB.data.world_text(), String(texts.get("correct" if verdict else "wrong", "")))
		_flavor.text = DialogueText.clean(pages[rng.randi_range(0, pages.size() - 1)]) if not pages.is_empty() else ""
	queue_free()
	return out


## Recibo con el desglose de ExamShift.breakdown. Espera a "Firmar".
func show_receipt(b: Dictionary) -> void:
	if Dialogs.auto_mode:
		return
	_build()
	var t: Label = UIKit.label(UIKit.text("ui_recibo_titulo"), UITheme.FONT_TITLE, UITheme.FOCUS)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(t)
	var rows: Array = [["ui_recibo_base", int(b["base"]), false], ["ui_recibo_perfect", int(b["perfect"]), false],
		["ui_recibo_wins", int(b["wins"]), false], ["ui_recibo_penalty", -int(b["penalty"]), true]]
	for r: Array in rows:
		var h := HBoxContainer.new()
		content.add_child(h)
		var l: Label = UIKit.label(UIKit.text(String(r[0])), UITheme.FONT_SIZE, UITheme.TEXT)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		var amount: int = int(r[1])
		h.add_child(UIKit.label("%+d ₽" % amount if amount != 0 else "0 ₽", UITheme.FONT_SIZE,
			Color(1.0, 0.45, 0.4) if amount < 0 else UITheme.TEXT))
	content.add_child(HSeparator.new())
	var tot := HBoxContainer.new()
	content.add_child(tot)
	var tl: Label = UIKit.label(UIKit.text("ui_total"), UITheme.FONT_TITLE, UITheme.FOCUS)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tot.add_child(tl)
	tot.add_child(UIKit.label("%d ₽" % int(b["total"]), UITheme.FONT_TITLE, UITheme.FOCUS))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(spacer)
	content.add_child(UIKit.button(UIKit.text("ui_firmar"), func() -> void: signed.emit(), Vector2(0, 28 * UITheme.S)))
	UIKit.focus_first.call_deferred(content)
	await signed
	queue_free()
