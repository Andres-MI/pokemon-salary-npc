class_name BattleInfoBox
extends Control
## Caja de datos de un Pokemon en combate con los gráficos oficiales de Rojo Fuego:
## nombre, sexo, Nv, barra de PS, estado (y PS numéricos + barra de EXP para el jugador).
## Posiciones en px de origen del juego (128 de ancho) x UITheme.S.

const TEX_PLAYER := preload("res://assets/ripped/frlg/battle/healthbox_player.png")
const TEX_OPPONENT := preload("res://assets/ripped/frlg/battle/healthbox_opponent.png")
const INK := Color8(64, 64, 64)
const INK_SHADOW := Color8(216, 208, 176)
const EXP_COLOR := Color8(64, 200, 248)
const EXP_X := 32
const EXP_W := 64
const EXP_Y := 35
const STATUS_COLORS := {&"par": Color8(200, 168, 8), &"brn": Color8(232, 80, 48), &"psn": Color8(168, 80, 168),
	&"tox": Color8(168, 80, 168), &"slp": Color8(120, 120, 128), &"frz": Color8(80, 160, 216)}

var name_label: Label
var level_label: Label
var gender_label: Label
var status_label: Label
var hp_label: Label  # "cur/max" (oculto; el jugador lo ve partido en dos etiquetas junto a la barra "/")
var bar: FrlgHpBar
var max_hp: int = 1
var exp_ratio: float = 0.0:
	set(v):
		exp_ratio = clampf(v, 0.0, 1.0)
		if _exp_node != null:
			_exp_node.queue_redraw()
var _numbers: bool = false
var _name_x: float = 8.0
var _lv_glyph_x: float = 56.0
var _exp_node: Control
var _hp_cur: Label
var _hp_max: Label


func setup(show_numbers: bool) -> void:
	_numbers = show_numbers
	var z: int = UITheme.S
	var tex: Texture2D = TEX_PLAYER if show_numbers else TEX_OPPONENT
	custom_minimum_size = tex.get_size() * z
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art := TextureRect.new()
	art.texture = tex
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.size = custom_minimum_size
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	_exp_node = Control.new()
	_exp_node.size = custom_minimum_size
	_exp_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_exp_node.draw.connect(_draw_exp)
	add_child(_exp_node)
	var lv_x: int = 73 if show_numbers else 65
	var bar_right: int = 96 if show_numbers else 89
	var name_x: int = 17 if show_numbers else 8
	_name_x = float(name_x)
	_lv_glyph_x = float(lv_x - 9)
	name_label = _text(name_x, 5, 54 - name_x, 11, HORIZONTAL_ALIGNMENT_LEFT)
	name_label.clip_text = false
	gender_label = _text(name_x + 30, 5, 8, 11, HORIZONTAL_ALIGNMENT_LEFT)
	level_label = _text(lv_x, 6, 22, 11, HORIZONTAL_ALIGNMENT_LEFT)
	bar = FrlgHpBar.new()
	bar.position = Vector2(bar_right - FrlgHpBar.W, 17) * z
	add_child(bar)
	status_label = Label.new()
	status_label.position = Vector2(bar_right - FrlgHpBar.W, 17) * z
	status_label.size = Vector2(FrlgHpBar.LABEL_W, FrlgHpBar.H) * z
	status_label.add_theme_font_size_override("font_size", 12)
	status_label.add_theme_color_override("font_color", Color.WHITE)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_label.visible = false
	add_child(status_label)
	hp_label = _text(40, 23, 56, 11, HORIZONTAL_ALIGNMENT_LEFT)
	hp_label.visible = false
	_hp_cur = _text(34, 23, 29, 11, HORIZONTAL_ALIGNMENT_RIGHT)
	_hp_max = _text(71, 23, 29, 11, HORIZONTAL_ALIGNMENT_LEFT)
	_hp_cur.visible = show_numbers
	_hp_max.visible = show_numbers
	bar.value_changed.connect(_on_hp_changed)


func _text(x: int, y: int, w: int, h: int, align: HorizontalAlignment) -> Label:
	var z: int = UITheme.S
	var l := UIKit.label("", UITheme.FONT_SMALL, INK)
	l.position = Vector2(x, y) * z
	l.size = Vector2(w, h) * z
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_shadow_color", INK_SHADOW)
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	add_child(l)
	return l


func show_mon(mon_name: String, level: int, hp: int, max_value: int, status: StringName, gender: StringName = &"", exp_value: float = -1.0) -> void:
	max_hp = max_value
	name_label.text = mon_name
	set_level(level)
	set_gender(gender)
	_fit_name()
	bar.set_instant(hp, max_value)
	set_status(status)
	if exp_value >= 0.0:
		exp_ratio = exp_value
	_on_hp_changed(hp)


## Encoge la fuente del nombre hasta que quepa antes del "Lv" y pega el símbolo de sexo a su final.
func _fit_name() -> void:
	var z: float = float(UITheme.S)
	var font: Font = name_label.get_theme_font("font")
	var avail: float = (_lv_glyph_x - 7.0 - _name_x - (7.0 if gender_label.text != "" else 0.0)) * z
	var fs: int = UITheme.FONT_SMALL
	while fs > 10 and font.get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > avail:
		fs -= 1
	name_label.add_theme_font_size_override("font_size", fs)
	var w: float = font.get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	name_label.size.x = avail + 2.0 * z
	gender_label.position.x = _name_x * z + w + 2.0
	gender_label.size.x = 8.0 * z


func set_level(level: int) -> void:
	level_label.text = str(level)


func set_gender(gender: StringName) -> void:
	match gender:
		&"m":
			gender_label.text = "♂"
			gender_label.add_theme_color_override("font_color", Color8(48, 112, 232))
		&"f":
			gender_label.text = "♀"
			gender_label.add_theme_color_override("font_color", Color8(232, 64, 80))
		_:
			gender_label.text = ""


func set_status(status: StringName) -> void:
	var txt: String = UIKit.status_text(status)
	status_label.text = txt
	status_label.visible = txt != ""
	bar.show_label = txt == ""
	if txt != "":
		var sb := StyleBoxFlat.new()
		sb.bg_color = STATUS_COLORS.get(status, Color8(120, 120, 120))
		sb.set_corner_radius_all(3)
		status_label.add_theme_stylebox_override("normal", sb)


func _on_hp_changed(hp: int) -> void:
	var cur: int = maxi(0, hp)
	hp_label.text = "%d/%d" % [cur, bar.max_hp]
	if _hp_cur != null:
		_hp_cur.text = str(cur)
		_hp_max.text = str(bar.max_hp)


func _draw_exp() -> void:
	if not _numbers:
		return
	var z: float = float(UITheme.S)
	var w: float = floorf(EXP_W * exp_ratio)
	if exp_ratio > 0.0:
		w = maxf(w, 1.0)
	_exp_node.draw_rect(Rect2(EXP_X * z, EXP_Y * z, w * z, 2.0 * z), EXP_COLOR)
