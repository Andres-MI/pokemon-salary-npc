class_name CharFrames
extends RefCounted
## SpriteFrames de un personaje del overworld. El formato de la hoja (tamano de fotograma, orden de
## fotogramas por direccion, direcciones en espejo) se lee de data/characters.json: cambiar de pack
## grafico no toca codigo. Los pies quedan en la casilla: el sprite se sube (alto - 16) px (meta "offset").

const TILE := 16
const DEF_PATH := "res://data/characters.json"

static var _cache: Dictionary = {}  # ruta -> SpriteFrames
static var _def: Dictionary = {}


static func definition() -> Dictionary:
	if _def.is_empty():
		var row: Variant = GameData.read_json(DEF_PATH)
		_def = row if row is Dictionary else {}
	return _def


## Ruta del PNG de un personaje por su nombre de hoja (el que usan los mapas y classes.json).
static func sprite_path(sprite_name: String) -> String:
	return String(definition().get("root", "")) + sprite_name + ".png"


## Disposicion de una hoja: {"frame": Vector2i, "count": int, "offset": Vector2}.
static func layout(tex_size: Vector2i, def: Dictionary) -> Dictionary:
	var fs: Array = def.get("frame_size", [16, 32])
	var frame := Vector2i(int(fs[0]), mini(int(fs[1]), tex_size.y))
	return {
		"frame": frame,
		"count": tex_size.x / maxi(frame.x, 1),
		"offset": Vector2(float(TILE - frame.x) / 2.0, float(TILE - frame.y)),
	}


## Rect del fotograma `index` en la hoja.
static func frame_rect(index: int, frame: Vector2i) -> Rect2i:
	return Rect2i(index * frame.x, 0, frame.x, frame.y)


## Fotogramas (indices) de una animacion para la direccion `dir_name` ya resuelta a su origen. Si falta
## alguno en la hoja devuelve solo el quieto (o [0]): el personaje anda sin animar.
static func frames_for(def: Dictionary, dir_name: String, walking: bool, count: int) -> Array[int]:
	var src: String = String(def.get("mirror", {}).get(dir_name, dir_name))
	var idle: int = int(def.get("idle", {}).get(src, 0))
	if idle >= count:
		idle = 0
	var out: Array[int] = [idle]
	if walking:
		var cyc: Array = def.get("walk", {}).get(src, [])
		var ok: bool = not cyc.is_empty()
		for f: Variant in cyc:
			ok = ok and int(f) < count
		if ok:
			out.clear()
			for f: Variant in cyc:
				out.append(int(f))
	return out


static func build(path: String) -> SpriteFrames:
	if _cache.has(path):
		return _cache[path]
	var def: Dictionary = definition()
	var sf := SpriteFrames.new()
	sf.remove_animation(&"default")
	var tex: Texture2D = load(path) as Texture2D
	if tex == null:
		push_error("sprite de personaje no encontrado: %s" % path)
		return sf
	var lay: Dictionary = layout(Vector2i(tex.get_size()), def)
	var frame: Vector2i = lay["frame"]
	var fps: float = float(def.get("fps", 8))
	var mirror: Dictionary = def.get("mirror", {})
	var img: Image = tex.get_image() if not mirror.is_empty() else null
	for dn: String in Dir.NAMES:
		var flip: bool = mirror.has(dn)
		sf.add_animation("idle_" + dn)
		sf.set_animation_loop("idle_" + dn, false)
		for f: int in frames_for(def, dn, false, int(lay["count"])):
			sf.add_frame("idle_" + dn, _frame_tex(tex, img, f, frame, flip))
		sf.add_animation("walk_" + dn)
		sf.set_animation_speed("walk_" + dn, fps)
		sf.set_animation_loop("walk_" + dn, true)
		for f: int in frames_for(def, dn, true, int(lay["count"])):
			sf.add_frame("walk_" + dn, _frame_tex(tex, img, f, frame, flip))
	sf.set_meta("offset", lay["offset"])
	_cache[path] = sf
	return sf


static func _frame_tex(tex: Texture2D, img: Image, index: int, frame: Vector2i, flip: bool) -> Texture2D:
	var rect: Rect2i = frame_rect(index, frame)
	if flip and img != null:
		var part: Image = img.get_region(rect)
		part.flip_x()
		return ImageTexture.create_from_image(part)
	var at := AtlasTexture.new()
	at.atlas = tex
	at.region = Rect2(rect)
	return at
