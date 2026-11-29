class_name DebugOptionsScreen
extends Screen
## OPCIONES DE PRUEBA (debug): atajos para probar el prototipo. No forman parte del juego.

const REP_STEP := 20

var info: Label
var status: Label
var touch_button: Button


func _build() -> void:
	var t: Label = UIKit.label("[PRUEBA] Opciones de depuración", UITheme.FONT_SIZE, Color(1.0, 0.6, 0.3))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root_box.add_child(t)
	status = UIKit.label("", UITheme.FONT_SMALL, UITheme.TEXT)
	root_box.add_child(status)
	var sl: Array = UIKit.scroll_list()
	root_box.add_child(sl[0])
	var list: VBoxContainer = sl[1]
	var ball := _first_item_of_type("ball")
	var heal := _first_item_of_type("heal")
	list.add_child(UIKit.button("+%d reputación" % REP_STEP, _add_rep.bind(REP_STEP)))
	list.add_child(UIKit.button("-%d reputación" % REP_STEP, _add_rep.bind(-REP_STEP)))
	list.add_child(UIKit.button("+1000 dinero", _add_money.bind(1000)))
	list.add_child(UIKit.button("+5 %s" % _item_name(ball), _add_item.bind(ball, 5)))
	list.add_child(UIKit.button("+5 %s" % _item_name(heal), _add_item.bind(heal, 5)))
	list.add_child(UIKit.button("+1 franja", _next_slot))
	list.add_child(UIKit.button("Dormir ya", _sleep_now))
	list.add_child(UIKit.button("Avanzar día del ciclo", _next_cycle_day))
	list.add_child(UIKit.button("Forzar visita MC hoy", _force_visit))
	list.add_child(UIKit.button("Desbloquear funcionario", _unlock_civil))
	list.add_child(UIKit.button("Firmar almazara ya", _sign_rent))
	list.add_child(UIKit.button("Abrir gimnasio rápido (tipo del inicial)", _open_gym))
	list.add_child(UIKit.button("Saltar a día de Elegido en el gimnasio", _jump_elegido_gym))
	list.add_child(UIKit.button("Curar equipo gratis", _heal))
	list.add_child(UIKit.button("+5 niveles al primero", _level_up))
	touch_button = UIKit.button("", _toggle_touch)
	list.add_child(touch_button)
	list.add_child(UIKit.button("Reiniciar partida", _reset))
	info = UIKit.label("", UITheme.FONT_SMALL, UITheme.TEXT, true)
	root_box.add_child(info)
	root_box.add_child(UIKit.button("Volver", _on_back))
	_refresh()


func _toggle_touch() -> void:
	TouchControls.force_visible = not TouchControls.force_visible
	_refresh_touch_button()


func _refresh_touch_button() -> void:
	touch_button.text = "Controles táctiles: %s" % ("visibles" if TouchControls.force_visible else "automático")


func _first_item_of_type(kind: String) -> StringName:
	var best: String = ""
	for id: String in UIKit.db().items_by_type(kind):
		if best == "" or id < best:
			best = id
	return StringName(best)


func _item_name(id: StringName) -> String:
	return String(UIKit.db().item(id).get("name_es", String(id)))


func _refresh() -> void:
	_refresh_touch_button()
	var pl: PlayerState = GameState.player
	status.text = "Dinero %d  Rep. %d  Límite de equipo %d\n%s" % [pl.money, pl.reputation, GameState.trainer_team_limit(), GameState.date_text()]


func _add_rep(delta: int) -> void:
	GameState.player.reputation = maxi(0, GameState.player.reputation + delta)
	info.text = "Reputación: %d (límite de equipo %d)" % [GameState.player.reputation, GameState.trainer_team_limit()]
	_refresh()


func _add_money(delta: int) -> void:
	GameState.add_money(delta, &"debug")
	info.text = "+%d de dinero." % delta
	_refresh()


func _add_item(id: StringName, qty: int) -> void:
	GameState.add_item(id, qty)
	info.text = "+%d %s." % [qty, _item_name(id)]


func _next_slot() -> void:
	GameState.debug_next_slot()
	info.text = "Franja: %s" % GameState.date_text()
	_refresh()


func _sleep_now() -> void:
	var sm: Dictionary = GameState.debug_sleep_now()
	info.text = "Dormido: %s -> %s (balance %+d ₽). Apareces en casa." % [sm["from_text"], sm["to_text"], int(sm["ledger"]["net"])]
	_refresh()


func _next_cycle_day() -> void:
	GameState.debug_next_cycle_day()
	var i: Dictionary = GameState.mc_info()
	info.text = "Día del ciclo %d/21, Elegido con %d medallas. %s" % [int(i["cday"]) + 1, int(i["medals"]), GameState.date_text()]
	_refresh()


func _force_visit() -> void:
	var cday: int = GameState.debug_force_visit()
	info.text = "Sin visitas en los datos." if cday < 0 else "Visita en la Ruta 3 hoy (día %d/21, mañana). %s" % [cday + 1, GameState.date_text()]
	_refresh()


func _unlock_civil() -> void:
	GameState.debug_unlock_civil_service()
	info.text = "Funcionario desbloqueado: licencia y solicitud listas (turno disponible hoy)."
	_refresh()


func _sign_rent() -> void:
	info.text = "Almazara firmada: ve a la almazara." if GameState.debug_sign_rent() else "Ya había contrato de alquiler."
	_refresh()


func _open_gym() -> void:
	var r: Dictionary = GameState.debug_open_gym()
	if bool(r["ok"]):
		info.text = "Gimnasio abierto: %s (tipo %s). Despacho de la almazara para abrir jornada." % [GameState.player.gym.name,
			GymRules.type_name(UIKit.db(), GameState.player.gym.type)]
	else:
		info.text = "No se pudo abrir el gimnasio: %s" % String(r.get("reason", ""))
	_refresh()


func _jump_elegido_gym() -> void:
	var cday: int = GameState.debug_jump_elegido_gym()
	info.text = "Sin visitas del Elegido al gimnasio en los datos." if cday < 0 else "Día %d/21 (Elegido en el gimnasio, mañana). %s" % [cday + 1, GameState.date_text()]
	_refresh()


func _heal() -> void:
	GameState.heal_party_free()
	info.text = "Equipo curado."


func _level_up() -> void:
	var db: GameData = UIKit.db()
	var party: Array[PokemonInstance] = GameState.player.party
	if party.is_empty():
		return
	var p: PokemonInstance = party[0]
	var max_level: int = int(db.battle_cfg().get("max_level", 100))
	var target: int = mini(p.level + 5, max_level)
	if target <= p.level:
		info.text = "Ya está al nivel máximo."
		return
	var growth := StringName(db.species(p.species_id).get("growth_rate", "medium"))
	var lines: PackedStringArray = []
	var events: Array[BattleEvent] = Progression.apply_exp(p, ExpCalc.exp_for_level(growth, target) - p.exp, db)
	for e: BattleEvent in events:
		if e.type == BattleEvent.Type.MOVE_LEARN_PROMPT:
			for r: BattleEvent in await Dialogs.learn_move(self, p, StringName(e.data["move_id"])):
				lines.append(BattleMessages.text(r, db.dialogue(&"battle_es")))
		elif e.type != BattleEvent.Type.EXP_GAIN:
			lines.append(BattleMessages.text(e, db.dialogue(&"battle_es")))
	var to: StringName = Progression.pending_evolution(p, db)
	if to != &"":
		await Dialogs.evolve(self, p, to)
	GameState.party_changed.emit()
	info.text = "\n".join(lines)
	_refresh()


func _reset() -> void:
	var ok: bool = await Dialogs.confirm(self, "¿Reiniciar la partida? Se pierde todo el progreso.", "Reiniciar", "Cancelar")
	if ok:
		SceneRouter.goto(&"title")


func _on_back() -> void:
	SceneRouter.go_back(&"overworld")
