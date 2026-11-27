class_name BattleInfoBox
extends Panel
## Caja de datos de un Pokemon en combate: nombre, nivel, estado, barra de PS (y PS numericos).

var name_label: Label
var level_label: Label
var status_label: Label
var hp_label: Label
var bar: HpBar
var max_hp: int = 1


func setup(show_numbers: bool) -> void:
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4 * UITheme.S)
	col.add_theme_constant_override("separation", UITheme.S)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	var top := HBoxContainer.new()
	col.add_child(top)
	name_label = UIKit.label("", UITheme.FONT_SMALL)
	name_label.clip_text = true
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_label)
	level_label = UIKit.label("", UITheme.FONT_SMALL)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(level_label)
	bar = HpBar.new()
	col.add_child(bar)
	var bottom := HBoxContainer.new()
	col.add_child(bottom)
	status_label = UIKit.label("", UITheme.FONT_SMALL, Color(1.0, 0.7, 0.3))
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(status_label)
	hp_label = UIKit.label("", UITheme.FONT_SMALL)
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_label.visible = show_numbers
	bottom.add_child(hp_label)
	bar.value_changed.connect(_on_hp_changed)


func show_mon(mon_name: String, level: int, hp: int, max_value: int, status: StringName) -> void:
	max_hp = max_value
	name_label.text = mon_name
	level_label.text = "Nv%d" % level
	bar.set_instant(hp, max_value)
	set_status(status)
	_on_hp_changed(hp)


func set_level(level: int) -> void:
	level_label.text = "Nv%d" % level


func set_status(status: StringName) -> void:
	status_label.text = UIKit.status_text(status)


func _on_hp_changed(hp: int) -> void:
	hp_label.text = "PS %d/%d" % [maxi(0, hp), bar.max_hp]
