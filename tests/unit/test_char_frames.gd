extends GutTest
## CharFrames: formato de hoja leido de data/characters.json, rects, ciclos, espejo y alineacion de pies.

const ROOT := "res://assets/ripped/frlg/people/"
const FULL := ROOT + "red_normal.png"  # 9 fotogramas de 16x32
const STATIC := ROOT + "nurse.png"  # 4 fotogramas: sin ciclo de andar
const SMALL := ROOT + "little_boy.png"  # fotogramas de 16x16


func test_definition_describes_the_sheet_format() -> void:
	var d: Dictionary = CharFrames.definition()
	assert_eq(Vector2i(int(d["frame_size"][0]), int(d["frame_size"][1])), Vector2i(16, 32))
	assert_eq(String(d["mirror"]["right"]), "left")
	assert_eq(CharFrames.sprite_path("red_normal"), FULL)


func test_layout_and_frame_rects() -> void:
	var lay: Dictionary = CharFrames.layout(Vector2i(144, 32), CharFrames.definition())
	assert_eq(lay["frame"], Vector2i(16, 32))
	assert_eq(lay["count"], 9)
	assert_eq(lay["offset"], Vector2(0, -16), "los pies quedan en la casilla")
	assert_eq(CharFrames.frame_rect(3, lay["frame"]), Rect2i(48, 0, 16, 32))
	var small: Dictionary = CharFrames.layout(Vector2i(144, 16), CharFrames.definition())
	assert_eq(small["frame"], Vector2i(16, 16))
	assert_eq(small["offset"], Vector2.ZERO)


func test_frames_for_uses_cycles_mirror_and_falls_back_to_static() -> void:
	var d: Dictionary = CharFrames.definition()
	assert_eq(CharFrames.frames_for(d, "down", false, 9), [0] as Array[int])
	assert_eq(CharFrames.frames_for(d, "down", true, 9), [3, 0, 4, 0] as Array[int])
	assert_eq(CharFrames.frames_for(d, "right", true, 9), [7, 2, 8, 2] as Array[int], "derecha = izquierda en espejo")
	assert_eq(CharFrames.frames_for(d, "up", true, 4), [1] as Array[int], "sin fotogramas de andar: estatico")
	assert_eq(CharFrames.frames_for(d, "left", false, 2), [0] as Array[int], "falta el quieto: usa el 0")


func test_build_has_idle_and_walk_per_direction_and_is_cached() -> void:
	var sf: SpriteFrames = CharFrames.build(FULL)
	for dn: String in Dir.NAMES:
		assert_eq(sf.get_frame_count("idle_" + dn), 1, dn)
		assert_eq(sf.get_frame_count("walk_" + dn), 4, dn)
		assert_true(sf.get_animation_loop("walk_" + dn))
	assert_eq(sf.get_animation_speed("walk_down"), 8.0)
	assert_same(CharFrames.build(FULL), sf)
	assert_eq(sf.get_meta("offset"), Vector2(0, -16))
	var t := sf.get_frame_texture("walk_down", 0) as AtlasTexture
	assert_eq(Rect2i(t.region), Rect2i(48, 0, 16, 32))
	assert_eq(sf.get_frame_texture("idle_right", 0).get_size(), Vector2(16, 32), "el espejo conserva el tamano")


func test_right_is_the_mirrored_left() -> void:
	var sf: SpriteFrames = CharFrames.build(FULL)
	var left: Image = (sf.get_frame_texture("idle_left", 0) as AtlasTexture).get_image()
	var right: Image = sf.get_frame_texture("idle_right", 0).get_image()
	left.flip_x()
	assert_eq(right.get_data(), left.get_data())


func test_short_sheets_walk_without_animating() -> void:
	var sf: SpriteFrames = CharFrames.build(STATIC)
	assert_eq(sf.get_frame_count("walk_down"), 1)
	assert_eq(sf.get_frame_count("idle_left"), 1)
	var small: SpriteFrames = CharFrames.build(SMALL)
	assert_eq(small.get_meta("offset"), Vector2.ZERO)
