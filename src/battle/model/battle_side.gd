class_name BattleSide
extends RefCounted
## Un bando del combate: equipo (referencias a PokemonInstance), activo, etapas y volatiles.

const STAGE_KEYS: Array[String] = ["atk", "def", "spa", "spd", "spe", "acc", "eva"]

var party: Array[PokemonInstance] = []
var active: int = 0
var stages: Dictionary = {}
var volatiles: Dictionary = {}  # confusion: turnos restantes, flinch: true
var bag: Dictionary = {}  # item_id -> cantidad (referencia a la mochila del jugador)
var participants: Dictionary = {}  # indices del equipo que participaron contra el activo rival
var flee_attempts: int = 0
var acted: bool = false  # ha actuado este turno
var pending_switch: bool = false
var faint_done: bool = false  # desmayo del activo ya procesado
var trainer_name: String = ""


func _init() -> void:
	reset_battle_state()


func mon() -> PokemonInstance:
	return party[active]


func reset_battle_state() -> void:
	stages = {}
	for k: String in STAGE_KEYS:
		stages[k] = 0
	volatiles = {}


func alive_count() -> int:
	var n: int = 0
	for p: PokemonInstance in party:
		if not p.is_fainted():
			n += 1
	return n


func has_reserve() -> bool:
	for i: int in party.size():
		if i != active and not party[i].is_fainted():
			return true
	return false


func first_alive() -> int:
	for i: int in party.size():
		if not party[i].is_fainted():
			return i
	return -1
