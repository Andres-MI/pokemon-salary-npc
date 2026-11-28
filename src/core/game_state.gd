extends Node
## Autoload GameState: envuelve PlayerState y emite senales de cambio.

signal money_changed(total: int)
signal party_changed()
signal bag_changed()
signal reputation_changed(value: int)
signal flag_changed(flag: String)
signal slot_changed(slot: StringName)  # cambio de franja (manana/tarde/noche)
signal day_changed(day: int)
signal rent_processed(events: Array)
signal mc_events(events: Array)  # eventos de McSimulation.on_new_day tras dormir
signal mc_changed()  # tras resolver una visita de Elegido/MC
signal gym_changed()  # registro, equipo, ayudantes, mejoras o informe del gimnasio
signal gym_day_opened(day: GymDay)
signal gym_day_closed(report: Dictionary)
signal gym_events(events: Array)  # eventos de GymEconomy.on_new_day tras dormir (sueldos, desalojo, penalizaciones)
signal forced_sleep_due()  # noche llena: quien controle el mapa debe llamar a sleep() tras volver al mapa

var player: PlayerState = PlayerState.new()
var shift: ExamShift = null  # turno de examen en curso (transitorio, no se guarda)
var gym_day: GymDay = null  # jornada del gimnasio en curso (transitoria: se reconstruye desde player.gym.today)
var world: WorldState:
	get:
		return player.world


## Partida nueva. Sin dinero ni mochila: los entrega la madre en la casa (comando start_kit).
func new_game(class_id: StringName, gender: StringName, starter_id: StringName) -> void:
	player = PlayerState.new_game(DataDB.data, class_id, gender, starter_id, RandomNumberGenerator.new(), false)
	shift = null
	gym_day = null
	money_changed.emit(player.money)
	party_changed.emit()
	bag_changed.emit()


func add_money(delta: int, reason: StringName = &"other") -> bool:
	var ok: bool = player.add_money(delta, reason)
	if ok:
		money_changed.emit(player.money)
	return ok


func add_reputation(delta: int) -> void:
	player.reputation = maxi(0, player.reputation + delta)
	reputation_changed.emit(player.reputation)


## Reputacion/flags tras un combate del overworld (ver OverworldRules). Devuelve el cambio de reputacion.
func apply_overworld_result(cmd: Dictionary, won: bool) -> int:
	var delta: int = OverworldRules.apply_battle_result(player, cmd, won, DataDB.balance(&"overworld"))
	if delta != 0:
		reputation_changed.emit(player.reputation)
	return delta


func set_flag(flag: String) -> void:
	player.world.set_flag(flag)
	flag_changed.emit(flag)


func add_item(id: StringName, qty: int) -> void:
	player.add_item(id, qty)
	bag_changed.emit()


func use_item(id: StringName) -> bool:
	var ok: bool = player.use_item(id)
	if ok:
		bag_changed.emit()
	return ok


## true si entra al equipo; false si va a la PC.
func add_pokemon(p: PokemonInstance) -> bool:
	var in_party: bool = player.add_pokemon(p, int(DataDB.data.battle_cfg().get("max_party", 6)))
	party_changed.emit()
	return in_party


func _max_party() -> int:
	return int(DataDB.data.battle_cfg().get("max_party", 6))


func deposit(party_index: int) -> bool:
	var ok: bool = player.deposit(party_index)
	party_changed.emit()
	return ok


func withdraw(box_index: int) -> bool:
	var ok: bool = player.withdraw(box_index, _max_party())
	party_changed.emit()
	return ok


func swap_with_box(party_index: int, box_index: int) -> bool:
	var ok: bool = player.swap_with_box(party_index, box_index)
	party_changed.emit()
	return ok


func swap_party(a: int, b: int) -> bool:
	var ok: bool = player.swap_party(a, b)
	party_changed.emit()
	return ok


## Cura gratis a todo el equipo (opciones de prueba).
func heal_party_free() -> void:
	for p: PokemonInstance in player.party:
		p.heal_full()
	party_changed.emit()


func trainer_team_limit() -> int:
	return player.trainer_team_limit(DataDB.data)


## Cobra y cura en el Centro. Devuelve lo cobrado.
func visit_center() -> int:
	var charged: int = PokeCenter.visit(player, DataDB.data.battle_cfg())
	advance_time(&"heal")
	money_changed.emit(player.money)
	party_changed.emit()
	return charged


## Aplica premio/multa/captura de un combate terminado.
func apply_battle_outcome(state: BattleState) -> Dictionary:
	var result: Dictionary = BattleOutcome.apply(state, player)
	var won: bool = state.outcome == BattleState.Outcome.WIN
	player.world.last_battle = {"won": won, "lost": state.outcome == BattleState.Outcome.LOSE,
		"wild": state.is_wild, "rental": state.rental}
	if state.gym_n >= 0:  # jornada del gimnasio: no consume tiempo (la jornada ya consumio la franja)
		player.world.last_battle["gym"] = true
		if gym_day == null:
			gym_day = GymDay.rebuild(DataDB.data, player)
		if gym_day != null:
			gym_day.record_leader(player, state.gym_n, won)
		if state.mc_app != &"":
			player.world.last_battle["enemy_level"] = BattleFactory.side_avg_level(state.side(BattleState.ENEMY))
			result["mc"] = mc_record(state.mc_app, won)
	elif state.rental:
		if shift != null:
			shift.record_battle(won)
	else:
		advance_time(&"combat")
		if state.mc_app != &"":
			player.world.last_battle["enemy_level"] = BattleFactory.side_avg_level(state.side(BattleState.ENEMY))
			result["mc"] = mc_record(state.mc_app, won)
	money_changed.emit(player.money)
	party_changed.emit()
	bag_changed.emit()
	return result


# ---------------------------------------------------------------- Elegidos / MC

## Visita presente ahora (dia y franja actuales) en `place` ("ruta3" | "ayuntamiento"); {} si no hay o ya resuelta.
func mc_appearance(place: StringName) -> Dictionary:
	var app: Dictionary = McSimulation.appearance_at(player.mc, DataDB.data, player.calendar.day_index,
		player.calendar.slot_id(calendar_cfg()), place)
	return {} if bool(app.get("done", false)) else app


## Visita por su id (aunque ya este resuelta): para reanudar la cutscene tras el combate.
func mc_app_of(visit_id: StringName) -> Dictionary:
	return McSimulation.app_from_id(player.mc, DataDB.data, String(visit_id))


## Equipo del jugador para el reto: nada si no hay aptos (el reto se queda abierto, sin multa).
func mc_challengeable() -> bool:
	return player.has_able_pokemon()


## Estado derivado de hoy: ver McSimulation.cycle_info.
func mc_info() -> Dictionary:
	return McSimulation.cycle_info(player.mc, DataDB.data, player.calendar.day_index)


## Resuelve una visita (gane/pierda): racha, resultados y reputacion. Devuelve el resultado de McSimulation.record_visit.
func mc_record(visit_id: StringName, won: bool) -> Dictionary:
	var r: Dictionary = McSimulation.record_visit(player.mc, DataDB.data, String(visit_id), won)
	if int(r["rep"]) != 0:
		add_reputation(int(r["rep"]))
	mc_changed.emit()
	return r


# ---------------------------------------------------------------- tiempo y economia

func calendar_cfg() -> Dictionary:
	return DataDB.balance(&"calendar")


## Suma los puntos de una accion (combat, warp, heal, shop). Emite slot_changed y, si la noche
## se llena, forced_sleep_due (no duerme solo: lo hace el mapa al estar libre).
func advance_time(action: StringName) -> void:
	var cfg: Dictionary = calendar_cfg()
	var r: Dictionary = player.calendar.advance(action, cfg)
	if bool(r["slot_changed"]):
		slot_changed.emit(player.calendar.slot_id(cfg))
	if player.calendar.forced_sleep_due(cfg):
		forced_sleep_due.emit()


## Dormir (o sueno forzado): amanece el dia siguiente. Devuelve el resumen
## {from_day, to_day, from_text, to_text, ledger: {day, entries, totals, net}, rent: [eventos]}.
func sleep() -> Dictionary:
	var cfg: Dictionary = calendar_cfg()
	var from_day: int = player.calendar.day_index
	if not player.gym.today.is_empty():  # jornada sin cerrar: se liquida con lo jugado
		close_gym_day()
	player.calendar.sleep()
	var closed: Dictionary = player.ledger.close_day(player.calendar.day_index)
	var gym_ev: Array[Dictionary] = GymEconomy.on_new_day(player, DataDB.data, player.calendar.day_index)
	var events: Array[Dictionary] = []
	for e: Dictionary in gym_ev:
		if e["kind"] == &"rent":
			events.append(e)
	var mc_ev: Array[Dictionary] = []
	for d: int in range(from_day + 1, player.calendar.day_index + 1):
		mc_ev.append_array(McSimulation.on_new_day(player.mc, DataDB.data, d, player.gym.open))
	gym_ev.append_array(GymEconomy.on_mc_events(player, DataDB.data, mc_ev))
	slot_changed.emit(player.calendar.slot_id(cfg))
	day_changed.emit(player.calendar.day_index)
	if not events.is_empty():
		rent_processed.emit(events)
	if not mc_ev.is_empty():
		mc_events.emit(mc_ev)
		mc_changed.emit()
	if not gym_ev.is_empty() or player.gym.open:
		reputation_changed.emit(player.reputation)
		gym_events.emit(gym_ev)
		gym_changed.emit()
	money_changed.emit(player.money)
	return {"from_day": from_day, "to_day": player.calendar.day_index,
		"from_text": Calendar.short_day_text(cfg, from_day), "to_text": Calendar.short_day_text(cfg, player.calendar.day_index),
		"ledger": closed, "rent": events, "mc": mc_ev, "gym": gym_ev}


## Donde despiertas al dormir: overworld.json -> home (o start). {map: StringName, cell: Vector2i, facing: Dir.D}.
func home_spot() -> Dictionary:
	var ow: Dictionary = DataDB.balance(&"overworld")
	var h: Dictionary = ow.get("home", ow.get("start", {}))
	var c: Array = h.get("cell", [0, 0])
	return {"map": StringName(h.get("map", "")), "cell": Vector2i(int(c[0]), int(c[1])), "facing": Dir.from_name(String(h.get("facing", "down")))}


# ---- opciones de prueba del tiempo

## +1 franja: pasa a la siguiente; de noche llena la franja (el overworld dormira al volver).
func debug_next_slot() -> void:
	var cfg: Dictionary = calendar_cfg()
	var before: int = player.calendar.slot
	player.calendar.consume_slot(cfg)
	if player.calendar.slot != before:
		slot_changed.emit(player.calendar.slot_id(cfg))
	else:
		player.calendar.points = maxi(player.calendar.points, int(cfg.get("points_per_slot", 12)))
		forced_sleep_due.emit()


## Dormir ya: amanece al dia siguiente y te coloca en casa (sin pasar por la cama). Devuelve el resumen.
func debug_sleep_now() -> Dictionary:
	var summary: Dictionary = sleep()
	var h: Dictionary = home_spot()
	var cell: Vector2i = h["cell"]
	world.map_id = h["map"]
	world.cell = cell
	world.facing = h["facing"]
	return summary


## Opciones de prueba (Elegidos): pone el dia `target` (a la manana), pasando por cada dia intermedio
## en McSimulation (historial, "no te cruzaste", titulares). Sin libro de cuentas ni alquiler. Devuelve los eventos.
func debug_set_day(target: int) -> Array[Dictionary]:
	var from_day: int = player.calendar.day_index
	var out: Array[Dictionary] = []
	for d: int in range(from_day + 1, target + 1):
		out.append_array(McSimulation.on_new_day(player.mc, DataDB.data, d))
	player.calendar.day_index = maxi(from_day, target)
	player.calendar.slot = 0
	player.calendar.points = 0
	slot_changed.emit(player.calendar.slot_id(calendar_cfg()))
	day_changed.emit(player.calendar.day_index)
	if not out.is_empty():
		mc_events.emit(out)
	mc_changed.emit()
	return out


## "Avanzar dia del ciclo": +1 dia.
func debug_next_cycle_day() -> void:
	debug_set_day(player.calendar.day_index + 1)


## "Forzar visita MC hoy": salta al proximo dia con visita en la Ruta 3 (hoy si aun no ha pasado la franja y no esta resuelta).
## Devuelve el dia de ciclo al que llega (-1 si no hay visitas en los datos).
func debug_force_visit() -> int:
	var sched: Dictionary = DataDB.data.elegidos_schedule()
	var today: int = player.calendar.day_index
	for d: int in range(today, today + 2 * ElegidoSchedule.cycle_days(sched) + 1):
		if ElegidoSchedule.visit_kind_at(sched, "ruta3", ElegidoSchedule.cday_of(sched, d)) == "":
			continue
		var vid: String = ElegidoSchedule.visit_id(ElegidoSchedule.cycle_of(sched, d), "ruta3", ElegidoSchedule.cday_of(sched, d))
		if player.mc.is_done(vid):
			continue
		if d == today and player.calendar.slot_id(calendar_cfg()) == &"noche":
			continue
		if d > today:
			debug_set_day(d)
		return ElegidoSchedule.cday_of(sched, d)
	return -1


## Desbloquear funcionario: licencia, solicitud presentada y tramite cumplido.
func debug_unlock_civil_service() -> void:
	set_flag("free_movement")
	set_flag("civil_applied")
	player.counters["civil_start_day"] = player.calendar.day_index


## Opciones de prueba: firma el alquiler de la almazara ya (pone el dinero que falte). false si ya habia contrato.
func debug_sign_rent() -> bool:
	if player.rent != null:
		return false
	var id: StringName = &"almazara"
	var cost: int = RentContract.sign_cost(building(id))
	if player.money < cost:
		player.money = cost
		money_changed.emit(player.money)
	return sign_rent(id)


## Opciones de prueba: abre el gimnasio ya (firma la almazara si falta) con el tipo del inicial (o el primero valido) y un
## equipo valido: el inicial y Pokemon extra de ese tipo. Devuelve el resultado de found_gym ({ok: false, reason} si no pudo).
func debug_open_gym() -> Dictionary:
	if player.gym.open:
		return {"ok": false, "reason": "already_open", "check": {}}
	debug_sign_rent()
	var db: GameData = DataDB.data
	var types: Array[StringName] = GymRules.types(db)
	var type: StringName = types[0]
	if not player.party.is_empty():
		for t: Variant in db.species(player.party[0].species_id).get("types", []):
			if types.has(StringName(t)):
				type = StringName(t)
				break
	var uids: Array[int] = []
	var level: int = player.party[0].level if not player.party.is_empty() else 5
	var need: int = int(db.gym_cfg().get("min_team_size", 2))
	for m: PokemonInstance in player.party:
		if uids.size() < need and GymRules.classify(db, type, m.species_id, [] as Array[StringName]) == &"type":
			uids.append(m.uid)
	var pool: Array[StringName] = McTeamBuilder.candidates(db, [{"types": [String(type)], "max_bst": 450}])
	var i: int = 0
	var rng := RandomNumberGenerator.new()
	while uids.size() < need and i < pool.size():
		var extra: PokemonInstance = PokemonInstance.create(db, pool[i], level, rng)
		i += 1
		add_pokemon(extra)
		uids.append(extra.uid)
	var names: Array[String] = GymRules.name_options(db, type, player.mc.rng_seed, 0)
	return found_gym(type, names[0] if not names.is_empty() else "Gimnasio", uids)


## Opciones de prueba: salta a la manana del proximo dia de visita del Elegido en el gimnasio (abre el gimnasio si falta).
## Devuelve el dia de ciclo al que llega (-1 si no hay en los datos).
func debug_jump_elegido_gym() -> int:
	if not player.gym.open:
		debug_open_gym()
	var sched: Dictionary = DataDB.data.elegidos_schedule()
	var today: int = player.calendar.day_index
	for d: int in range(today, today + 2 * ElegidoSchedule.cycle_days(sched) + 1):
		var cday: int = ElegidoSchedule.cday_of(sched, d)
		if ElegidoSchedule.visit_kind_at(sched, "gym", cday) != "elegido":
			continue
		if player.mc.is_done(ElegidoSchedule.visit_id(ElegidoSchedule.cycle_of(sched, d), "gym", cday)):
			continue
		if d == today and player.calendar.slot_id(calendar_cfg()) == &"noche":
			continue
		if d > today:
			debug_set_day(d)
		return cday
	return -1


func building(id: StringName) -> Dictionary:
	return DataDB.data.buildings().get(String(id), {})


## Firma el alquiler del edificio (fianza + 1a semana). false si falta dinero o ya hay contrato.
func sign_rent(building_id: StringName) -> bool:
	var ok: bool = Economy.sign(player, building_id, building(building_id))
	if ok:
		flag_changed.emit("gym_rented")
		money_changed.emit(player.money)
	return ok


## Meta de ahorro activa para la UI: {id, target, current} o {}.
func active_goal() -> Dictionary:
	return Economy.active_goal(player, DataDB.balance(&"economy"), DataDB.data.buildings())


## "Lunes 3 de Primavera - Tarde".
func date_text() -> String:
	return player.calendar.date_text(calendar_cfg())


## Solicita la oposicion interina: el tramite tarda un dia.
func apply_civil_service() -> void:
	set_flag("civil_applied")
	player.counters["civil_start_day"] = player.calendar.day_index + 1


## {open: bool, reason: String} del turno de funcionario ahora mismo (ver ExamShift.availability).
func shift_availability(shift_id: StringName) -> Dictionary:
	return ExamShift.availability(player, DataDB.data.exam(), calendar_cfg(), shift_id)


## Crea el turno de examen (aspirantes y preguntas sorteados). null si no esta disponible.
func begin_shift(rng: RandomNumberGenerator = null) -> ExamShift:
	var cfg: Dictionary = DataDB.data.exam()
	if not bool(shift_availability(StringName(cfg.get("shift_id", "")))["open"]):
		return null
	shift = ExamShift.start(DataDB.data, cfg, rng if rng != null else RandomNumberGenerator.new(),
		McSimulation.exam_context(player.mc, DataDB.data, player.calendar.day_index))
	return shift


## Cierra el turno: cobra, marca el dia trabajado y consume la franja. Devuelve lo cobrado.
func finish_shift() -> int:
	var pay: int = 0
	if shift != null:
		pay = shift.pay(DataDB.data.exam())
		for a: Dictionary in shift.aspirants:
			if not (a.get("mc_app", {}) as Dictionary).is_empty():
				mc_record(StringName(a["mc_app"]["visit_id"]), bool(a["won"]))
			elif String(a.get("mc_skin", "")) != "":
				McSimulation.mark_exam_skin(player.mc, String(a["mc_skin"]))
		player.add_money(pay, &"exam", String(shift.shift_id))
		money_changed.emit(player.money)
	player.counters["work_done_day"] = player.calendar.day_index
	var cfg: Dictionary = calendar_cfg()
	player.calendar.consume_slot(cfg)
	slot_changed.emit(player.calendar.slot_id(cfg))
	shift = null
	return pay


# ---------------------------------------------------------------- gimnasio

## Registro del gimnasio en el despacho: tipo, nombre y equipo (uids). Devuelve GymEconomy.open_gym.
func found_gym(type: StringName, gym_name: String, uids: Array[int]) -> Dictionary:
	var r: Dictionary = GymEconomy.open_gym(player, DataDB.data, type, gym_name, uids)
	if bool(r["ok"]):
		flag_changed.emit("gym_open")
		gym_changed.emit()
	return r


## {open, reason, text, check}: ver GymEconomy.availability.
func gym_availability() -> Dictionary:
	return GymEconomy.availability(player, DataDB.data, calendar_cfg())


## Abre la jornada de hoy (consume la franja). null si no esta disponible.
func open_gym_day() -> GymDay:
	var d: GymDay = GymEconomy.start_day(player, DataDB.data, calendar_cfg())
	if d == null:
		return null
	gym_day = d
	slot_changed.emit(player.calendar.slot_id(calendar_cfg()))
	gym_day_opened.emit(d)
	return d


## Jornada en curso (la reconstruye desde el save si hace falta); null si no hay.
func current_gym_day() -> GymDay:
	if gym_day == null:
		gym_day = GymDay.rebuild(DataDB.data, player)
	return gym_day


## Cierra la jornada: cobra, reputacion e historial. Devuelve el informe ({} si no habia jornada).
func close_gym_day() -> Dictionary:
	var d: GymDay = current_gym_day()
	if d == null:
		return {}
	var r: Dictionary = GymEconomy.finish_day(player, DataDB.data, d)
	gym_day = null
	money_changed.emit(player.money)
	reputation_changed.emit(player.reputation)
	gym_changed.emit()
	gym_day_closed.emit(r)
	return r


## Parches de mapa de las mejoras compradas (en el orden de upgrades.json) para `map_id` (MapPatch).
func gym_map_patches(map_id: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not player.gym.open:
		return out
	var table: Dictionary = DataDB.data.gym_map_patches(map_id)
	if table.is_empty():
		return out
	var family: String = String(DataDB.data.gym_cfg().get("deco_family", {}).get(String(player.gym.type), ""))
	for row: Dictionary in DataDB.data.gym_upgrades():
		if not player.gym.has_upgrade(StringName(row["id"])):
			continue
		var patch: Dictionary = MapPatch.resolve(table.get(String(row.get("visual", row["id"])), {}), family)
		if not patch.is_empty():
			out.append(patch)
	return out


## Botiquin del local: cura gratis al equipo de aventura y al de gimnasio (que puede estar en la PC).
func heal_gym_free() -> void:
	heal_party_free()
	for m: PokemonInstance in player.gym.leader_team(player):
		m.heal_full()


func buy_gym_upgrade(id: StringName) -> bool:
	var ok: bool = GymEconomy.buy_upgrade(player, DataDB.data, id)
	if ok:
		money_changed.emit(player.money)
		gym_changed.emit()
	return ok


func hire_helper(candidate: Dictionary) -> bool:
	var ok: bool = GymEconomy.hire(player, DataDB.data, candidate)
	if ok:
		money_changed.emit(player.money)
		gym_changed.emit()
	return ok


func fire_helper(i: int) -> bool:
	var ok: bool = GymEconomy.fire(player, i)
	if ok:
		gym_changed.emit()
	return ok


func set_gym_team(uids: Array[int]) -> Dictionary:
	var r: Dictionary = GymEconomy.set_team(player, DataDB.data, uids)
	if bool(r["ok"]):
		gym_changed.emit()
	return r


func change_gym_type(type: StringName) -> bool:
	var ok: bool = GymEconomy.change_type(player, DataDB.data, type)
	if ok:
		money_changed.emit(player.money)
		gym_changed.emit()
	return ok


func to_dict() -> Dictionary:
	return player.to_dict()


func from_dict(d: Dictionary) -> void:
	player = PlayerState.from_dict(d, DataDB.data)
	shift = null
	gym_day = GymDay.rebuild(DataDB.data, player)
	money_changed.emit(player.money)
	party_changed.emit()
	bag_changed.emit()
