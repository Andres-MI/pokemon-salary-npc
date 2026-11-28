extends GutTest
## McState: round-trip por JSON y tolerancia a datos vacios.


func test_round_trip_through_json() -> void:
	var s: McState = McState.new_seeded(123456789012)
	s.losses_streak = 2
	s.visits_done = ["c0:ruta3:2"]
	s.results = {"c0:ruta3:2": "win"}
	s.history = [{"cycle": 0, "archetype": "x", "name": "n", "medals": 8, "crowned": true, "results": {"c0:ruta3:2": "win"}}]
	s.rep_cycle = {"cycle": 1, "gained": 6}
	var r: McState = McState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	assert_eq(JSON.stringify(r.to_dict()), JSON.stringify(s.to_dict()))
	assert_eq(r.rng_seed, 123456789012)
	assert_true(r.is_done("c0:ruta3:2"))


func test_from_empty_dict_is_safe() -> void:
	var r: McState = McState.from_dict({})
	assert_eq(r.losses_streak, 0)
	assert_true(r.history.is_empty())
	assert_eq(r.rep_cycle["gained"], 0)
