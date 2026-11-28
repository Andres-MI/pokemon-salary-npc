class_name CutsceneRunner
extends Node
## Ejecuta los comandos de un script de mapa que necesitan nodos (dialogo, andar, combate, tienda...).
## set_flag / if_flag / goto / label / if_won / if_lost los resuelve CutsceneQueue (puro).
## `await run(cmds, start, meta)`; `meta` = {"script": nombre, ...} para reanudar tras un combate.

signal finished()

var scene: OverworldScene
var running: bool = false
var left_scene: bool = false  # la cutscene termino cambiando de escena (combate, PC)
var queue: CutsceneQueue
var vars: Dictionary = {}  # variables extra de dialogo: item, price, pokemon
var _table: Dictionary = {}


func pages(id: String) -> PackedStringArray:
	if _table.is_empty():
		_table = DataDB.data.world_text()
	var v: Dictionary = DialogueText.base_vars(GameState.player, DataDB.data)
	v.merge(GameState.player.calendar.text_vars(GameState.calendar_cfg()), true)
	v["debt"] = GameState.player.rent.debt if GameState.player.rent != null else 0
	if GameState.shift != null:
		v["name"] = _aspirant_name(0)
	v["price"] = PokeCenter.cost(GameState.player.party, DataDB.data.battle_cfg())  # precio del Centro por defecto
	v.merge(GymScript.vars_for(DataDB.data, GameState.player), true)
	if GameState.world.last_battle.has("enemy_level"):
		v["level"] = int(GameState.world.last_battle["enemy_level"])  # nivel real del rival (gag del nivel inflado)
	v.merge(vars, true)
	return DialogueText.resolve(_table, id, v)


func run(cmds: Array, start: int = 0, meta: Dictionary = {}) -> void:
	running = true
	left_scene = false
	vars = (meta.get("vars", {}) as Dictionary).duplicate()
	queue = CutsceneQueue.new(cmds, GameState.world, start, GameState.player, GameState.calendar_cfg())
	var c: Dictionary = queue.next()
	while not c.is_empty():
		if not await _exec(c, meta):
			running = false  # cambio de escena (combate, PC): no se reanuda aqui
			left_scene = true
			return
		c = queue.next()
	for e: String in queue.errors:
		push_error("cutscene: %s" % e)
	running = false
	finished.emit()


## false = abandonar la cutscene (se cambia de escena).
func _exec(c: Dictionary, meta: Dictionary) -> bool:
	var w: WorldState = GameState.world
	match String(c.get("cmd", "")):
		"say":
			var who: String = String(c.get("who", ""))
			if who != "" and who != "player":
				scene.face_towards_player(StringName(who))
			await scene.dialogue.say_pages(pages(String(c.get("text", ""))))
		"ask":
			var yes: bool = await scene.dialogue.say_pages(pages(String(c.get("text", ""))))
			queue.jump(String(c.get("yes", "")) if yes else String(c.get("no", "")))
		"move":
			await scene.walk_actor(StringName(c.get("who", "player")), String(c.get("path", "")))
		"face":
			scene.face_actor(StringName(c.get("who", "player")), Dir.from_variant(c.get("dir", "down")))
		"wait":
			await get_tree().create_timer(float(c.get("s", 0.5))).timeout
		"alert":
			await scene.show_alert(StringName(c.get("who", "")))
		"approach":
			var a: Actor = scene.actor_of(StringName(c.get("who", "")))
			if a != null:
				await scene.walk_actor(a.actor_id, Dir.letter(a.facing).repeat(int(c.get("steps", 0))))
		"give_item":
			GameState.add_item(StringName(c.get("item", "")), int(c.get("qty", 1)))
		"money":
			GameState.add_money(int(c.get("delta", 0)), &"script")
		"reputation":
			GameState.add_reputation(int(c.get("delta", 0)))
		"start_kit":
			GameState.player.grant_start_kit(DataDB.data)
			GameState.money_changed.emit(GameState.player.money)
			GameState.bag_changed.emit()
		"heal":
			await _heal()
		"shop":
			await scene.open_shop(StringName(c.get("shop", "")))
		"rent_info":
			_rent_vars(StringName(c.get("contract", "")))
		"rent":
			GameState.sign_rent(StringName(c.get("contract", "")))
			_rent_vars(StringName(c.get("contract", "")))
		"sleep":
			await _sleep(bool(c.get("forced", false)))
		"civil_apply":
			GameState.apply_civil_service()
		"shift_cancel":
			GameState.shift = null
		"exam_quiz":
			await _exam_quiz(int(c.get("n", 0)))
		"rental_battle":
			if GameState.shift == null:
				return true  # turno perdido al recargar: se salta
			w.pending = {"map": String(scene.map.id), "script": String(meta.get("script", "")), "index": queue.index,
				"steps": 0, "alert": false, "cmd": {}}
			w.cell = scene.player.cell
			w.facing = scene.player.facing
			if scene.navigate_on_encounter:
				SceneRouter.goto(&"battle", {"mode": "rental", "n": int(c.get("n", 0)), "return_to": &"overworld"})
			return false
		"exam_pay":
			await _exam_pay()
		"mc_say":
			await _mc_say(String(c.get("kind", "news")))
		"mc_board":
			await scene.open_mc_board()
		"pc":
			SceneRouter.goto(&"pc", {"return_to": &"overworld"})
			return false
		"warp":
			await scene.warp_to(c)
		"hide":
			scene.hide_actor(StringName(c.get("who", "")))
		"gym_found":
			var founded: bool = await scene.open_gym_found()
			queue.jump(String(c.get("done", "")) if founded else String(c.get("cancel", "")))
		"gym_menu":
			var res: Dictionary = await scene.open_gym_menu()
			await _gym_after_menu(res)
			queue.jump(String(c.get("open", "")) if bool(res.get("open", false)) else String(c.get("close", "")))
		"gym_open":
			await _gym_open(c, meta)
		"gym_vars":
			_gym_vars(c)
		"gym_sim_summary":
			await scene.open_gym_summary(GameState.current_gym_day())
		"gym_show":
			await scene.gym_show(int(c.get("n", 0)), bool(c.get("instant", false)))
			_gym_challenger_vars(int(c.get("n", 0)))
		"gym_leave":
			await scene.gym_leave()
		"gym_close":
			await _gym_close()
		"battle":
			if String(c.get("kind", "")) == "gym":
				w.pending = {"map": String(scene.map.id), "script": String(meta.get("script", "")), "index": queue.index,
					"steps": 0, "alert": false, "cmd": c}
				w.cell = scene.player.cell
				w.facing = scene.player.facing
				scene.start_gym_battle(int(c.get("n", 0)))
				return false
			if String(c.get("kind", "")) == "mc":
				w.pending = {"map": String(scene.map.id), "script": String(meta.get("script", "")), "index": queue.index,
					"steps": int(meta.get("steps", 0)), "alert": bool(meta.get("alert", true)), "cmd": c}
				w.cell = scene.player.cell
				w.facing = scene.player.facing
				scene.start_mc_battle(StringName(c.get("visit", "")))
				return false
			w.pending = {"map": String(scene.map.id), "script": String(meta.get("script", "")), "index": queue.index,
				"steps": int(meta.get("steps", 0)), "alert": bool(meta.get("alert", true)), "cmd": c}
			w.cell = scene.player.cell
			w.facing = scene.player.facing
			scene.start_trainer_battle(StringName(c.get("trainer", "")))
			return false
		_:
			push_warning("comando de cutscene desconocido: %s" % str(c))
	return true


## Cura de pago (regla de fase 1): sin dinero cura igual y deja 0. Fija el punto de regreso del Centro.
func _heal() -> void:
	var price: int = PokeCenter.cost(GameState.player.party, DataDB.data.battle_cfg())
	vars["price"] = price
	var broke: bool = GameState.player.money < price
	await scene.dialogue.say_pages(pages("dlg_enfermera_sin_dinero" if broke else "dlg_enfermera_curando"))
	GameState.visit_center()
	scene.set_respawn_here()


## Variables del alquiler para el casero: price (fianza + 1a semana), amount (semanal), missing.
func _rent_vars(contract: StringName) -> void:
	var row: Dictionary = GameState.building(contract)
	var price: int = RentContract.sign_cost(row)
	vars["price"] = price
	vars["amount"] = int(row.get("weekly_rent", 0))
	vars["missing"] = maxi(0, price - GameState.player.money)


func _aspirant_name(n: int) -> String:
	if GameState.shift != null and n < GameState.shift.aspirants.size() and String(GameState.shift.aspirants[n].get("name", "")) != "":
		return String(GameState.shift.aspirants[n]["name"])  # Elegido/MC de la agenda: su nombre
	var names: Array = DataDB.data.dialogue(StringName(DataDB.data.exam().get("names_table", "exam_es"))).get("aspirant_names", [])
	return ExamTexts.aspirant_name(names, GameState.player.calendar.day_index, n)


## Dormir (cama o sueno forzado): fundido + resumen del dia + textos de despertar y de alquiler.
func _sleep(forced: bool) -> void:
	var summary: Dictionary = await scene.do_sleep()
	await scene.dialogue.say_pages(pages("dlg_sueno_forzado" if forced else "dlg_dormir"))
	for e: Dictionary in summary.get("rent", []):
		if bool(e.get("paid", true)):
			vars["amount"] = int(e.get("amount", 0))
			await scene.dialogue.say_pages(pages("dlg_alquiler_cobrado"))
		else:
			await scene.dialogue.say_pages(pages("dlg_alquiler_impago"))


## Examen del aspirante n: pantalla de preguntas y veredicto (aprobado indebido / reclamacion).
func _exam_quiz(n: int) -> void:
	var shift: ExamShift = GameState.shift
	if shift == null or n >= shift.aspirant_count():
		return
	var cfg_exam: Dictionary = DataDB.data.exam()
	var texts: Dictionary = cfg_exam.get("texts", {})
	var a: Dictionary = shift.aspirants[n]
	var aname: String = _aspirant_name(n)
	vars["name"] = aname
	var is_mc: bool = a.has("mc_app")
	var sprite: String = String(a["sprite"]) if is_mc or not bool(a["elegido"]) else String(cfg_exam.get("elegido", {}).get("sprite", a["sprite"]))
	scene.show_aspirant(sprite)
	if is_mc:  # el Elegido de la agenda se cuela: linea descriptiva con su nombre
		vars.merge(McScript.vars_for(a["mc_app"], DataDB.data), true)
		await scene.dialogue.say_pages(pages("dlg_mc_ayto_elegido"))
	elif a.has("mc_skin"):
		await scene.dialogue.say_pages(pages("dlg_mc_ayto_mc"))
	elif bool(a["elegido"]):
		await scene.dialogue.say_pages(pages(String(texts.get("elegido", ""))))
	var verdicts: Array[bool] = await scene.open_exam_quiz(shift, n, aname)
	var r: Dictionary = shift.record_quiz(n, verdicts, cfg_exam)
	var names_table: Dictionary = DataDB.data.dialogue(StringName(cfg_exam.get("names_table", "exam_es")))
	vars.merge(ExamTexts.result_vars(aname, r, shift.questions(n).size(), names_table), true)
	await scene.dialogue.say_pages(pages(String(texts.get("result", ""))))
	if bool(r["wrong_pass"]):
		vars["amount"] = int(cfg_exam.get("pay", {}).get("wrong_pass_penalty", 0))
		await scene.dialogue.say_pages(pages(String(texts.get("wrong_pass", ""))))
	elif not bool(r["declared_pass"]) and bool(r["real_pass"]):
		await scene.dialogue.say_pages(pages(String(texts.get("claim", ""))))


## Recibo del turno: pantalla con desglose, cobro y consumo de la franja.
func _exam_pay() -> void:
	var shift: ExamShift = GameState.shift
	if shift == null:
		return
	var b: Dictionary = shift.breakdown(DataDB.data.exam())
	scene.clear_aspirant()
	await scene.open_receipt(b)
	GameState.finish_shift()
	vars.merge(ExamTexts.receipt_vars(b), true)


## Noticia, rumor o comentario de la madre sobre el Elegido de hoy (variante por semilla y dia).
func _mc_say(kind: String) -> void:
	var info: Dictionary = GameState.mc_info()
	var key: StringName = &"dlg_madre_elegido"
	if kind == "news":
		key = McNews.news_key(info["phase"], int(info["medals"]))
	elif kind == "rumor":
		key = McNews.rumor_key(info["phase"], int(info["medals"]))
	var id: StringName = McNews.pick(DataDB.data.world_text(), key, GameState.player.mc.rng_seed, GameState.player.calendar.day_index)
	vars.merge(McNews.vars_for(info, DataDB.data), true)
	var out: PackedStringArray = pages(String(id))
	if not out.is_empty():
		out[0] = McNews.capitalize(out[0])
	await scene.dialogue.say_pages(out)


# ---------------------------------------------------------------- gimnasio

## Tras el menu de gestion: dialogos de lo comprado (con gag de palomas), contratado y despedido, y recarga del mapa si cambio.
func _gym_after_menu(res: Dictionary) -> void:
	var db: GameData = DataDB.data
	for h: Dictionary in res.get("hired", []):
		vars["name"] = String(h.get("name", ""))
		vars["wage"] = int(h.get("wage", 0))
		var id: String = "dlg_ayudante_contratar_" + String(h.get("profile", ""))
		await scene.dialogue.say_pages(pages(id if db.world_text().has(id) else "dlg_ayudante_contratar"))
	for h: Dictionary in res.get("fired", []):
		vars["name"] = String(h.get("name", ""))
		await scene.dialogue.say_pages(pages("dlg_ayudante_despedir"))
	var bought: Array = res.get("purchased", [])
	if not bought.is_empty() or bool(res.get("map_changed", false)):
		await scene.reload_map()
	for id: Variant in bought:
		var row: Dictionary = db.gym_upgrade(StringName(id))
		vars["amount"] = db.gym_cfg().get("fee", 0)
		if String(id) == "palomas":  # las palomas se defienden con abogado
			await scene.dialogue.say_pages(pages("dlg_palomas_echar"))
			await scene.dialogue.say_pages(pages("dlg_palomas_adios"))
		else:
			vars["amount"] = GameState.player.gym.fee(db)
			await scene.dialogue.say_pages(pages(String(row.get("dlg", ""))))
	if res.get("type_changed", false):
		await scene.reload_map()


## Abre la jornada: te coloca en tu puesto, pasa a la sala de espera y sustituye el resto del script por la jornada real.
func _gym_open(c: Dictionary, meta: Dictionary) -> void:
	var avail: Dictionary = GameState.gym_availability()
	if not bool(avail["open"]):
		vars["amount"] = GameState.player.rent.debt if GameState.player.rent != null else 0
		await scene.dialogue.say_pages(pages(String(avail.get("text", ""))))
		queue.jump(String(c.get("fail", "")))
		return
	var d: GymDay = GameState.open_gym_day()
	if d == null:
		queue.jump(String(c.get("fail", "")))
		return
	vars["count"] = d.arrivals.size()
	scene.gym_show_all = true
	var at: Vector2i = scene.map.spot("leader")
	await scene.warp_to({"to": String(scene.map.id), "to_at": [at.x, at.y], "facing": "down"})
	meta["script"] = GymScript.DAY
	queue.cmds = GymScript.day(DataDB.data, GameState.player, d)
	queue.index = 0


func _gym_vars(c: Dictionary) -> void:
	var p: PlayerState = GameState.player
	if c.has("fled"):  # retador que se fue por las goteras
		var d: GymDay = GameState.current_gym_day()
		if d != null and int(c["fled"]) < d.fled.size():
			vars["challenger"] = String(d.fled[int(c["fled"])].get("name", ""))
		return
	var i: int = int(c.get("helper", 0))
	if i < 0 or i >= p.gym.helpers.size():
		return
	var h: Dictionary = p.gym.helpers[i]
	var info: Dictionary = ChallengerGenerator.helper_info(DataDB.data, h)
	vars["helper"] = String(info["name"])
	vars["name"] = String(info["name"])
	vars["amount"] = int(h.get("wage_unpaid", 0))


func _gym_challenger_vars(n: int) -> void:
	var d: GymDay = GameState.current_gym_day()
	if d == null or n < 0 or n >= d.leader_queue.size():
		return
	var e: Dictionary = d.leader_queue[n]
	vars["challenger"] = String(e.get("name", ""))
	vars["name"] = String(e.get("name", ""))
	vars["m"] = int(e.get("medals", 0))
	var hi: int = GymScript.helper_of(d, e)  # ayudante al que gano (si lo hubo)
	if hi >= 0 and hi < GameState.player.gym.helpers.size():
		vars["helper"] = String(ChallengerGenerator.helper_info(DataDB.data, GameState.player.gym.helpers[hi])["name"])


## Cierra la jornada: informe en pantalla, botiquin gratis y despedida.
func _gym_close() -> void:
	var report: Dictionary = GameState.close_gym_day()
	GameState.heal_gym_free()
	scene.gym_clear_actors()
	if report.is_empty():
		return
	vars["total"] = int(report["income"])
	await scene.open_gym_report(report)
	await scene.dialogue.say_pages(pages("dlg_jornada_fin"))
	if int(report.get("sponsor", 0)) > 0:
		vars["amount"] = int(report["sponsor"])
		vars["rep"] = GameState.player.reputation
		await scene.dialogue.say_pages(pages("dlg_gym_patrocinio"))
	await scene.dialogue.say_pages(pages("dlg_gym_botiquin"))
