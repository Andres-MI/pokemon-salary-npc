extends GutTest
## CharFrames: rects (columna = direccion, fila = fotograma) y animaciones.

const SPRITE := "res://assets/third_party/ninja_adventure/characters/Boy.png"


func test_frame_rects() -> void:
	assert_eq(CharFrames.frame_rect(Dir.D.DOWN, 0), Rect2i(0, 0, 16, 16))
	assert_eq(CharFrames.frame_rect(Dir.D.UP, 0), Rect2i(16, 0, 16, 16))
	assert_eq(CharFrames.frame_rect(Dir.D.LEFT, 2), Rect2i(32, 32, 16, 16))
	assert_eq(CharFrames.frame_rect(Dir.D.RIGHT, 3), Rect2i(48, 48, 16, 16))


func test_build_has_idle_and_walk_per_direction_and_is_cached() -> void:
	var sf: SpriteFrames = CharFrames.build(SPRITE)
	for dn: String in Dir.NAMES:
		assert_eq(sf.get_frame_count("idle_" + dn), 1, dn)
		assert_eq(sf.get_frame_count("walk_" + dn), 4, dn)
		assert_true(sf.get_animation_loop("walk_" + dn))
	assert_eq(sf.get_animation_speed("walk_down"), 8.0)
	assert_same(CharFrames.build(SPRITE), sf)
	var t := (sf.get_frame_texture("walk_right", 3) as AtlasTexture)
	assert_eq(Rect2i(t.region), Rect2i(48, 48, 16, 16))


func test_sprite_pngs_have_expected_size() -> void:
	var tex: Texture2D = load(SPRITE) as Texture2D
	assert_eq(tex.get_size(), Vector2(64, 112))
