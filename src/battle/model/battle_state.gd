class_name BattleState
extends RefCounted
## Estado de un combate singles. sides[0] = jugador, sides[1] = rival.

enum Outcome { NONE, WIN, LOSE, RUN, CAPTURED }

const PLAYER := 0
const ENEMY := 1

var sides: Array[BattleSide] = []
var is_wild: bool = true
var turn: int = 0
var outcome: Outcome = Outcome.NONE
var captured: PokemonInstance = null
var leveled_up: Array[PokemonInstance] = []  # candidatos a evolucion tras el combate
var trainer_id: StringName = &""
var prize_money: int = 0
var fine_pct: int = 0
var mc_app: StringName = &""  # visit_id si es un combate contra Elegido/MC
var gym_n: int = -1  # >= 0: combate manual de la jornada del gimnasio (indice en GymDay.leader_queue): sin premio ni multa
var rental: bool = false  # combate de alquiler (turno de funcionario): sin exp, sin dinero, sin capturas


func _init() -> void:
	sides = [BattleSide.new(), BattleSide.new()]


func side(i: int) -> BattleSide:
	return sides[i]
