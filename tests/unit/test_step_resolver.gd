extends GutTest
## StepResolver: prioridad warp > trigger > entrenador > hierba alta, y gracia sin encuentro.

var map: MapData
var grid: MapGrid
var world := WorldState.new()
var rng := RandomNumberGenerator.new()
var always: Dictionary = {"encounter_chance_walk": 1.0, "encounter_chance_run": 1.0}


func before_each() -> void:
	world = WorldState.new()
	rng.seed = 3


func _setup(extra: Dictionary = {}) -> void:
	map = MapFixtures.map(extra)
	grid = MapGrid.new(map)


func _kind(cell: Vector2i, cfg: Dictionary = always, grace: bool = false) -> int:
	return int(StepResolver.resolve(map, grid, world, cell, cfg, rng, false, grace)["kind"])


func test_warp_result_carries_destination() -> void:
	_setup()
	var r: Dictionary = StepResolver.resolve(map, grid, world, Vector2i(4, 5), always, rng)
	assert_eq(r["kind"], StepResolver.Kind.WARP)
	assert_eq(String(r["warp"]["to"]), "otro")


func test_tall_grass_encounters_only_with_zone_and_no_grace() -> void:
	_setup()
	assert_eq(_kind(Vector2i(2, 1)), StepResolver.Kind.ENCOUNTER)
	assert_eq(String(StepResolver.resolve(map, grid, world, Vector2i(2, 1), always, rng)["zone"]), "zona")
	assert_eq(_kind(Vector2i(2, 1), always, true), StepResolver.Kind.NONE, "gracia tras warp/combate")
	assert_eq(_kind(Vector2i(2, 1), {}), StepResolver.Kind.NONE, "probabilidad 0")
	assert_eq(_kind(Vector2i(3, 1)), StepResolver.Kind.NONE, "no es hierba alta")
	_setup({"encounter_zone": ""})
	assert_eq(_kind(Vector2i(2, 1)), StepResolver.Kind.NONE, "mapa sin zona")


func test_trigger_respects_flag() -> void:
	_setup()
	assert_eq(_kind(Vector2i(6, 2)), StepResolver.Kind.SCRIPT)
	world.set_flag("visto")
	assert_eq(_kind(Vector2i(6, 2)), StepResolver.Kind.NONE)


func test_trainer_beats_encounter_and_warp_beats_trigger() -> void:
	# Entrenador mirando a la hierba alta (2,1): tiene prioridad sobre el encuentro.
	_setup({"trainers": [{"id": "t1", "at": [6, 1], "facing": "left", "sight": 5}]})
	var r: Dictionary = StepResolver.resolve(map, grid, world, Vector2i(2, 1), always, rng)
	assert_eq(r["kind"], StepResolver.Kind.TRAINER)
	assert_eq(r["distance"], 4)
	# Derrotado: ya no ve, vuelve el encuentro.
	world.set_flag(WorldState.defeated_flag("t1"))
	assert_eq(_kind(Vector2i(2, 1)), StepResolver.Kind.ENCOUNTER)
	# Warp y trigger en la misma casilla: gana el warp.
	_setup({"triggers": [{"rect": [4, 5, 1, 1], "script": "x"}]})
	assert_eq(_kind(Vector2i(4, 5)), StepResolver.Kind.WARP)


func test_trigger_beats_trainer() -> void:
	_setup({"trainers": [{"id": "t1", "at": [9, 2], "facing": "left", "sight": 5}]})
	assert_eq(_kind(Vector2i(6, 2)), StepResolver.Kind.SCRIPT)
