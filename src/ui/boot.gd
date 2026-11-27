extends Control
## Escena de arranque provisional (fase 0): comprueba que los datos cargan.


func _ready() -> void:
	var text := FileAccess.get_file_as_string("res://data/classes.json")
	var classes: Array = JSON.parse_string(text)["classes"] if text != "" else []
	$Label.text = "Ruta 3\nfase 0\n\n%d clases cargadas" % classes.size()
