class_name OverworldRules
extends RefCounted
## Reglas puras del overworld que no dependen de nodos: consecuencias de un combate
## (reputacion, derrotado) y adonde se vuelve tras perder.


## Aplica el resultado de un combate de un comando `battle` {id, kind} y devuelve el cambio de reputacion.
## kind "trainer" (defecto): ganar = flag defeated:<id> y +rep una sola vez.
## kind "elegido": ganar = +rep y flag elegido_beaten; perder = +rep menor (una vez). En ambos casos elegido_met.
## kind "mc" (Elegido/MC de la agenda, fase 4): sin flag de derrotado ni reputacion aqui (la visita y la reputacion
## las lleva McSimulation.record_visit al acabar el combate); solo deja `elegido_met` como "ya lo conoces".
## Perder contra un entrenador NO lo marca derrotado.
static func apply_battle_result(player: PlayerState, cmd: Dictionary, won: bool, cfg: Dictionary) -> int:
	var w: WorldState = player.world
	var id: String = String(cmd.get("id", cmd.get("trainer", "")))
	var kind: String = String(cmd.get("kind", "trainer"))
	var reps: Dictionary = cfg.get("reputation", {})
	var delta: int = 0
	if kind == "mc":
		w.set_flag("elegido_met")
		return 0
	if won:
		var flag: String = WorldState.defeated_flag(id)
		if not w.has_flag(flag):
			w.set_flag(flag)
			delta = int(reps.get(kind, 0))
		if kind == "elegido":
			w.set_flag("elegido_beaten")
	elif kind == "elegido":
		if not w.has_flag("elegido_loss_rep"):
			w.set_flag("elegido_loss_rep")
			delta = int(reps.get("elegido_loss", 0))
	if kind == "elegido":
		w.set_flag("elegido_met")
	if delta != 0:
		player.reputation = maxi(0, player.reputation + delta)
	return delta


## Donde despiertas tras perder: ultimo Centro visitado o el inicio. {"map": StringName, "cell": Vector2i}.
static func respawn_target(world: WorldState, cfg: Dictionary) -> Dictionary:
	var st: Dictionary = world.respawn if not world.respawn.is_empty() else cfg.get("start", {})
	var c: Array = st.get("cell", [0, 0])
	return {"map": StringName(st.get("map", "")), "cell": Vector2i(int(c[0]), int(c[1]))}


## Premio de un entrenador de nivel fijo: prize_per_level * floor(media de niveles).
static func prize(prize_per_level: int, levels: Array[int]) -> int:
	if levels.is_empty():
		return 0
	var sum: int = 0
	for lv: int in levels:
		sum += lv
	return prize_per_level * (sum / levels.size())


## Multa de una derrota: pct% del dinero (entero), nunca mayor que el dinero.
static func fine(money: int, pct: int) -> int:
	return clampi(money * pct / 100, 0, maxi(0, money))
