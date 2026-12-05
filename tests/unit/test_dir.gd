extends GutTest


func test_vectors_and_names() -> void:
	assert_eq(Dir.vec(Dir.D.UP), Vector2i(0, -1))
	assert_eq(Dir.vec(Dir.D.DOWN), Vector2i(0, 1))
	assert_eq(Dir.vec(Dir.D.LEFT), Vector2i(-1, 0))
	assert_eq(Dir.vec(Dir.D.RIGHT), Vector2i(1, 0))
	assert_eq(Dir.from_name("left"), Dir.D.LEFT)
	assert_eq(Dir.from_variant("up"), Dir.D.UP)
	assert_eq(Dir.from_variant(3), Dir.D.RIGHT)
	assert_eq(Dir.opposite(Dir.D.UP), Dir.D.DOWN)
	assert_eq(Dir.from_vec(Vector2i(1, 0)), Dir.D.RIGHT)
	for i: int in 4:
		assert_eq(Dir.from_name(Dir.name_of(i as Dir.D)), i as Dir.D)
