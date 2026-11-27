extends Node
## Autoload SceneRouter: navegacion simple entre escenas con argumentos.

const SCENES: Dictionary = {
	&"title": "res://src/ui/title.tscn",
	&"class_select": "res://src/ui/class_select.tscn",
	&"starter_select": "res://src/ui/starter_select.tscn",
	&"hub": "res://src/ui/hub.tscn",
	&"overworld": "res://src/overworld/overworld.tscn",
	&"team_view": "res://src/ui/team_view.tscn",
	&"team_picker": "res://src/ui/team_picker.tscn",
	&"bag": "res://src/ui/bag.tscn",
	&"pc": "res://src/ui/pc.tscn",
	&"debug_options": "res://src/ui/debug_options.tscn",
	&"battle": "res://src/battle/ui/battle_scene.tscn",
}

## En tests: no cambia de escena, solo registra el destino.
var dry_run: bool = false
var last_scene: StringName = &""
var last_args: Dictionary = {}
var _args: Dictionary = {}


func goto(scene: StringName, args: Dictionary = {}) -> void:
	last_scene = scene
	last_args = args
	_args = args
	if dry_run:
		return
	assert(SCENES.has(scene), "escena desconocida: %s" % scene)
	get_tree().change_scene_to_file(String(SCENES[scene]))


func set_args(args: Dictionary) -> void:
	_args = args


## Devuelve los argumentos del ultimo goto y los consume.
func take_args() -> Dictionary:
	var a: Dictionary = _args
	_args = {}
	return a


## Vuelve a la escena indicada en `return_to` del ultimo goto, o a `fallback`.
func go_back(fallback: StringName) -> void:
	var target: StringName = StringName(last_args.get("return_to", fallback))
	goto(target if SCENES.has(target) else fallback)
