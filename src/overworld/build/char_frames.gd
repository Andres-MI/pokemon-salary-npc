class_name CharFrames
extends RefCounted
## SpriteFrames de un personaje Ninja Adventure (PNG 64x112 = 4 columnas x 7 filas de 16x16).
## Columnas = direccion (0 abajo, 1 arriba, 2 izquierda, 3 derecha); filas 0-3 = fotogramas de andar.

const FRAME := 16
const WALK_FRAMES := 4
const FPS := 8.0

static var _cache: Dictionary = {}  # ruta -> SpriteFrames


## Rect del fotograma `frame` (fila) de la direccion `dir` (columna) en el PNG.
static func frame_rect(dir: Dir.D, frame: int) -> Rect2i:
	return Rect2i(int(dir) * FRAME, frame * FRAME, FRAME, FRAME)


static func build(path: String) -> SpriteFrames:
	if _cache.has(path):
		return _cache[path]
	var sf := SpriteFrames.new()
	sf.remove_animation(&"default")
	var tex: Texture2D = load(path) as Texture2D
	for i: int in 4:
		var d: Dir.D = i as Dir.D
		var dn: String = Dir.name_of(d)
		sf.add_animation("idle_" + dn)
		sf.set_animation_loop("idle_" + dn, false)
		sf.add_frame("idle_" + dn, _frame_tex(tex, d, 0))
		sf.add_animation("walk_" + dn)
		sf.set_animation_speed("walk_" + dn, FPS)
		sf.set_animation_loop("walk_" + dn, true)
		for f: int in WALK_FRAMES:
			sf.add_frame("walk_" + dn, _frame_tex(tex, d, f))
	_cache[path] = sf
	return sf


static func _frame_tex(tex: Texture2D, d: Dir.D, frame: int) -> Texture2D:
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = Rect2(frame_rect(d, frame))
	return at
