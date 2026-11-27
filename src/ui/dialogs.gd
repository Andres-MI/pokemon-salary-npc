class_name Dialogs
extends RefCounted
## Dialogos modales esperables con `await`. En auto_mode (tests) responden solos.

static var auto_mode: bool = false


## Devuelve el indice elegido o -1 (volver). En auto_mode: la primera fila habilitada.
static func pick(host: Node, title: String, rows: Array[Dictionary], can_cancel: bool = true) -> int:
	if auto_mode:
		for i: int in rows.size():
			if not bool(rows[i].get("disabled", false)):
				return i
		return -1
	var o := ListOverlay.new()
	o.setup(title, rows, can_cancel)
	o.open(host)
	var idx: int = await o.picked
	o.queue_free()
	return idx


static func confirm(host: Node, text: String, yes_text: String = "Sí", no_text: String = "No", icon: Texture2D = null) -> bool:
	if auto_mode:
		return true
	var o := ConfirmDialog.new()
	o.setup(text, yes_text, no_text, icon)
	o.open(host)
	var ok: bool = await o.answered
	o.queue_free()
	return ok


## Pregunta que movimiento olvidar y aplica Progression.learn_move. Devuelve sus eventos.
static func learn_move(host: Node, p: PokemonInstance, move_id: StringName) -> Array[BattleEvent]:
	var slot: int = -1
	if not auto_mode:
		var o := MoveLearnDialog.new()
		o.setup(p, move_id)
		o.open(host)
		slot = await o.chosen
		o.queue_free()
	return Progression.learn_move(p, move_id, slot, UIKit.db())


## Evolucion con confirmacion (cancelable). true si evoluciono.
static func evolve(host: Node, p: PokemonInstance, to: StringName) -> bool:
	if auto_mode:
		Progression.evolve(p, to, UIKit.db())
		return true
	var o := EvolutionDialog.new()
	o.setup(p, to)
	o.open(host)
	var evolved: bool = await o.finished
	o.queue_free()
	return evolved


## Filas de equipo para ListOverlay. `enabled` recibe (indice, PokemonInstance) -> bool.
static func party_rows(party: Array[PokemonInstance], enabled: Callable) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for i: int in party.size():
		var p: PokemonInstance = party[i]
		var lines: Array[String] = []
		for ln: String in UIKit.party_line(p).split("\n"):
			lines.append(ln)
		rows.append({"lines": lines, "icon": UIKit.texture(UIKit.sprite_path(p.species_id, "front")),
			"disabled": not bool(enabled.call(i, p)) if enabled.is_valid() else false})
	return rows
