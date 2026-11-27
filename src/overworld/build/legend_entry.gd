class_name LegendEntry
extends RefCounted
## Helpers puros sobre una entrada de la leyenda de mapas (data/maps/legend.json).
## Una entrada pinta una hoja ("ts") de una de tres formas:
##   "atlas": [col, fila] (+ "size": [w, h] opcional)  casillas contiguas de la hoja
##   "tile": N                                          metatile N de la hoja (hojas de 16 por fila)
##   "tiles": [[N, ...], ...]                           sello de metatiles arbitrarios (-1 = hueco)

const SHEET_COLS := 16


static func from_index(n: int) -> Vector2i:
	return Vector2i(n % SHEET_COLS, n / SHEET_COLS)


## True si la entrada dibuja algo (tiene hoja y casillas).
static func paints(e: Dictionary) -> bool:
	return e.has("ts") and (e.has("atlas") or e.has("tile") or e.has("tiles"))


## Tamano del sello en casillas.
static func size_of(e: Dictionary) -> Vector2i:
	if e.has("tiles"):
		var rows: Array = e["tiles"]
		if rows.is_empty():
			return Vector2i.ONE
		return Vector2i((rows[0] as Array).size(), rows.size())
	var sz: Array = e.get("size", [1, 1])
	return Vector2i(int(sz[0]), int(sz[1]))


## Casilla de la hoja que va en el desplazamiento (dx, dy) del sello; (-1, -1) = hueco.
static func atlas_at(e: Dictionary, dx: int, dy: int) -> Vector2i:
	if e.has("tiles"):
		var n: int = int((e["tiles"][dy] as Array)[dx])
		return from_index(n) if n >= 0 else Vector2i(-1, -1)
	if e.has("tile"):
		return from_index(int(e["tile"]))
	var a: Array = e["atlas"]
	return Vector2i(int(a[0]) + dx, int(a[1]) + dy)
