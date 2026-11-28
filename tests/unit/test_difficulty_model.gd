extends GutTest
## Criterios 6-8 y 11 (premio): nivel base, tope, compensacion por racha, tamano del equipo.

var cfg: Dictionary = GameData.from_disk().elegidos_cfg()


func test_average_level_uses_best_limit_and_empty_default() -> void:
	assert_eq(DifficultyModel.average_level([], 3), 5)
	assert_eq(DifficultyModel.average_level([10, 20, 30, 4], 2), 25)
	assert_eq(DifficultyModel.average_level([7], 3), 7)


func test_base_level_table_avg10() -> void:
	var delta: Array = cfg["delta"]
	for m: int in range(1, 8):
		for streak: int in 5:
			var comp: int = mini(streak, 3)
			var want: int = clampi(10 + int(delta[m - 1]) - comp, 3, 50)
			assert_eq(DifficultyModel.base_level(cfg, 10, m, streak), want, "m=%d streak=%d" % [m, streak])


func test_band_clamps_medals() -> void:
	assert_eq(DifficultyModel.band(0), 1)
	assert_eq(DifficultyModel.band(8), 7)
	assert_eq(DifficultyModel.base_level(cfg, 10, 8, 0), DifficultyModel.base_level(cfg, 10, 7, 0))


func test_never_below_min_nor_above_cap() -> void:
	assert_eq(DifficultyModel.base_level(cfg, 1, 1, 3), 3)
	assert_eq(DifficultyModel.base_level(cfg, 100, 7, 0), 50)


func test_mon_level_capped_by_avg_plus_band() -> void:
	assert_eq(DifficultyModel.mon_level(cfg, 14, 3, 10), 15, "avg+5")
	assert_eq(DifficultyModel.mon_level(cfg, 14, -2, 10), 12)
	assert_eq(DifficultyModel.mon_level(cfg, 3, -5, 3), 3)
	assert_eq(DifficultyModel.mon_level(cfg, 60, 0, 60), 50)


func test_streak_compensation_lowers_and_resets() -> void:
	var s: int = DifficultyModel.next_streak(0, false)
	s = DifficultyModel.next_streak(s, false)
	assert_eq(s, 2)
	assert_eq(DifficultyModel.base_level(cfg, 20, 3, 0) - DifficultyModel.base_level(cfg, 20, 3, s), 2)
	assert_eq(DifficultyModel.compensation(cfg, 9), 3, "tope de compensacion")
	assert_eq(DifficultyModel.next_streak(s, true), 0)


func test_team_size_rules() -> void:
	var lim: Dictionary = {"size": "limit", "size_plus_from_medals": 5}
	assert_eq(DifficultyModel.team_size(lim, 3, 4), 3)
	assert_eq(DifficultyModel.team_size(lim, 3, 5), 4)
	assert_eq(DifficultyModel.team_size(lim, 3, 8), 4, "nunca mas de limit+1")
	assert_eq(DifficultyModel.team_size({"size": 1, "size_plus_from_medals": 99}, 3, 7), 1)
	assert_eq(DifficultyModel.team_size({"size": 1, "size_plus_from_medals": 99}, 1, 1), 1)
	assert_eq(DifficultyModel.team_size({"size": "limit", "size_plus_from_medals": 1}, 3, 1), 4, "limit+1 siempre")


func test_prize_formula() -> void:
	assert_eq(DifficultyModel.prize(cfg, 17, 1.0), 850)
	assert_eq(DifficultyModel.prize(cfg, 17, 1.5), 1275)
	assert_eq(DifficultyModel.prize(cfg, 7, 0.55), 192, "floor")
