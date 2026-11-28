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
		"battle":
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
