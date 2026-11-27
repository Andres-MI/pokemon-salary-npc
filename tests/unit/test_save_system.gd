extends GutTest
## SaveSystem (E/S real en un fichero de prueba): guardar, cargar, corrupto, escritura atomica.

const TMP := "user://test_save.json"
var _old_path: String


func before_each() -> void:
	_old_path = SaveSystem.path
	SaveSystem.path = TMP
	SaveSystem.delete_save()
	var cls: Dictionary = DataDB.data.classes()[0]
	GameState.new_game(StringName(cls["id"]), &"m", StringName(cls["starters"][0]))


func after_each() -> void:
	SaveSystem.delete_save()
	SaveSystem.path = _old_path


func test_no_save_initially() -> void:
	assert_false(SaveSystem.has_save())
	assert_false(SaveSystem.load_game())


func test_save_then_load_restores_state_and_leaves_no_tmp() -> void:
	GameState.player.money = 4242
	GameState.world.cell = Vector2i(2, 3)
	GameState.set_flag("hola")
	watch_signals(SaveSystem)
	assert_true(SaveSystem.save_game())
	assert_signal_emitted_with_parameters(SaveSystem, "saved", [true])
	assert_true(SaveSystem.has_save())
	assert_false(FileAccess.file_exists("user://save.tmp"))
	GameState.player.money = 1
	GameState.world.cell = Vector2i.ZERO
	assert_true(SaveSystem.load_game())
	assert_eq(GameState.player.money, 4242)
	assert_eq(GameState.world.cell, Vector2i(2, 3))
	assert_true(GameState.world.has_flag("hola"))


func test_corrupt_and_unknown_version_are_rejected_without_deleting() -> void:
	var f: FileAccess = FileAccess.open(TMP, FileAccess.WRITE)
	f.store_string("{esto no es json")
	f.close()
	assert_false(SaveSystem.has_save())
	assert_false(SaveSystem.load_game())
	assert_true(FileAccess.file_exists(TMP), "no se borra")
	f = FileAccess.open(TMP, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 999, "player": {}}))
	f.close()
	assert_false(SaveSystem.has_save())
	assert_string_contains(SaveSystem.last_error, "version")
	assert_true(FileAccess.file_exists(TMP))


func test_overwrite_existing_save() -> void:
	assert_true(SaveSystem.save_game())
	GameState.player.money = 5
	assert_true(SaveSystem.save_game())
	GameState.player.money = 0
	assert_true(SaveSystem.load_game())
	assert_eq(GameState.player.money, 5)
