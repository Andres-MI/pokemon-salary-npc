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
		_table = DataDB.data.dialogue(&"overworld_es")
	var v: Dictionary = DialogueText.base_vars(GameState.player, DataDB.data)
	v["price"] = PokeCenter.cost(GameState.player.party, DataDB.data.battle_cfg())  # precio del Centro por defecto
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
		"pc":
			SceneRouter.goto(&"pc", {"return_to": &"overworld"})
			return false
		"warp":
			await scene.warp_to(c)
		"hide":
			scene.hide_actor(StringName(c.get("who", "")))
		"battle":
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
