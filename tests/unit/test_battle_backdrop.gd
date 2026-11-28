extends GutTest
## Fondo de combate (terreno FRLG) y barra de PS oficial: lógica pura + los PNG convertidos existen.


func test_explicit_beats_map_and_default() -> void:
	assert_eq(BattleBackdrop.resolve("water", "cave", true, true), "water")


func test_map_field_beats_default() -> void:
	assert_eq(BattleBackdrop.resolve("", "cave", false, false), "cave")


func test_unknown_ids_fall_back_to_default() -> void:
	assert_eq(BattleBackdrop.resolve("nope", "tampoco", false, true), BattleBackdrop.DEFAULT_INDOOR)
	assert_eq(BattleBackdrop.resolve("", "", true, true), BattleBackdrop.DEFAULT_OUTDOOR_WILD)
	assert_eq(BattleBackdrop.resolve("", "", true, false), BattleBackdrop.DEFAULT_OUTDOOR)


func test_every_terrain_texture_exists_and_is_240x112() -> void:
	for id: String in BattleBackdrop.IDS:
		var tex: Texture2D = load(BattleBackdrop.texture_path(id)) as Texture2D
		assert_not_null(tex, id)
		if tex != null:
			assert_eq(tex.get_size(), Vector2(240, 112), id)


func test_every_map_battle_bg_is_valid() -> void:
	for id: String in MapData.map_ids():
		var m: MapData = MapData.load_map(StringName(id))
		assert_true(m.battle_bg == "" or BattleBackdrop.is_valid(m.battle_bg), "%s: battle_bg %s" % [id, m.battle_bg])


func test_hp_bar_fill_pixels() -> void:
	assert_eq(FrlgHpBar.fill_px(0.0, 20), 0)
	assert_eq(FrlgHpBar.fill_px(1.0, 1000), 1, "con PS restantes siempre se ve 1 px")
	assert_eq(FrlgHpBar.fill_px(20.0, 20), FrlgHpBar.BAR_PX)
	assert_eq(FrlgHpBar.fill_px(10.0, 20), 24)


func test_hp_bar_colors_thresholds() -> void:
	assert_eq(FrlgHpBar.fill_colors(0.9), FrlgHpBar.GREEN)
	assert_eq(FrlgHpBar.fill_colors(0.5), FrlgHpBar.YELLOW)
	assert_eq(FrlgHpBar.fill_colors(0.2), FrlgHpBar.RED)
