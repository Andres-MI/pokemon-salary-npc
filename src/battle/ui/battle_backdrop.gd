class_name BattleBackdrop
extends RefCounted
## Elige el fondo de combate (terreno de Rojo Fuego). Lógica pura: sin nodos.
## Prioridad: argumento explícito > campo "battle_bg" del mapa > valor por defecto según el mapa.

const DIR := "res://assets/ripped/frlg/battle/"
const IDS: Array[String] = ["grass", "longgrass", "building", "indoor", "cave", "mountain", "pond", "sand", "underwater", "water"]
const DEFAULT_INDOOR := "building"
const DEFAULT_OUTDOOR := "grass"
const DEFAULT_OUTDOOR_WILD := "longgrass"


static func is_valid(id: String) -> bool:
	return IDS.has(id)


## explicit: id pedido por quien lanza el combate; map_bg: campo battle_bg del mapa ("" = sin definir).
static func resolve(explicit: String, map_bg: String, outdoor: bool, is_wild: bool) -> String:
	if is_valid(explicit):
		return explicit
	if is_valid(map_bg):
		return map_bg
	if not outdoor:
		return DEFAULT_INDOOR
	return DEFAULT_OUTDOOR_WILD if is_wild else DEFAULT_OUTDOOR


static func texture_path(id: String) -> String:
	return "%sbg_%s.png" % [DIR, id]
