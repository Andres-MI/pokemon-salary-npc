class_name BattleScene
extends Control
## Escena de combate: reproduce los eventos del BattleEngine, recoge acciones y aplica el resultado.
## args (SceneRouter): {"mode":"wild","zone":id,"slot":id} | {"mode":"rental","n":i} | {"mode":"trainer","trainer_id":id,"picked":[idx]} | {"engine": BattleEngine}

signal battle_finished(outcome: int)
signal _advance
signal _action_chosen(action: BattleAction)

const SPRITE_PX := 80 * UITheme.S
const BOX_W := 128 * UITheme.S
const BOX_H := 38 * UITheme.S
const BOTTOM_H := 88 * UITheme.S

var eng: BattleEngine
var db: GameData
var message_delay: float = 1.0  # segundos de espera automatica por mensaje (0 = sin esperas)
var auto_play: bool = false  # tests: elige acciones solo
var navigate_on_finish: bool = true
var finished: bool = false

var _tpl: Dictionary
var _wait_id: int = 0
var _waiting: bool = false
var _last_advance_ms: int = 0
var _enemy_sprite: TextureRect
var _player_sprite: TextureRect
var _enemy_box: BattleInfoBox
var _player_box: BattleInfoBox
var _msg_label: Label
var _bottom: Panel
var _main_menu: GridContainer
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
	if String(args.get("mode", "")) == "rental" and GameState.shift != null:
		return BattleFactory.rental(db, db.exam(), GameState.shift.aspirants[int(args.get("n", 0))], pl.party, _rng)
	return BattleFactory.wild(db, StringName(args.get("zone", "")), pl.party, pl.bag, _rng, StringName(args.get("slot", "")))


# ---------------------------------------------------------------- UI

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.55, 0.78, 0.55)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var rows := VBoxContainer.new()
	rows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rows.add_theme_constant_override("separation", 0)
	add_child(rows)
	# Campo: ocupa lo que sobra sobre el panel inferior.
	var field := Control.new()
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_child(field)
	var ground := ColorRect.new()
	ground.color = Color(0.42, 0.65, 0.42)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(ground, Vector4(0, 0.55, 1, 1), Vector4(0, 0, 0, 0))
	field.add_child(ground)
	_enemy_sprite = _make_sprite(field, Vector4(1, 0, 1, 0), Vector4(-SPRITE_PX - 8 * UITheme.S, 4, -8 * UITheme.S, 4 + SPRITE_PX))
	_player_sprite = _make_sprite(field, Vector4(0, 1, 0, 1), Vector4(10 * UITheme.S, -SPRITE_PX, 10 * UITheme.S + SPRITE_PX, 0))
	_enemy_box = _make_box(field, Vector4(0, 0, 0, 0), Vector4(8, 8, 8 + BOX_W, 8 + BOX_H), false)
	_player_box = _make_box(field, Vector4(1, 1, 1, 1), Vector4(-BOX_W - 8, -BOX_H - 8, -8, -8), true)
	# Panel inferior: mensaje a la izquierda, menu a la derecha (o menu de movimientos a todo el ancho).
	_bottom = Panel.new()
	_bottom.custom_minimum_size = Vector2(0, BOTTOM_H)
	rows.add_child(_bottom)
	_msg_label = UIKit.label("", UITheme.FONT_SIZE, UITheme.TEXT, true)
	_anchor(_msg_label, Vector4(0, 0, 1, 1), Vector4(12, 8, -12, -8))
	_bottom.add_child(_msg_label)
	_main_menu = GridContainer.new()
	_main_menu.columns = 2
	_anchor(_main_menu, Vector4(0.5, 0, 1, 1), Vector4(4, 8, -8, -8))
	_btn_fight = _menu_button("Luchar", _on_fight)
	_btn_bag = _menu_button("Mochila", _on_bag)
	_btn_switch = _menu_button("Pokémon", _on_switch)
	_btn_run = _menu_button("Huir", _on_run)
	_bottom.add_child(_main_menu)
	_main_menu.visible = false
	_move_menu = VBoxContainer.new()
	_anchor(_move_menu, Vector4(0, 0, 1, 1), Vector4(6, 6, -6, -6))
	_move_menu.add_theme_constant_override("separation", 2 * UITheme.S)
	_bottom.add_child(_move_menu)
	_move_menu.visible = false


## anchors = (left, top, right, bottom) en 0..1; offsets = (left, top, right, bottom) en px.
func _anchor(c: Control, anchors: Vector4, offsets: Vector4) -> void:
	c.anchor_left = anchors.x
	c.anchor_top = anchors.y
	c.anchor_right = anchors.z
	c.anchor_bottom = anchors.w
	c.offset_left = offsets.x
	c.offset_top = offsets.y
	c.offset_right = offsets.z
	c.offset_bottom = offsets.w
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH
	c.grow_vertical = Control.GROW_DIRECTION_BOTH


func _make_sprite(parent: Control, anchors: Vector4, offsets: Vector4) -> TextureRect:
	var t := TextureRect.new()
	_anchor(t, anchors, offsets)
	t.pivot_offset = Vector2(SPRITE_PX / 2.0, SPRITE_PX * 0.9)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.modulate.a = 0.0
	parent.add_child(t)
	return t


func _make_box(parent: Control, anchors: Vector4, offsets: Vector4, numbers: bool) -> BattleInfoBox:
	var b := BattleInfoBox.new()
	_anchor(b, anchors, offsets)
	parent.add_child(b)
	b.setup(numbers)
	b.visible = false
	return b


func _menu_button(text: String, cb: Callable) -> Button:
	var b: Button = UIKit.button(text, cb, Vector2(0, UIKit.BTN_H))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_main_menu.add_child(b)
	return b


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
	_msg_label.anchor_right = 0.5
	_say("¿Qué hará %s?" % mon.name_es(db), false)
	_move_menu.visible = false
	_main_menu.visible = true
	_btn_run.disabled = not eng.state.is_wild
	_btn_switch.disabled = not eng.state.side(BattleState.PLAYER).has_reserve()
	_btn_fight.grab_focus.call_deferred()


func _hide_menus() -> void:
	_main_menu.visible = false
	_move_menu.visible = false
	_msg_label.visible = true
	_msg_label.anchor_right = 1.0


func _on_fight() -> void:
	var mon: PokemonInstance = eng.state.side(BattleState.PLAYER).mon()
	UIKit.clear(_move_menu)
	_main_menu.visible = false
	_msg_label.visible = false
	_move_menu.visible = true
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 2 * UITheme.S)
	grid.add_theme_constant_override("v_separation", 2 * UITheme.S)
	_move_menu.add_child(grid)
	for i: int in mon.moves.size():
		var s: MoveSlot = mon.moves[i]
		var mv: Dictionary = db.move(s.id)
		var b: Button = UIKit.button("%s\n%s  PP %d/%d" % [UIKit.move_name(s.id),
			UIKit.type_name(String(mv.get("type", ""))), s.pp, s.max_pp], _choose_move.bind(i), Vector2(0, 26 * UITheme.S))
		b.add_theme_font_size_override("font_size", UITheme.FONT_SMALL)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = s.pp <= 0
		grid.add_child(b)
	if mon.moves.is_empty() or _all_without_pp(mon):
		var st: Button = UIKit.button("Forcejeo", _choose_move.bind(-1), Vector2(0, 26 * UITheme.S))
		grid.add_child(st)
	var back: Button = UIKit.button("Volver", _show_main_menu, Vector2(0, UIKit.BTN_H))
	_move_menu.add_child(back)
	UIKit.focus_first.call_deferred(_move_menu)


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
		BattleEvent.Type.LEVEL_UP:
			_player_box.set_level(int(e.data["n"]))
			var p: PokemonInstance = e.data.get("pokemon") as PokemonInstance
			if p != null and eng.state.side(BattleState.PLAYER).mon() == p:
				_player_box.bar.max_hp = p.max_hp()
				_player_box.bar.set_instant(p.hp, p.max_hp())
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
	spr.texture = UIKit.texture(UIKit.sprite_path(mon.species_id, "back" if side == BattleState.PLAYER else "front"))
	spr.modulate.a = 1.0
	spr.scale = Vector2.ONE
	spr.rotation = 0.0
	var box: BattleInfoBox = _box_of(side)
	box.visible = true
	box.show_mon(mon.name_es(db), int(e.data["level"]), int(e.data["hp"]), int(e.data["max_hp"]), mon.status)
	if message_delay > 0.0:
		spr.scale = Vector2(0.2, 0.2)
		var tw: Tween = create_tween()
		tw.tween_property(spr, "scale", Vector2.ONE, 0.25)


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
			if st.rental:
				await _say(UIKit.msg("battle_won_rental"))
			elif not st.is_wild:
				await _say(UIKit.msg("battle_won_prize", {"money": delta}))
		BattleState.Outcome.LOSE:
			if st.rental:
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
