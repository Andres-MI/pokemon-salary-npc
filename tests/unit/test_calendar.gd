extends GutTest
## Calendar: puntos por accion, franjas, noche llena, dormir, fechas, serializacion.

var cfg: Dictionary = GameData.read_json("res://data/balance/calendar.json")


func test_start_from_cfg() -> void:
	var c: Calendar = Calendar.from_cfg(cfg)
	assert_eq([c.day_index, c.slot, c.points], [0, 0, 0])
	assert_eq(c.slot_id(cfg), &"manana")


func test_action_points() -> void:
	var c := Calendar.new()
	c.advance(&"combat", cfg)
	assert_eq(c.points, 2)
	c.advance(&"warp", cfg)
	c.advance(&"heal", cfg)
	c.advance(&"shop", cfg)
	assert_eq(c.points, 5)
	c.advance(&"walk", cfg)  # accion desconocida = 0
	assert_eq(c.points, 5)


func test_full_slot_rolls_over_with_remainder() -> void:
	var c := Calendar.new()
	c.points = 11
	var r: Dictionary = c.advance(&"combat", cfg)
	assert_true(r["slot_changed"])
	assert_eq([c.slot, c.points], [1, 1])
	assert_eq(c.slot_id(cfg), &"tarde")
	c.points = 12
	c.advance(&"warp", cfg)
	assert_eq([c.slot, c.points], [2, 1])


func test_full_night_asks_forced_sleep_and_does_not_advance() -> void:
	var c := Calendar.new()
	c.slot = 2
	c.points = 11
	assert_false(c.forced_sleep_due(cfg))
	var r: Dictionary = c.advance(&"warp", cfg)
	assert_false(r["slot_changed"])
	assert_true(c.forced_sleep_due(cfg))
	assert_eq(c.slot, 2)
	var off: Dictionary = cfg.duplicate(true)
	off["forced_sleep"] = false
	assert_false(c.forced_sleep_due(off))


func test_sleep_goes_to_next_morning() -> void:
	var c := Calendar.new()
	c.day_index = 4
	c.slot = 2
	c.points = 7
	c.sleep()
	assert_eq([c.day_index, c.slot, c.points], [5, 0, 0])


func test_consume_slot() -> void:
	var c := Calendar.new()
	c.points = 5
	c.consume_slot(cfg)
	assert_eq([c.slot, c.points], [1, 0])
	c.consume_slot(cfg)
	c.consume_slot(cfg)
	assert_eq(c.slot, 2, "no pasa de la noche")


func test_dates_for_key_indices() -> void:
	# [indice, dia de la semana, dia del mes, estacion]
	for row: Array in [[0, 0, 1, 0], [6, 6, 7, 0], [27, 6, 28, 0], [28, 0, 1, 1], [111, 6, 28, 3], [112, 0, 1, 0]]:
		var c := Calendar.new()
		c.day_index = row[0]
		assert_eq([c.weekday(cfg), c.day_of_month(cfg), c.season(cfg)], [row[1], row[2], row[3]], "dia %d" % row[0])


func test_texts() -> void:
	var c := Calendar.new()
	c.day_index = 2
	c.slot = 1
	assert_eq(c.date_text(cfg), "Miércoles 3 de Primavera - Tarde")
	assert_eq(Calendar.short_day_text(cfg, 3), "Jueves 4")


func test_closed_weekday() -> void:
	var c := Calendar.new()
	c.day_index = 6
	assert_true(c.is_closed("ayuntamiento", cfg))
	c.day_index = 5
	assert_false(c.is_closed("ayuntamiento", cfg))
	assert_false(c.is_closed("otro", cfg))


func test_round_trip() -> void:
	var c := Calendar.new()
	c.day_index = 33
	c.slot = 1
	c.points = 9
	var r: Calendar = Calendar.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq(r.to_dict(), c.to_dict())
