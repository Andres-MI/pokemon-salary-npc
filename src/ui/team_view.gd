class_name TeamViewScreen
extends Screen
## Equipo: lista, detalle (stats, tipos, exp, movimientos con PP) y reordenar.

var detail_index: int = -1
var content: VBoxContainer


func _build() -> void:
	content = VBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_box.add_child(content)
	_show_list()


func _show_list() -> void:
	detail_index = -1
	UIKit.clear(content)
	var pl: PlayerState = GameState.player
	content.add_child(title_label("Equipo (PC: %d)" % pl.box.size()))
	var sl: Array = UIKit.scroll_list()
	content.add_child(sl[0])
	for i: int in pl.party.size():
		var p: PokemonInstance = pl.party[i]
		var lines: Array[String] = []
		for ln: String in UIKit.party_line(p).split("\n"):
			lines.append(ln)
		lines[0] = "%d. %s" % [i + 1, lines[0]]
		var b: Button = UIKit.rich_button(UIKit.texture(UIKit.sprite_path(p.species_id, "front")), 48, lines, 60, UITheme.FONT_SMALL)
		b.pressed.connect(_show_detail.bind(i))
		(sl[1] as VBoxContainer).add_child(b)
	content.add_child(UIKit.button("Volver", _on_back))
	UIKit.focus_first.call_deferred(content)


func _show_detail(i: int) -> void:
	detail_index = i
	UIKit.clear(content)
	var db: GameData = UIKit.db()
	var p: PokemonInstance = GameState.player.party[i]
	var sp: Dictionary = db.species(p.species_id)
	var top := HBoxContainer.new()
	content.add_child(top)
	top.add_child(UIKit.sprite(p.species_id, "front", 96))
	var info: VBoxContainer = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(info)
	info.add_child(UIKit.label("%s  Nv%d" % [p.name_es(db), p.level], UITheme.FONT_SIZE, UITheme.FOCUS))
	info.add_child(UIKit.label("Tipo: %s" % UIKit.types_text(p.types(db)), UITheme.FONT_SMALL))
	var nxt: String = "máx."
	if p.level < int(db.battle_cfg().get("max_level", 100)):
		var need: int = ExpCalc.exp_for_level(StringName(sp.get("growth_rate", "medium")), p.level + 1)
		nxt = "%d" % maxi(0, need - p.exp)
	info.add_child(UIKit.label("Exp %d (sig. nivel: %s)" % [p.exp, nxt], UITheme.FONT_SMALL))
	var st: String = UIKit.status_text(p.status)
	info.add_child(UIKit.label("PS %d/%d  %s" % [p.hp, p.max_hp(), st if st != "" else "Sano"], UITheme.FONT_SMALL))
	var s: Dictionary = p.stats
	content.add_child(UIKit.label("Atq %d  Def %d  AtE %d  DfE %d  Vel %d" % [
		int(s.get("atk", 0)), int(s.get("def", 0)), int(s.get("spa", 0)), int(s.get("spd", 0)), int(s.get("spe", 0))], UITheme.FONT_SMALL))
	for m: MoveSlot in p.moves:
		var mv: Dictionary = db.move(m.id)
		content.add_child(UIKit.label("- %s (%s)  PP %d/%d" % [UIKit.move_name(m.id),
			UIKit.type_name(String(mv.get("type", ""))), m.pp, m.max_pp], UITheme.FONT_SMALL))
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(fill)
	var row := HBoxContainer.new()
	content.add_child(row)
	var up: Button = UIKit.button("Subir", _move.bind(-1))
	up.disabled = i == 0
	up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var down: Button = UIKit.button("Bajar", _move.bind(1))
	down.disabled = i >= GameState.player.party.size() - 1
	down.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var back: Button = UIKit.button("Volver", _show_list)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(up)
	row.add_child(down)
	row.add_child(back)
	UIKit.focus_first.call_deferred(content)


func _move(delta: int) -> void:
	var j: int = detail_index + delta
	if GameState.swap_party(detail_index, j):
		_show_detail(j)


func _on_back() -> void:
	if detail_index >= 0:
		_show_list()
	else:
		SceneRouter.go_back(&"overworld")
