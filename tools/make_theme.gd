extends SceneTree
## Regenera src/ui/theme.tres desde UITheme.build():  godot --headless -s tools/make_theme.gd


func _init() -> void:
	var err: int = ResourceSaver.save(UITheme.build(), "res://src/ui/theme.tres")
	print("theme.tres guardado: ", err)
	quit()
