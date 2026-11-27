extends SceneTree
## Escribe las acciones de entrada en project.godot (godot --headless -s tools/setup_input.gd).
## move_*, a, b, menu, run + Z en ui_accept y X en ui_cancel.


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


func _btn(b: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	return e


func _axis(a: JoyAxis, v: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	return e


func _put(action: String, events: Array, deadzone: float = 0.5) -> void:
	ProjectSettings.set_setting("input/" + action, {"deadzone": deadzone, "events": events})


func _init() -> void:
	_put("move_up", [_key(KEY_UP), _key(KEY_W), _btn(JOY_BUTTON_DPAD_UP), _axis(JOY_AXIS_LEFT_Y, -1.0)])
	_put("move_down", [_key(KEY_DOWN), _key(KEY_S), _btn(JOY_BUTTON_DPAD_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0)])
	_put("move_left", [_key(KEY_LEFT), _key(KEY_A), _btn(JOY_BUTTON_DPAD_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_put("move_right", [_key(KEY_RIGHT), _key(KEY_D), _btn(JOY_BUTTON_DPAD_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0)])
	_put("a", [_key(KEY_Z), _key(KEY_SPACE), _btn(JOY_BUTTON_A)])
	_put("b", [_key(KEY_X), _key(KEY_BACKSPACE), _btn(JOY_BUTTON_B)])
	_put("menu", [_key(KEY_ENTER), _key(KEY_ESCAPE), _key(KEY_C), _btn(JOY_BUTTON_START)])
	_put("run", [_key(KEY_SHIFT)])
	for pair: Array in [["ui_accept", KEY_Z], ["ui_cancel", KEY_X]]:
		var evs: Array = InputMap.action_get_events(pair[0]).duplicate()
		evs.append(_key(pair[1]))
		_put(pair[0], evs)
	print("save: ", ProjectSettings.save())
	quit()
