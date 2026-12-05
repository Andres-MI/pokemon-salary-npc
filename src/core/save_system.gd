extends Node
## Autoload SaveSystem: un slot en user://save.json con escritura atomica (save.tmp + rename).

signal saved(ok: bool)

var path: String = "user://save.json"
var last_error: String = ""


func _tmp_path() -> String:
	return path.get_base_dir().path_join("save.tmp")


## Hay un guardado cargable (existe, parsea, version soportada). Si no, `last_error` dice por que.
func has_save() -> bool:
	return not _read().is_empty()


func save_game() -> bool:
	var data: Dictionary = SaveCodec.encode(GameState.player, int(Time.get_unix_time_from_system()))
	var tmp: String = _tmp_path()
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		last_error = "no se pudo escribir %s" % tmp
		saved.emit(false)
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	var dir: DirAccess = DirAccess.open(path.get_base_dir())
	var ok: bool = dir != null and dir.rename(tmp, path) == OK
	if not ok and dir != null:
		# Algunas plataformas no sobrescriben con rename: borrar y reintentar.
		dir.remove(path.get_file())
		ok = dir.rename(tmp, path) == OK
	last_error = "" if ok else "no se pudo renombrar el guardado"
	saved.emit(ok)
	return ok


func load_game() -> bool:
	var d: Dictionary = _read()
	if d.is_empty():
		return false
	GameState.from_dict(d["player"])
	return true


func delete_save() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


## Lee, migra y valida. {} si falla (y deja el motivo en last_error). No borra nada.
func _read() -> Dictionary:
	last_error = ""
	if not FileAccess.file_exists(path):
		last_error = "sin guardado"
		return {}
	var json := JSON.new()  # parse() no escribe errores en el log (guardado corrupto = caso normal)
	var parsed: Variant = json.data if json.parse(FileAccess.get_file_as_string(path)) == OK else null
	if not (parsed is Dictionary):
		last_error = "guardado corrupto"
		return {}
	var d: Dictionary = SaveCodec.migrate(parsed, DataDB.balance(&"calendar"))
	var errs: PackedStringArray = SaveCodec.validate(d)
	if not errs.is_empty():
		last_error = "guardado no valido: %s" % ", ".join(errs)
		return {}
	return d
