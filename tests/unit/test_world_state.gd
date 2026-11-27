extends GutTest


func test_round_trip() -> void:
	var w := WorldState.new()
	w.map_id = &"mapa"
	w.cell = Vector2i(3, 7)
	w.facing = Dir.D.LEFT
	w.set_flag("a")
	w.set_flag(WorldState.defeated_flag("t1"))
	w.respawn = {"map": "m", "cell": [1, 2]}
	w.steps = 42
	w.play_time_s = 12.5
	w.pending = {"map": "x", "script": "s", "index": 2}
	var r: WorldState = WorldState.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	assert_eq(r.map_id, &"mapa")
	assert_eq(r.cell, Vector2i(3, 7))
	assert_eq(r.facing, Dir.D.LEFT)
	assert_true(r.has_flag("a") and r.has_flag("defeated:t1"))
	assert_false(r.has_flag("b"))
	assert_eq(r.steps, 42)
	assert_eq(r.play_time_s, 12.5)
	assert_eq(int(r.respawn["cell"][1]), 2)
	assert_true(r.pending.is_empty(), "pending no se guarda")


func test_from_empty_dict_is_safe() -> void:
	var w: WorldState = WorldState.from_dict({})
	assert_eq(w.cell, Vector2i.ZERO)
	assert_eq(w.facing, Dir.D.DOWN)
	assert_eq(WorldState.item_flag("m", "i"), "item:m:i")
