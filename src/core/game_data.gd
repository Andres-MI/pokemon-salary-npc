class_name GameData
extends RefCounted
## Datos de juego cargados de data/ (puro, sin nodos). Carga perezosa desde disco o
## construido desde diccionarios (tests). Todas las filas son el JSON tal cual.

const DATA_ROOT := "res://data/"

var _from_disk: bool = false
var _species: Dictionary = {}
var _moves: Dictionary = {}
var _moves_loaded: bool = false
var _types: Dictionary = {}
var _types_loaded: bool = false
var _items: Dictionary = {}
var _items_loaded: bool = false
var _encounters: Dictionary = {}
var _trainers: Dictionary = {}
var _shops: Dictionary = {}
var _balance: Dictionary = {}
var _dialogue: Dictionary = {}
var _world_text: Dictionary = {}
var _gym_rules: Dictionary = {}
var _gym_rules_loaded: bool = false
var _exam: Dictionary = {}
var _exam_loaded: bool = false
var _buildings: Dictionary = {}
var _buildings_loaded: bool = false
var _rentals: Dictionary = {}
var _mc: Dictionary = {}
var _schedule: Dictionary = {}
var _schedule_loaded: bool = false
var _gym: Dictionary = {}  # config, challengers, helpers, upgrades (data/gym/*.json)
var _classes: Array = []
var _classes_loaded: bool = false


static func from_disk() -> GameData:
	var g := GameData.new()
	g._from_disk = true
	return g


## d admite: species, moves, types (con "chart"), items, encounters, trainers,
## balance {file: dict}, dialogue {file: dict}, gym_rules, classes (Array).
static func from_dicts(d: Dictionary) -> GameData:
	var g := GameData.new()
	g._species = d.get("species", {})
	g._moves = d.get("moves", {})
	g._moves_loaded = true
	g._types = d.get("types", {})
	g._types_loaded = true
	g._items = d.get("items", {})
	g._items_loaded = true
	g._encounters = d.get("encounters", {})
	g._trainers = d.get("trainers", {})
	g._balance = d.get("balance", {})
	g._dialogue = d.get("dialogue", {})
	g._gym_rules = d.get("gym_rules", {})
	g._gym_rules_loaded = true
	g._classes = d.get("classes", [])
	g._exam = d.get("exam", {})
	g._exam_loaded = true
	g._buildings = d.get("buildings", {})
	g._buildings_loaded = true
	g._rentals = d.get("rentals", {})
	g._mc = d.get("mc", {})
	g._schedule = d.get("schedule", {})
	g._schedule_loaded = true
	g._gym = d.get("gym", {})
	g._classes_loaded = true
	return g


static func read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func species(id: StringName) -> Dictionary:
	var key := String(id)
	if _species.has(key):
		return _species[key]
	if _from_disk:
		var row: Variant = read_json("%sspecies/%s.json" % [DATA_ROOT, key])
		if row is Dictionary:
			_species[key] = row
			return row
	return {}


func species_ids() -> Array[String]:
	var out: Array[String] = []
	if _from_disk:
		for f: String in DirAccess.get_files_at(DATA_ROOT + "species/"):
			if f.ends_with(".json"):
				out.append(f.trim_suffix(".json"))
	else:
		for k: String in _species.keys():
			out.append(k)
	out.sort()
	return out


func move(id: StringName) -> Dictionary:
	_ensure_moves()
	return _moves.get(String(id), {})


func has_move(id: StringName) -> bool:
	_ensure_moves()
	return _moves.has(String(id))


func item(id: StringName) -> Dictionary:
	if not _items_loaded:
		var row: Variant = read_json(DATA_ROOT + "items.json")
		_items = row if row is Dictionary else {}
		_items_loaded = true
	return _items.get(String(id), {})


## Ids de objetos con ese `type` (ball, heal...).
func items_by_type(kind: String) -> Array[String]:
	item(&"")  # fuerza la carga
	var out: Array[String] = []
	for id: Variant in _items.keys():
		if String((_items[id] as Dictionary).get("type", "")) == kind:
			out.append(String(id))
	return out


func classes() -> Array:
	if not _classes_loaded:
		var row: Variant = read_json(DATA_ROOT + "classes.json")
		_classes = row["classes"] if row is Dictionary else []
		_classes_loaded = true
	return _classes


func encounters(zone: StringName) -> Dictionary:
	var key := String(zone)
	if not _encounters.has(key) and _from_disk:
		var row: Variant = read_json("%sencounters/%s.json" % [DATA_ROOT, key])
		if row is Dictionary:
			_encounters[key] = row
	return _encounters.get(key, {})


## data/exam/exam.json (turno de funcionario).
func exam() -> Dictionary:
	if not _exam_loaded:
		var row: Variant = read_json(DATA_ROOT + "exam/exam.json")
		_exam = row if row is Dictionary else {}
		_exam_loaded = true
	return _exam


## data/buildings.json -> {id: fila}
func buildings() -> Dictionary:
	if not _buildings_loaded:
		var row: Variant = read_json(DATA_ROOT + "buildings.json")
		_buildings = row if row is Dictionary else {}
		_buildings_loaded = true
	return _buildings


## data/rental/<id>.json (equipo de alquiler).
func rental(id: StringName) -> Dictionary:
	var key := String(id)
	if not _rentals.has(key) and _from_disk:
		var row: Variant = read_json("%srental/%s.json" % [DATA_ROOT, key])
		if row is Dictionary:
			_rentals[key] = row
	return _rentals.get(key, {})


## data/mc/<id>.json (arquetipo de Elegido/MC).
func mc(id: StringName) -> Dictionary:
	var key := String(id)
	if not _mc.has(key) and _from_disk:
		var row: Variant = read_json("%smc/%s.json" % [DATA_ROOT, key])
		if row is Dictionary:
			_mc[key] = row
	return _mc.get(key, {})


## Ids de arquetipos MC, orden estable.
func mc_ids() -> Array[String]:
	var out: Array[String] = []
	if _from_disk:
		for f: String in DirAccess.get_files_at(DATA_ROOT + "mc/"):
			if f.ends_with(".json"):
				out.append(f.trim_suffix(".json"))
	else:
		for k: String in _mc.keys():
			out.append(k)
	out.sort()
	return out


## data/gym/<file>.json (config, challengers, helpers, upgrades) o el diccionario inyectado en tests.
func _gym_file(file: String) -> Dictionary:
	if not _gym.has(file) and _from_disk:
		var row: Variant = read_json("%sgym/%s.json" % [DATA_ROOT, file])
		if row is Dictionary:
			_gym[file] = row
	return _gym.get(file, {})


## data/gym/config.json (reglas y numeros de la jornada).
func gym_cfg() -> Dictionary:
	return _gym_file("config")


## Perfiles de retador (orden del archivo).
func challenger_profiles() -> Array:
	return _gym_file("challengers").get("profiles", [])


func challenger_profile(id: StringName) -> Dictionary:
	for row: Variant in challenger_profiles():
		if String((row as Dictionary).get("id", "")) == String(id):
			return row
	return {}


## Perfiles de ayudante (orden del archivo).
func helper_profiles() -> Array:
	return _gym_file("helpers").get("profiles", [])


func helper_profile(id: StringName) -> Dictionary:
	for row: Variant in helper_profiles():
		if String((row as Dictionary).get("id", "")) == String(id):
			return row
	return {}


## Mejoras del gimnasio (orden del archivo = orden de aplicacion visual).
func gym_upgrades() -> Array:
	return _gym_file("upgrades").get("upgrades", [])


## data/gym/events.json (gags de la jornada: inspeccion de Sanidad).
func gym_events() -> Dictionary:
	return _gym_file("events")


## data/gym/map_patches.json: {mapa: {visual de mejora: parche}} (ver MapPatch).
func gym_map_patches(map_id: StringName) -> Dictionary:
	return _gym_file("map_patches").get(String(map_id), {})


func gym_upgrade(id: StringName) -> Dictionary:
	for row: Variant in gym_upgrades():
		if String((row as Dictionary).get("id", "")) == String(id):
			return row
	return {}


## data/elegidos/schedule.json (ciclo de 21 dias, visitas).
func elegidos_schedule() -> Dictionary:
	if not _schedule_loaded:
		var row: Variant = read_json(DATA_ROOT + "elegidos/schedule.json")
		_schedule = row if row is Dictionary else {}
		_schedule_loaded = true
	return _schedule


## data/balance/elegidos.json (dificultad, premios, reputacion).
func elegidos_cfg() -> Dictionary:
	return balance(&"elegidos")


func trainer(id: StringName) -> Dictionary:
	var key := String(id)
	if not _trainers.has(key) and _from_disk:
		var row: Variant = read_json("%strainers/%s.json" % [DATA_ROOT, key])
		if row is Dictionary:
			_trainers[key] = row
	return _trainers.get(key, {})


## data/shops/<id>.json -> {"id", "items": {item_id: precio}}
func shop(id: StringName) -> Dictionary:
	var key := String(id)
	if not _shops.has(key) and _from_disk:
		var row: Variant = read_json("%sshops/%s.json" % [DATA_ROOT, key])
		if row is Dictionary:
			_shops[key] = row
	return _shops.get(key, {})


## data/balance/<file>.json
func balance(file: StringName) -> Dictionary:
	var key := String(file)
	if not _balance.has(key) and _from_disk:
		var row: Variant = read_json("%sbalance/%s.json" % [DATA_ROOT, key])
		if row is Dictionary:
			_balance[key] = row
	return _balance.get(key, {})


## Constantes de combate (data/balance/battle.json).
func battle_cfg() -> Dictionary:
	return balance(&"battle")


## data/dialogue/<file>.json
func dialogue(file: StringName) -> Dictionary:
	var key := String(file)
	if not _dialogue.has(key) and _from_disk:
		var row: Variant = read_json("%sdialogue/%s.json" % [DATA_ROOT, key])
		if row is Dictionary:
			_dialogue[key] = row
	return _dialogue.get(key, {})


## Textos del overworld: overworld_es + fase3_es en una sola tabla (los ids no se repiten).
func world_text() -> Dictionary:
	if _world_text.is_empty():
		var t: Dictionary = (dialogue(&"overworld_es") as Dictionary).duplicate()
		for file: StringName in [&"fase3_es", &"elegidos_es", &"elegidos_ui_es", &"gym_es", &"gym_ui_es"]:
			for k: Variant in dialogue(file):
				if not String(k).begins_with("_") and dialogue(file)[k] is Array:
					t[k] = dialogue(file)[k]
		_world_text = t
	return _world_text


func gym_rules() -> Dictionary:
	if not _gym_rules_loaded:
		var row: Variant = read_json(DATA_ROOT + "gym_rules.json")
		_gym_rules = row if row is Dictionary else {}
		_gym_rules_loaded = true
	return _gym_rules


## Limite de equipo en combates de entrenador (gym_rules.team_size_by_reputation).
func team_size_for_reputation(reputation: int) -> int:
	var best_rep: int = -1
	var size: int = 1
	for row: Dictionary in gym_rules().get("team_size_by_reputation", []):
		var min_rep: int = int(row["min_reputation"])
		if reputation >= min_rep and min_rep > best_rep:
			best_rep = min_rep
			size = int(row["team_size"])
	return size


## Producto de la efectividad del tipo atacante sobre cada tipo defensor (1.0 si desconocido).
func type_multiplier(atk_type: StringName, def_types: Array) -> float:
	if not _types_loaded:
		var row: Variant = read_json(DATA_ROOT + "types.json")
		_types = row if row is Dictionary else {}
		_types_loaded = true
	var chart: Dictionary = _types.get("chart", {})
	var row_atk: Dictionary = chart.get(String(atk_type), {})
	var mult: float = 1.0
	for t: Variant in def_types:
		mult *= float(row_atk.get(String(t), 1.0))
	return mult


## types.json -> chart {atacante: {defensor: multiplicador}}.
func type_chart() -> Dictionary:
	type_multiplier(&"", [])  # fuerza la carga
	return _types.get("chart", {})


func _ensure_moves() -> void:
	if _moves_loaded:
		return
	var row: Variant = read_json(DATA_ROOT + "moves.json")
	_moves = row if row is Dictionary else {}
	_moves_loaded = true
