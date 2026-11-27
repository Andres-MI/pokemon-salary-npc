class_name MapBuilder
extends RefCounted
## Construye en runtime las TileMapLayer de un MapData: "ground" (suelo), "deco" (matas y flores sobre
## el suelo) y "over" (arboles, casas, muros). Todas quedan por debajo de los actores.


static func build(map: MapData, legend: Dictionary, parent: Node2D) -> void:
	var ts: TileSet = TilesetFactory.get_tileset(legend)
	var chars: Dictionary = legend.get("chars", {})
	var layers: Dictionary = {}
	for ln: StringName in [&"ground", &"deco", &"over"]:
		var l := TileMapLayer.new()
		l.name = String(ln)
		l.tile_set = ts
		l.collision_enabled = false
		l.navigation_enabled = false
		parent.add_child(l)
		layers[ln] = l
	for y: int in map.size.y:
		for x: int in map.size.x:
			var cell := Vector2i(x, y)
			var gc: String = map.char_at(&"ground", cell)
			var ge: Dictionary = chars.get(gc, {})
			if ge.has("under"):
				_paint(layers[&"ground"], cell, chars.get(String(ge["under"]), {}))
				_paint(layers[&"deco"], cell, ge)
			else:
				_paint(layers[&"ground"], cell, ge)
			for ln: StringName in map.layer_names():
				if ln == &"ground":
					continue
				var e: Dictionary = map.tile_at(ln, cell)
				_paint(layers[&"over"] if ln == &"over" else layers[&"deco"], cell, e)


static func _paint(layer: TileMapLayer, cell: Vector2i, e: Dictionary) -> void:
	if not LegendEntry.paints(e):
		return
	var sid: int = TilesetFactory.source_id(String(e["ts"]))
	if sid < 0:
		return
	var sz: Vector2i = LegendEntry.size_of(e)
	for dy: int in sz.y:
		for dx: int in sz.x:
			var a: Vector2i = LegendEntry.atlas_at(e, dx, dy)
			if a.x >= 0:
				layer.set_cell(cell + Vector2i(dx, dy), sid, a)
