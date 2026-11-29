class_name MapPatch
extends RefCounted
## Parches de mapa (estatico, puro): cambian casillas, carteles y NPC de un mapa ya cargado como diccionario, antes de
## MapData.parse. Los usan las mejoras del gimnasio (data/gym/map_patches.json). El orden de los parches manda (el ultimo gana).
## Parche = {
##   layers: {capa: {at: [x, y], rows: ["_x_", ...]}  o  [rect, ...]}   "_" = conservar la casilla, "." = vaciar
##   signs_remove: [[x, y]], signs_add: [{at, text|script}], npcs_add: [{id, sprite, at, ...}], battle_bg: "id"
## }
## `by_family` (decoracion): un parche por familia; se elige con resolve().

const KEEP := "_"


## Parche aplicable de una entrada de map_patches.json: elige `by_family[family]` si lo hay. {} si no existe.
static func resolve(entry: Dictionary, family: String) -> Dictionary:
	if entry.has("by_family"):
		return (entry["by_family"] as Dictionary).get(family, {})
	return entry


## Copia profunda de `map_dict` con los parches aplicados en orden.
static func apply(map_dict: Dictionary, patches: Array[Dictionary]) -> Dictionary:
	var d: Dictionary = map_dict.duplicate(true)
	for p: Dictionary in patches:
		_apply_layers(d, p.get("layers", {}))
		for c: Variant in p.get("signs_remove", []):
			_remove_sign(d, c)
		for s: Variant in p.get("signs_add", []):
			_list(d, "signs").append((s as Dictionary).duplicate(true))
		for n: Variant in p.get("npcs_add", []):
			_list(d, "npcs").append((n as Dictionary).duplicate(true))
		if p.has("battle_bg"):
			d["battle_bg"] = String(p["battle_bg"])
	return d


static func _list(d: Dictionary, key: String) -> Array:
	if not d.has(key):
		d[key] = []
	return d[key]


static func _apply_layers(d: Dictionary, layers: Dictionary) -> void:
	var all: Dictionary = d.get("layers", {})
	var ground: Array = all.get("ground", [])
	if ground.is_empty():
		return
	var w: int = String(ground[0]).length()
	var h: int = ground.size()
	for name: Variant in layers:
		var ln: String = String(name)
		if not all.has(ln):  # capa nueva: vacia
			var blank: Array = []
			for _y: int in h:
				blank.append(".".repeat(w))
			all[ln] = blank
		var rects: Variant = layers[name]
		if rects is Dictionary:
			rects = [rects]
		for r: Variant in rects:
			_paint(all[ln], r as Dictionary)
	d["layers"] = all


static func _paint(rows: Array, rect: Dictionary) -> void:
	var at: Array = rect.get("at", [0, 0])
	var src: Array = rect.get("rows", [])
	for j: int in src.size():
		var y: int = int(at[1]) + j
		if y < 0 or y >= rows.size():
			continue
		var row: String = rows[y]
		var line: String = src[j]
		for i: int in line.length():
			var x: int = int(at[0]) + i
			var ch: String = line[i]
			if ch == KEEP or x < 0 or x >= row.length():
				continue
			row = row.substr(0, x) + ch + row.substr(x + 1)
		rows[y] = row


static func _remove_sign(d: Dictionary, cell: Variant) -> void:
	var signs: Array = _list(d, "signs")
	var c: Array = cell
	for i: int in range(signs.size() - 1, -1, -1):
		var at: Array = (signs[i] as Dictionary).get("at", [])
		if at.size() >= 2 and int(at[0]) == int(c[0]) and int(at[1]) == int(c[1]):
			signs.remove_at(i)
