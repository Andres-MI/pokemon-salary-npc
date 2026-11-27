class_name TilesetFactory
extends RefCounted
## TileSet creado por codigo: un TileSetAtlasSource por PNG de la leyenda (tiles de 16 px).
## Solo se crean los tiles que la leyenda usa (incluidas las casillas de los sellos). Cacheado por sesion.

const TS_ROOT := "res://assets/third_party/ninja_adventure/tilesets/"
const TILE := 16

static var _cache: TileSet = null
static var _source_ids: Dictionary = {}  # clave de tileset (String) -> source id


static func get_tileset(legend: Dictionary) -> TileSet:
	if _cache != null:
		return _cache
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE, TILE)
	var sources: Dictionary = legend.get("tilesets", {})
	for key: String in sources:
		var tex: Texture2D = load(TS_ROOT + String(sources[key])) as Texture2D
		if tex == null:
			push_error("tileset no encontrado: %s" % sources[key])
			continue
		var src := TileSetAtlasSource.new()
		src.texture = tex
		src.texture_region_size = Vector2i(TILE, TILE)
		_source_ids[key] = ts.add_source(src)
	for c: String in legend.get("chars", {}):
		var e: Dictionary = legend["chars"][c]
		_create_tiles(ts, e)
		if e.has("under"):
			_create_tiles(ts, legend["chars"].get(String(e["under"]), {}))
	_cache = ts
	return ts


static func _create_tiles(ts: TileSet, e: Dictionary) -> void:
	if not e.has("ts") or not _source_ids.has(String(e["ts"])):
		return
	var src := ts.get_source(_source_ids[String(e["ts"])]) as TileSetAtlasSource
	var a: Array = e["atlas"]
	var sz: Array = e.get("size", [1, 1])
	for dy: int in int(sz[1]):
		for dx: int in int(sz[0]):
			var coords := Vector2i(int(a[0]) + dx, int(a[1]) + dy)
			if src.has_tile(coords):
				continue
			var region_end: Vector2i = (coords + Vector2i.ONE) * TILE
			var tex_size: Vector2i = src.texture.get_size()
			if region_end.x > tex_size.x or region_end.y > tex_size.y:
				push_error("atlas fuera del PNG: %s %s" % [e["ts"], str(coords)])
				continue
			src.create_tile(coords)


static func source_id(ts_key: String) -> int:
	return int(_source_ids.get(ts_key, -1))


static func clear_cache() -> void:
	_cache = null
	_source_ids.clear()
