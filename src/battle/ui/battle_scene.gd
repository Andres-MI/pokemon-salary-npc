class_name BattleScene
extends Control
## Escena de combate: reproduce los eventos del BattleEngine, recoge acciones y aplica el resultado.
## args (SceneRouter): {"mode":"wild","zone":id,"slot":id} | {"mode":"rental","n":i} | {"mode":"gym","n":i} (cola del lider) | {"mode":"trainer","trainer_id":id,"picked":[idx]} | {"engine": BattleEngine}

signal battle_finished(outcome: int)
signal _advance
signal _action_chosen(action: BattleAction)

## Pantalla de combate al estilo Rojo Fuego: 240x160 del original a x2 dentro de 512x384
## (campo 480x224 centrado + barra inferior de 160 de alto, más alta que la original para botones >= 48 px).
const TEXTBOX_TEX := preload("res://assets/ripped/frlg/battle/textbox.png")
const VIEW_W := 512
const FIELD_H := 112 * UITheme.S
const BAR_H := 384 - FIELD_H
const FIELD_X := (VIEW_W - 240 * UITheme.S) / 2
const LETTERBOX := Color8(40, 48, 48)
const ENEMY_FEET := Vector2(366, 130)  # centro de la plataforma del rival (arriba a la derecha)
const PLAYER_FEET := Vector2(136, 216)  # plataforma del propio, de espaldas (abajo a la izquierda)
const ENEMY_MAX := Vector2(170, 150)  # tamaño máximo del dibujo (recortado a su silueta)
const PLAYER_MAX := Vector2(200, 170)
const SPRITE_SCALE := 2.0  # px de pantalla por px del sprite de 96x96 (como el x2 del juego)
const ENEMY_BOX_POS := Vector2(24, 18)
const PLAYER_BOX_POS := Vector2(298, 148)
const MSG_FONT := 24
const MSG_W_FULL := VIEW_W - 56
const MSG_SHADOW := Color8(90, 90, 98)
const PANEL_BORDER := Color8(66, 74, 123)
const MAIN_X := 240
const MOVE_W := 340

var eng: BattleEngine
var db: GameData
var message_delay: float = 1.0  # segundos de espera automatica por mensaje (0 = sin esperas)
var auto_play: bool = false  # tests: elige acciones solo
var navigate_on_finish: bool = true
var finished: bool = false
var backdrop_id: String = ""  # terreno del fondo elegido (BattleBackdrop)

var _tpl: Dictionary
var _wait_id: int = 0
var _waiting: bool = false
var _last_advance_ms: int = 0
var _enemy_sprite: TextureRect
var _player_sprite: TextureRect
var _enemy_box: BattleInfoBox
var _player_box: BattleInfoBox
var _msg_label: Label
var _bg: TextureRect
var _bg_left: TextureRect
var _bg_right: TextureRect
var _bottom: Control
var _main_panel: Panel
var _main_menu: GridContainer
var _move_panel: Panel
var _info_panel: Panel
var _info_pp: Label
var _info_type: Label
var _move_menu: VBoxContainer
var _btn_fight: Button
var _btn_bag: Button
var _btn_switch: Button
var _btn_run: Button
var _rng := RandomNumberGenerator.new()
var _mc_arch: StringName = &""  # arquetipo del Elegido/MC rival (combate mode "mc")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	db = DataDB.data
	_tpl = db.dialogue(&"battle_es")
	_rng.randomize()
	_build_ui()
	var args: Dictionary = SceneRouter.take_args()
	eng = _make_engine(args)
	_apply_backdrop(args)
	_run.call_deferred()


func _make_engine(args: Dictionary) -> BattleEngine:
	if args.has("engine"):
		return args["engine"] as BattleEngine
	var pl: PlayerState = GameState.player
	if String(args.get("mode", "wild")) == "trainer":
		var idxs: Array[int] = []
		for i: Variant in args.get("picked", []):
			idxs.append(int(i))
		var picked: Array[PokemonInstance] = BattleFactory.pick_team(pl.party, idxs, GameState.trainer_team_limit())
		return BattleFactory.trainer(db, StringName(args.get("trainer_id", "")), pl.party, picked, pl.bag, _rng)
	if String(args.get("mode", "")) == "mc":
		var idxs_mc: Array[int] = []
		for i: Variant in args.get("picked", []):
			idxs_mc.append(int(i))
		var limit: int = GameState.trainer_team_limit()
		var app: Dictionary = GameState.mc_app_of(StringName(args.get("visit", "")))
		_mc_arch = StringName(app.get("archetype", ""))
		return BattleFactory.mc(db, pl.mc, app, pl.party, BattleFactory.pick_team(pl.party, idxs_mc, limit), pl.bag, limit, _rng)
	if String(args.get("mode", "")) == "gym":
		var gd: GymDay = GameState.current_gym_day()
		if gd != null and int(args.get("n", -1)) >= 0 and int(args.get("n", -1)) < gd.leader_queue.size():
			var entry: Dictionary = gd.leader_queue[int(args["n"])]
			if entry["kind"] == &"mc":
				_mc_arch = StringName(entry["profile"])
			return BattleFactory.gym(db, pl, gd, int(args["n"]), _rng)
	if String(args.get("mode", "")) == "rental" and GameState.shift != null:
		return BattleFactory.rental(db, db.exam(), GameState.shift.aspirants[int(args.get("n", 0))], pl.party, _rng)
	return BattleFactory.wild(db, StringName(args.get("zone", "")), pl.party, pl.bag, _rng, StringName(args.get("slot", "")))


# ---------------------------------------------------------------- UI

func _build_ui() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var letterbox := ColorRect.new()
	letterbox.color = LETTERBOX
	letterbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	letterbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(letterbox)
	# Campo: fondo oficial 240x112 a x2 centrado; los márgenes laterales repiten la primera/última columna.
	var field := Control.new()
	field.position = Vector2.ZERO
	field.size = Vector2(VIEW_W, FIELD_H)
	field.clip_contents = true
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(field)
	_bg = TextureRect.new()
	_bg.position = Vector2(FIELD_X, 0)
	_bg.size = Vector2(240 * UITheme.S, FIELD_H)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	field.add_child(_bg)
	_bg_left = TextureRect.new()
	_bg_left.position = Vector2.ZERO
	_bg_left.size = Vector2(FIELD_X, FIELD_H)
	_bg_right = TextureRect.new()
	_bg_right.position = Vector2(FIELD_X + 240 * UITheme.S, 0)
	_bg_right.size = Vector2(FIELD_X, FIELD_H)
	for e: TextureRect in [_bg_left, _bg_right]:
		e.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		e.stretch_mode = TextureRect.STRETCH_SCALE
		e.mouse_filter = Control.MOUSE_FILTER_IGNORE
		field.add_child(e)
	_enemy_sprite = _make_sprite(field)
	_player_sprite = _make_sprite(field)
	_enemy_box = _make_box(field, ENEMY_BOX_POS, false)
	_player_box = _make_box(field, PLAYER_BOX_POS, true)
	# Barra inferior oficial (9-patch x2): mensaje a la izquierda, menús en cajas blancas.
	_bottom = Control.new()
	_bottom.position = Vector2(0, FIELD_H)
	_bottom.size = Vector2(VIEW_W, BAR_H)
	_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bottom)
	var tb := NinePatchRect.new()
	tb.texture = TEXTBOX_TEX
	tb.patch_margin_left = 16
	tb.patch_margin_right = 16
	tb.patch_margin_top = 8
	tb.patch_margin_bottom = 8
	tb.size = Vector2(VIEW_W, BAR_H) / float(UITheme.S)
	tb.scale = Vector2(UITheme.S, UITheme.S)
	tb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom.add_child(tb)
	_msg_label = UIKit.label("", MSG_FONT, Color.WHITE, true)
	_msg_label.position = Vector2(28, 12)
	_msg_label.size = Vector2(MSG_W_FULL, BAR_H - 24)
	_msg_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_msg_label.add_theme_color_override("font_shadow_color", MSG_SHADOW)
	_msg_label.add_theme_constant_override("shadow_offset_x", 2)
	_msg_label.add_theme_constant_override("shadow_offset_y", 2)
	_msg_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom.add_child(_msg_label)
	# Menú principal (Luchar / Mochila / Pokémon / Huir)
	_main_panel = _white_panel(Rect2(MAIN_X, 8, VIEW_W - 8 - MAIN_X, BAR_H - 16))
	_main_menu = GridContainer.new()
	_main_menu.columns = 2
	_main_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	_main_menu.add_theme_constant_override("h_separation", 0)
	_main_menu.add_theme_constant_override("v_separation", 0)
	_main_panel.add_child(_main_menu)
	_btn_fight = _menu_button("Luchar", _on_fight)
	_btn_bag = _menu_button("Mochila", _on_bag)
	_btn_switch = _menu_button("Pokémon", _on_switch)
	_btn_run = _menu_button("Huir", _on_run)
	_main_panel.visible = false
	# Menú de movimientos: rejilla 2x2 (nombre + PP) y caja con PP/tipo del movimiento marcado.
	_move_panel = _white_panel(Rect2(8, 8, MOVE_W, BAR_H - 16))
	_move_menu = VBoxContainer.new()
	_move_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	_move_panel.add_child(_move_menu)
	_move_panel.visible = false
	_info_panel = _white_panel(Rect2(8 + MOVE_W + 6, 8, VIEW_W - 8 - (8 + MOVE_W + 6), BAR_H - 16))
	var info_col := VBoxContainer.new()
	info_col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
	info_col.add_theme_constant_override("separation", 2)
	_info_panel.add_child(info_col)
	_info_pp = UIKit.label("", 20, FrlgMenuButton.INK)
	_info_type = UIKit.label("", 18, FrlgMenuButton.INK)
	info_col.add_child(_info_pp)
	info_col.add_child(_info_type)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_col.add_child(spacer)
	var back := FrlgMenuButton.new()
	back.text = "Volver"
	back.custom_minimum_size = Vector2(0, 48)
	back.add_theme_font_size_override("font_size", 20)
	back.pressed.connect(_show_main_menu)
	info_col.add_child(back)
	_info_panel.visible = false


func _white_panel(r: Rect2) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color.WHITE
	sb.border_color = PANEL_BORDER
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(4)
	p.add_theme_stylebox_override("panel", sb)
	_bottom.add_child(p)
	return p


func _make_sprite(parent: Control) -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.modulate.a = 0.0
	parent.add_child(t)
	return t


func _make_box(parent: Control, pos: Vector2, numbers: bool) -> BattleInfoBox:
	var b := BattleInfoBox.new()
	b.position = pos
	parent.add_child(b)
	b.setup(numbers)
	b.visible = false
	return b


func _menu_button(text: String, cb: Callable) -> Button:
	var b := FrlgMenuButton.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 56)
	b.add_theme_font_size_override("font_size", 20)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	_main_menu.add_child(b)
	return b


## Aplica el fondo de terreno: argumento "bg" > battle_bg del mapa > defecto (ver BattleBackdrop).
func _apply_backdrop(args: Dictionary) -> void:
	var map_bg: String = ""
	var outdoor: bool = true
	var map_id: StringName = GameState.world.map_id if GameState.world != null else &""
	if map_id != &"" and MapData.map_exists(map_id):
		var m: MapData = MapData.load_map(map_id, GameState.gym_map_patches(map_id))
		map_bg = m.battle_bg
		outdoor = m.outdoor
	backdrop_id = BattleBackdrop.resolve(String(args.get("bg", "")), map_bg, outdoor, eng == null or eng.state.is_wild)
	var tex: Texture2D = UIKit.texture(BattleBackdrop.texture_path(backdrop_id))
	_bg.texture = tex
	if tex != null:
		var l := AtlasTexture.new()
		l.atlas = tex
		l.region = Rect2(4, 0, 1, tex.get_height())
		_bg_left.texture = l
		var r := AtlasTexture.new()
		r.atlas = tex
		r.region = Rect2(4, 0, 1, tex.get_height())
		_bg_right.texture = r


## Recorta el sprite a su silueta y lo apoya (centro-abajo) sobre la plataforma, a escala x2 limitada por max_size.
func _place_sprite(spr: TextureRect, tex: Texture2D, feet: Vector2, max_size: Vector2) -> void:
	if tex == null:
		spr.texture = null
		return
	var box: Rect2i = Rect2i(Vector2i.ZERO, Vector2i(tex.get_size()))
	var img: Image = tex.get_image()
	if img != null:
		var used: Rect2i = img.get_used_rect()
		if used.size.x > 0 and used.size.y > 0:
			box = used
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = Rect2(box)
	var k: float = minf(SPRITE_SCALE, minf(max_size.x / box.size.x, max_size.y / box.size.y))
	spr.texture = at
	spr.size = Vector2(box.size) * k
	spr.position = feet - Vector2(spr.size.x / 2.0, spr.size.y)
	spr.pivot_offset = Vector2(spr.size.x / 2.0, spr.size.y)


func _sprite_of(side: int) -> TextureRect:
	return _player_sprite if side == BattleState.PLAYER else _enemy_sprite


func _box_of(side: int) -> BattleInfoBox:
	return _player_box if side == BattleState.PLAYER else _enemy_box


# ---------------------------------------------------------------- mensajes y espera

func _dur(seconds: float) -> float:
	return 0.0 if message_delay <= 0.0 else seconds


func _say(text: String, wait: bool = true) -> void:
	_msg_label.text = text
	_msg_label.visible_ratio = 0.0
	if text == "":
		return
	if message_delay > 0.0:
		var tw: Tween = create_tween()
		tw.tween_property(_msg_label, "visible_ratio", 1.0, minf(0.6, 0.02 * text.length()))
		await tw.finished
	_msg_label.visible_ratio = 1.0
	if wait:
		await _wait_advance(message_delay)


func _wait_advance(seconds: float) -> void:
	if seconds <= 0.0:
		await get_tree().process_frame
		return
	_wait_id += 1
	var my_id: int = _wait_id
	_waiting = true
	get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if _wait_id == my_id and _waiting:
			_advance.emit())
	await _advance
	_waiting = false


func _input(event: InputEvent) -> void:
	if not _waiting:
		return
	var go: bool = event.is_action_pressed("ui_accept")
	var mb := event as InputEventMouseButton
	if mb != null and mb.pressed:
		go = true
	if go and Time.get_ticks_msec() - _last_advance_ms > 120:
		_last_advance_ms = Time.get_ticks_msec()
		_wait_id += 1
		get_viewport().set_input_as_handled()
		_advance.emit()


# ---------------------------------------------------------------- bucle principal

func _run() -> void:
	await _play(eng.start())
	while not eng.is_over():
		var action: BattleAction = await _choose_action()
		await _play(eng.resolve_turn_auto(action))
	await _finish()


func _choose_action() -> BattleAction:
	if auto_play:
		return eng.legal_actions(BattleState.PLAYER)[0]
	_show_main_menu()
	var a: BattleAction = await _action_chosen
	_hide_menus()
	return a


func _show_main_menu() -> void:
	var mon: PokemonInstance = eng.state.side(BattleState.PLAYER).mon()
	_msg_label.size.x = MAIN_X - 28 - 12
	_say("¿Qué hará %s?" % mon.name_es(db), false)
	_move_panel.visible = false
	_info_panel.visible = false
	_main_panel.visible = true
	_btn_run.disabled = not eng.state.is_wild
	_btn_switch.disabled = not eng.state.side(BattleState.PLAYER).has_reserve()
	_btn_fight.grab_focus.call_deferred()


func _hide_menus() -> void:
	_main_panel.visible = false
	_move_panel.visible = false
	_info_panel.visible = false
	_msg_label.visible = true
	_msg_label.size.x = MSG_W_FULL


func _unhandled_input(event: InputEvent) -> void:
	if _move_panel.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_show_main_menu()


func _on_fight() -> void:
	var mon: PokemonInstance = eng.state.side(BattleState.PLAYER).mon()
	UIKit.clear(_move_menu)
	_main_panel.visible = false
	_msg_label.visible = false
	_move_panel.visible = true
	_info_panel.visible = true
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 0)
	_move_menu.add_child(grid)
	for i: int in mon.moves.size():
		var s: MoveSlot = mon.moves[i]
		var mv: Dictionary = db.move(s.id)
		var b := FrlgMenuButton.new()
		b.text = "%s\nPP %d/%d" % [UIKit.move_name(s.id), s.pp, s.max_pp]
		b.custom_minimum_size = Vector2(0, 56)
		b.add_theme_font_size_override("font_size", _fit_font(b, UIKit.move_name(s.id), 20, (MOVE_W - 20) / 2.0 - 30.0))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.disabled = s.pp <= 0
		b.pressed.connect(_choose_move.bind(i))
		b.highlighted.connect(_show_move_info.bind(s, String(mv.get("type", ""))))
		grid.add_child(b)
	_info_pp.text = ""
	_info_type.text = ""
	if mon.moves.is_empty() or _all_without_pp(mon):
		var st := FrlgMenuButton.new()
		st.text = "Forcejeo"
		st.custom_minimum_size = Vector2(0, 56)
		st.add_theme_font_size_override("font_size", 20)
		st.pressed.connect(_choose_move.bind(-1))
		grid.add_child(st)
	UIKit.focus_first.call_deferred(_move_menu)


## Tamaño de fuente (<= base, >= 12) con el que `text` cabe en max_w px.
func _fit_font(c: Control, text: String, base: int, max_w: float) -> int:
	var font: Font = c.get_theme_font("font", "Button")
	var fs: int = base
	while fs > 12 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > max_w:
		fs -= 1
	return fs


func _show_move_info(slot: MoveSlot, type_id: String) -> void:
	_info_pp.text = "PP %d/%d" % [slot.pp, slot.max_pp]
	_info_type.text = "Tipo\n%s" % UIKit.type_name(type_id)


func _all_without_pp(mon: PokemonInstance) -> bool:
	for s: MoveSlot in mon.moves:
		if s.pp > 0:
			return false
	return true


func _choose_move(index: int) -> void:
	_action_chosen.emit(BattleAction.fight(index))


func _on_bag() -> void:
	var sd: BattleSide = eng.state.side(BattleState.PLAYER)
	var ids: Array = []
	for id: Variant in sd.bag.keys():
		if int(sd.bag[id]) > 0:
			ids.append(String(id))
	ids.sort()
	var rows: Array[Dictionary] = []
	for id: String in ids:
		var item: Dictionary = db.item(StringName(id))
		var usable: bool = true
		match String(item.get("type", "")):
			"ball":
				usable = eng.state.is_wild
			"heal":
				usable = _any_healable(sd, item)
		rows.append({"lines": ["%s  x%d" % [String(item.get("name_es", id)), int(sd.bag[id])]], "disabled": not usable})
	var idx: int = await Dialogs.pick(self, "Mochila", rows)
	if idx < 0:
		_show_main_menu()
		return
	var item_id := StringName(ids[idx])
	var item2: Dictionary = db.item(item_id)
	if String(item2.get("type", "")) == "ball":
		_action_chosen.emit(BattleAction.item(item_id, sd.active))
		return
	var party_rows: Array[Dictionary] = Dialogs.party_rows(sd.party, func(_i: int, p: PokemonInstance) -> bool: return ItemUse.can_heal(p, item2))
	var target: int = await Dialogs.pick(self, "¿A quién le das %s?" % String(item2.get("name_es", item_id)), party_rows)
	if target < 0:
		_show_main_menu()
		return
	_action_chosen.emit(BattleAction.item(item_id, target))


func _any_healable(sd: BattleSide, item: Dictionary) -> bool:
	for p: PokemonInstance in sd.party:
		if ItemUse.can_heal(p, item):
			return true
	return false


func _on_switch() -> void:
	var sd: BattleSide = eng.state.side(BattleState.PLAYER)
	var rows: Array[Dictionary] = Dialogs.party_rows(sd.party,
		func(i: int, p: PokemonInstance) -> bool: return i != sd.active and not p.is_fainted())
	var idx: int = await Dialogs.pick(self, "¿Qué Pokémon sale?", rows)
	if idx < 0:
		_show_main_menu()
		return
	_action_chosen.emit(BattleAction.switch_to(idx))


func _on_run() -> void:
	_action_chosen.emit(BattleAction.run())


func _forced_switch() -> void:
	var sd: BattleSide = eng.state.side(BattleState.PLAYER)
	var rows: Array[Dictionary] = Dialogs.party_rows(sd.party,
		func(i: int, p: PokemonInstance) -> bool: return i != sd.active and not p.is_fainted())
	var idx: int = await Dialogs.pick(self, "¿Qué Pokémon sale?", rows, false)
	await _play(eng.resolve_forced_switch(BattleState.PLAYER, idx))


# ---------------------------------------------------------------- reproduccion de eventos

func _play(events: Array[BattleEvent]) -> void:
	for e: BattleEvent in events:
		await _play_event(e)
	if not eng.is_over() and eng.state.side(BattleState.PLAYER).pending_switch:
		await _forced_switch()


func _play_event(e: BattleEvent) -> void:
	var text: String = BattleMessages.text(e, _tpl)
	match e.type:
		BattleEvent.Type.SEND_OUT:
			_on_send_out(e)
			await _say(text)
		BattleEvent.Type.DAMAGE, BattleEvent.Type.HEAL:
			var side: int = int(e.data["side"])
			if text != "":
				await _say(text, false)
			await _box_of(side).bar.animate(int(e.data["hp_before"]), int(e.data["hp_after"]), int(e.data["max_hp"]), _dur(0.5))
			if text != "":
				await _wait_advance(message_delay * 0.6)
			elif e.type == BattleEvent.Type.HEAL:
				await _wait_advance(message_delay * 0.3)
		BattleEvent.Type.STATUS_SET:
			_box_of(int(e.data["side"])).set_status(StringName(e.data.get("status", "")))
			await _say(text)
		BattleEvent.Type.STATUS_CURED:
			_box_of(int(e.data["side"])).set_status(&"")
			await _say(text)
		BattleEvent.Type.FAINT:
			await _faint_anim(int(e.data["side"]))
			await _say(text)
			if int(e.data["side"]) == BattleState.ENEMY and _mc_arch != &"":
				var cry: String = McScript.faint_line(db, _mc_arch, _rng)  # p. ej. el MC que llora al caer un Pokemon suyo
				if cry != "":
					await _say(cry)
		BattleEvent.Type.CAPTURE_SHAKE:
			await _shake_anim()
		BattleEvent.Type.CAPTURE_RESULT:
			await _say(text)
			if bool(e.data.get("caught", false)):
				_enemy_sprite.modulate.a = 0.4
		BattleEvent.Type.EXP_GAIN:
			var xp: PokemonInstance = e.data.get("pokemon") as PokemonInstance
			if xp != null and eng.state.side(BattleState.PLAYER).mon() == xp:
				_player_box.exp_ratio = _exp_ratio(xp)
			await _say(text)
		BattleEvent.Type.LEVEL_UP:
			_player_box.set_level(int(e.data["n"]))
			var p: PokemonInstance = e.data.get("pokemon") as PokemonInstance
			if p != null and eng.state.side(BattleState.PLAYER).mon() == p:
				_player_box.bar.max_hp = p.max_hp()
				_player_box.bar.set_instant(p.hp, p.max_hp())
				_player_box.exp_ratio = _exp_ratio(p)
			await _say(text)
		BattleEvent.Type.MOVE_LEARN_PROMPT:
			var mon: PokemonInstance = e.data["pokemon"] as PokemonInstance
			for r: BattleEvent in await Dialogs.learn_move(self, mon, StringName(e.data["move_id"])):
				await _say(BattleMessages.text(r, _tpl))
		BattleEvent.Type.BATTLE_END, BattleEvent.Type.SWITCH_REQUIRED:
			pass
		_:
			if text != "":
				await _say(text)


func _on_send_out(e: BattleEvent) -> void:
	var side: int = int(e.data["side"])
	var mon: PokemonInstance = e.data["pokemon"] as PokemonInstance
	var spr: TextureRect = _sprite_of(side)
	var tex: Texture2D = UIKit.texture(UIKit.sprite_path(mon.species_id, "back" if side == BattleState.PLAYER else "front"))
	if side == BattleState.PLAYER:
		_place_sprite(spr, tex, PLAYER_FEET, PLAYER_MAX)
	else:
		_place_sprite(spr, tex, ENEMY_FEET, ENEMY_MAX)
	spr.modulate.a = 1.0
	spr.scale = Vector2.ONE
	spr.rotation = 0.0
	var box: BattleInfoBox = _box_of(side)
	box.visible = true
	box.show_mon(mon.name_es(db), int(e.data["level"]), int(e.data["hp"]), int(e.data["max_hp"]), mon.status, mon.gender,
		_exp_ratio(mon) if side == BattleState.PLAYER else -1.0)
	if message_delay > 0.0:
		spr.scale = Vector2(0.2, 0.2)
		var tw: Tween = create_tween()
		tw.tween_property(spr, "scale", Vector2.ONE, 0.25)


## Fracción de EXP hacia el siguiente nivel (0..1) para la barra azul de la caja del jugador.
func _exp_ratio(p: PokemonInstance) -> float:
	var growth := StringName(db.species(p.species_id).get("growth_rate", "medium"))
	var max_level: int = int(db.battle_cfg().get("max_level", 100))
	if p.level >= max_level:
		return 1.0
	var lo: int = ExpCalc.exp_for_level(growth, p.level)
	var hi: int = ExpCalc.exp_for_level(growth, p.level + 1)
	return clampf(float(p.exp - lo) / float(maxi(1, hi - lo)), 0.0, 1.0)


func _faint_anim(side: int) -> void:
	var spr: TextureRect = _sprite_of(side)
	if message_delay > 0.0:
		var tw: Tween = create_tween()
		tw.tween_property(spr, "modulate:a", 0.0, 0.4)
		await tw.finished
	spr.modulate.a = 0.0


func _shake_anim() -> void:
	if message_delay <= 0.0:
		await get_tree().process_frame
		return
	var tw: Tween = create_tween()
	tw.tween_property(_enemy_sprite, "rotation", 0.25, 0.1)
	tw.tween_property(_enemy_sprite, "rotation", -0.25, 0.2)
	tw.tween_property(_enemy_sprite, "rotation", 0.0, 0.1)
	await tw.finished
	await _wait_advance(0.4)


# ---------------------------------------------------------------- fin

func _finish() -> void:
	var st: BattleState = eng.state
	var result: Dictionary = GameState.apply_battle_outcome(st)
	var delta: int = int(result.get("money_delta", 0))
	match st.outcome:
		BattleState.Outcome.WIN:
			if st.gym_n >= 0:
				await _say(UIKit.text("ui_gym_combate_gana"))
			elif st.rental:
				await _say(UIKit.msg("battle_won_rental"))
			elif not st.is_wild:
				await _say(UIKit.msg("battle_won_prize", {"money": delta}))
		BattleState.Outcome.LOSE:
			if st.gym_n >= 0:
				await _say(UIKit.text("ui_gym_combate_pierde"))
			elif st.rental:
				await _say(UIKit.msg("battle_lost_rental"))
			else:
				await _say(UIKit.msg("battle_lost_wild" if st.is_wild else "battle_lost_fine", {"money": -delta}))
		BattleState.Outcome.CAPTURED:
			if String(result.get("captured", "")) == "box" and st.captured != null:
				await _say(UIKit.msg("sent_to_box", {"name": st.captured.name_es(db)}))
	for p: PokemonInstance in st.leveled_up:
		var to: StringName = Progression.pending_evolution(p, db)
		if to != &"":
			await Dialogs.evolve(self, p, to)
	finished = true
	battle_finished.emit(int(st.outcome))
	if navigate_on_finish:
		SceneRouter.go_back(&"overworld")
