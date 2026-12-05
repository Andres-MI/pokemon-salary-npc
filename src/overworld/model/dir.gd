class_name Dir
extends RefCounted
## Direcciones de 4 vias (puro). El orden coincide con las columnas de los spritesheets de personaje.

enum D { DOWN, UP, LEFT, RIGHT }

const NAMES: Array[String] = ["down", "up", "left", "right"]


static func vec(d: D) -> Vector2i:
	match d:
		D.UP:
			return Vector2i(0, -1)
		D.LEFT:
			return Vector2i(-1, 0)
		D.RIGHT:
			return Vector2i(1, 0)
	return Vector2i(0, 1)


static func from_name(s: String) -> D:
	var i: int = NAMES.find(s.to_lower())
	return (i as D) if i >= 0 else D.DOWN


## Acepta nombre ("left") o el entero del enum.
static func from_variant(v: Variant) -> D:
	if v is String or v is StringName:
		return from_name(String(v))
	var i: int = int(v)
	return (i as D) if i >= 0 and i < NAMES.size() else D.DOWN


static func name_of(d: D) -> String:
	return NAMES[d]


static func opposite(d: D) -> D:
	match d:
		D.UP:
			return D.DOWN
		D.LEFT:
			return D.RIGHT
		D.RIGHT:
			return D.LEFT
	return D.UP


## Direccion de un vector de un paso; null-like: devuelve `fallback` si no es unitario.
static func from_vec(v: Vector2i, fallback: D = D.DOWN) -> D:
	for i: int in 4:
		if vec(i as D) == v:
			return i as D
	return fallback


## Letra de camino para Actor.walk_path / script `move`: D U L R.
static func letter(d: D) -> String:
	match d:
		D.UP:
			return "U"
		D.LEFT:
			return "L"
		D.RIGHT:
			return "R"
	return "D"


static func from_letter(ch: String) -> D:
	match ch.to_upper():
		"U":
			return D.UP
		"L":
			return D.LEFT
		"R":
			return D.RIGHT
	return D.DOWN
