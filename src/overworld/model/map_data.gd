class_name MapData
extends RefCounted
## Mapa parseado desde data/maps/<id>.json + leyenda (puro). Calcula colisiones y hierba alta
## (incluidas las casillas que cubre un sello multi-casilla) y valida el formato.

const MAPS_ROOT := "res://data/maps/"
const EMPTY_CHARS := " ."

var id: StringName = &""
var name_es: String = ""
var encounter_zone: StringName = &""
var outdoor: bool = true
var battle_bg: String = ""  # terreno del fondo de combate (BattleBackdrop.IDS); "" = por defecto segun outdoor
var respawn_at: Vector2i = Vector2i(-9999, -9999)  # solo Centros: donde despiertas tras perder
var fill: String = ","
var size: Vector2i = Vector2i.ZERO
var errors: PackedStringArray = []
var legend: Dictionary = {}  # chars de la leyenda
var warps: Array[Dictionary] = []
var npcs: Array[Dictionary] = []
var trainers: Array[Dictionary] = []
var signs: Array[Dictionary] = []
var items: Array[Dictionary] = []
var triggers: Array[Dictionary] = []
var scripts: Dictionary = {}
var gym_spots: Dictionary = {}  # solo el gimnasio: desk, leader, challenger, door, helpers[], wait[] (casillas [x, y])

var _layers: Dictionary = {}  # StringName -> Array[String]
var _solid: PackedByteArray = PackedByteArray()
var _tall: PackedByteArray = PackedByteArray()

static var _legend_cache: Dictionary = {}


## Lee data/maps/legend.json (cacheada).
static func load_legend() -> Dictionary:
	if _legend_cache.is_empty():
		var row: Variant = GameData.read_json(MAPS_ROOT + "legend.json")
		_legend_cache = row if row is Dictionary else {}
	return _legend_cache


static func map_exists(map_id: StringName) -> bool:
	return FileAccess.file_exists("%s%s.json" % [MAPS_ROOT, map_id])


static func map_ids() -> Array[String]:
	var out: Array[String] = []
	for f: String in DirAccess.get_files_at(MAPS_ROOT):
		if f.ends_with(".json") and f != "legend.json":
			out.append(f.trim_suffix(".json"))
	out.sort()
	return out


## Carga data/maps/<id>.json (con los `patches` de MapPatch encima, p. ej. mejoras del gimnasio).
## Si no existe devuelve un MapData con errors.
static func load_map(map_id: StringName, patches: Array[Dictionary] = []) -> MapData:
	var row: Variant = GameData.read_json("%s%s.json" % [MAPS_ROOT, map_id])
	if not (row is Dictionary):
		var m := MapData.new()
		m.id = map_id
		m.errors.append("mapa no encontrado o JSON invalido: %s" % map_id)
		return m
	var d: Dictionary = row as Dictionary
	if not patches.is_empty():
		d = MapPatch.apply(d, patches)
	return parse(d, load_legend())


static func parse(d: Dictionary, legend_value: Dictionary) -> MapData:
	var m := MapData.new()
	m.id = StringName(d.get("id", ""))
	m.name_es = String(d.get("name_es", ""))
	m.encounter_zone = StringName(d.get("encounter_zone", ""))
	m.outdoor = bool(d.get("outdoor", true))
	m.battle_bg = String(d.get("battle_bg", ""))
	if m.battle_bg != "" and not BattleBackdrop.is_valid(m.battle_bg):
		m.errors.append("battle_bg desconocido: %s" % m.battle_bg)
	m.fill = String(d.get("fill", ","))
	m.respawn_at = _cell_of(d.get("respawn_at", []))
	m.legend = legend_value.get("chars", {})
	var layers: Dictionary = d.get("layers", {})
	var ground: Array = layers.get("ground", [])
	if ground.is_empty():
		m.errors.append("falta la capa ground")
		return m
	m.size = Vector2i(String(ground[0]).length(), ground.size())
	for ln: Variant in layers:
		var rows: Array[String] = []
		for r: Variant in layers[ln]:
			rows.append(String(r))
		if rows.size() != m.size.y:
			m.errors.append("capa %s: %d filas, se esperaban %d" % [ln, rows.size(), m.size.y])
		for y: int in rows.size():
			if rows[y].length() != m.size.x:
				m.errors.append("capa %s fila %d: ancho %d, se esperaba %d" % [ln, y, rows[y].length(), m.size.x])
		m._layers[StringName(ln)] = rows
	if m.size.x <= 0 or m.size.y <= 0 or not m.errors.is_empty():
		return m
	if m.fill != "" and not m.legend.has(m.fill):
		m.errors.append("fill '%s' sin entrada en la leyenda" % m.fill)
	m._solid.resize(m.size.x * m.size.y)
	m._tall.resize(m.size.x * m.size.y)
	m._compute_cells()
	m.warps = m._dicts(d.get("warps", []))
	m.npcs = m._dicts(d.get("npcs", []))
	m.trainers = m._dicts(d.get("trainers", []))
	m.signs = m._dicts(d.get("signs", []))
	m.items = m._dicts(d.get("items", []))
	m.triggers = m._dicts(d.get("triggers", []))
	m.scripts = d.get("scripts", {})
	m.gym_spots = d.get("gym_spots", {})
	m._validate_entities()
	return m


func _dicts(a: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for v: Variant in a:
		if v is Dictionary:
			out.append(v)
	return out


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y


func layer_names() -> Array[StringName]:
	var out: Array[StringName] = []
	for k: Variant in _layers:
		out.append(k)
	return out


## Caracter crudo de la capa en esa casilla ("" fuera de rango; ground vacio -> fill).
func char_at(layer: StringName, cell: Vector2i) -> String:
	if not in_bounds(cell) or not _layers.has(layer):
		return ""
	var rows: Array = _layers[layer]
	var c: String = (rows[cell.y] as String)[cell.x]
	if EMPTY_CHARS.contains(c):
		return fill if layer == &"ground" else ""
	return c


## Entrada de la leyenda de esa casilla/capa, o {}. Las casillas cubiertas por un sello dan {}.
func tile_at(layer: StringName, cell: Vector2i) -> Dictionary:
	var c: String = char_at(layer, cell)
	return legend.get(c, {}) if c != "" else {}


func is_solid(cell: Vector2i) -> bool:
	return not in_bounds(cell) or _solid[cell.y * size.x + cell.x] != 0


func is_tall_grass(cell: Vector2i) -> bool:
	return in_bounds(cell) and _tall[cell.y * size.x + cell.x] != 0


## Un warp con "if_flag" solo esta abierto si el flag esta puesto (si no: "locked_text" lo explica).
static func warp_open(warp: Dictionary, world: WorldState) -> bool:
	var need: String = String(warp.get("if_flag", ""))
	return need == "" or world.has_flag(need)


func warp_at(cell: Vector2i) -> Dictionary:
	for w: Dictionary in warps:
		if _cell_of(w.get("at", [])) == cell:
			return w
	return {}


func sign_at(cell: Vector2i) -> Dictionary:
	for s: Dictionary in signs:
		if _cell_of(s.get("at", [])) == cell:
			return s
	return {}


func triggers_at(cell: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t: Dictionary in triggers:
		var r: Array = t.get("rect", [])
		if r.size() == 4 and cell.x >= int(r[0]) and cell.y >= int(r[1]) \
				and cell.x < int(r[0]) + int(r[2]) and cell.y < int(r[1]) + int(r[3]):
			out.append(t)
	return out


static func _cell_of(a: Variant) -> Vector2i:
	var arr: Array = a if a is Array else []
	return Vector2i(int(arr[0]), int(arr[1])) if arr.size() >= 2 else Vector2i(-9999, -9999)


static func cell_of(a: Variant) -> Vector2i:
	return _cell_of(a)


## Casilla de un punto del gimnasio (`desk`, `leader`, `challenger`, `door`) o (-9999, -9999).
func spot(key: String) -> Vector2i:
	return _cell_of(gym_spots.get(key, []))


## Casillas de una lista de puntos (`helpers`, `wait`).
func spots(key: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for c: Variant in gym_spots.get(key, []):
		out.append(_cell_of(c))
	return out


func _compute_cells() -> void:
	# Orden de capas: lo ultimo manda (ground < over). Los sellos marcan todas las casillas que cubren.
	var names: Array = [&"ground"]
	for k: StringName in _layers:
		if k != &"ground":
			names.append(k)
	for ln: StringName in names:
		if not _layers.has(ln):
			continue
		for y: int in size.y:
			for x: int in size.x:
				var cell := Vector2i(x, y)
				var c: String = char_at(ln, cell)
				if c == "":
					continue
				if not legend.has(c):
					errors.append("capa %s (%d,%d): caracter '%s' sin leyenda" % [ln, x, y, c])
					continue
				_apply_entry(legend[c], cell)


func _apply_entry(e: Dictionary, cell: Vector2i) -> void:
	var sz: Vector2i = LegendEntry.size_of(e)
	var open: Array = e.get("open", [])
	for dy: int in sz.y:
		for dx: int in sz.x:
			var cc := cell + Vector2i(dx, dy)
			if not in_bounds(cc):
				errors.append("sello '%s' en (%d,%d) se sale del mapa" % [e.get("note", "?"), cell.x, cell.y])
				continue
			var idx: int = cc.y * size.x + cc.x
			var is_open: bool = false
			for o: Variant in open:
				if int(o[0]) == dx and int(o[1]) == dy:
					is_open = true
			if bool(e.get("solid", false)):
				_solid[idx] = 0 if is_open else 1
			elif dx == 0 and dy == 0:
				_solid[idx] = 0
			if bool(e.get("tall_grass", false)):
				_tall[idx] = 1


func _validate_entities() -> void:
	for w: Dictionary in warps:
		var at: Vector2i = _cell_of(w.get("at", []))
		if not in_bounds(at):
			errors.append("warp fuera del mapa: %s" % str(w.get("at")))
		elif is_solid(at):
			errors.append("warp en casilla solida: %s" % str(w.get("at")))
		if String(w.get("to", "")) == "" or _cell_of(w.get("to_at", [])) == Vector2i(-9999, -9999):
			errors.append("warp sin destino: %s" % str(w.get("at")))
	for group: Array in [npcs, trainers, items, signs]:
		for e: Dictionary in group:
			var at: Vector2i = _cell_of(e.get("at", []))
			if not in_bounds(at):
				errors.append("entidad fuera del mapa: %s" % str(e.get("id", e.get("at"))))
