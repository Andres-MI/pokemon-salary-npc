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
	name_label = UIKit.label("", 8)
	name_label.position = Vector2(4, 1)
	name_label.size = Vector2(80, 11)
	name_label.clip_text = true
	add_child(name_label)
	level_label = UIKit.label("", 8)
	level_label.position = Vector2(size.x - 44, 1)
	level_label.size = Vector2(40, 11)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(level_label)
	bar = HpBar.new()
	bar.position = Vector2(4, 13)
	bar.size = Vector2(size.x - 8, 6)
	add_child(bar)
	status_label = UIKit.label("", 8, Color(1.0, 0.7, 0.3))
	status_label.position = Vector2(4, 19)
	status_label.size = Vector2(40, 11)
	add_child(status_label)
	hp_label = UIKit.label("", 8)
	hp_label.position = Vector2(size.x - 64, 19)
	hp_label.size = Vector2(60, 11)
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_label.visible = show_numbers
	add_child(hp_label)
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
