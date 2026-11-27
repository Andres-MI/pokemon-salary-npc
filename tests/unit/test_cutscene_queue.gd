extends GutTest
## CutsceneQueue: set_flag, if_flag, goto, label, reanudar por indice.


func _drain(q: CutsceneQueue) -> Array[String]:
	var out: Array[String] = []
	var c: Dictionary = q.next()
	while not c.is_empty():
		out.append(String(c["cmd"]))
		c = q.next()
	return out


func test_returns_only_node_commands_and_sets_flags() -> void:
	var w := WorldState.new()
	var q := CutsceneQueue.new([{"cmd": "say"}, {"cmd": "set_flag", "flag": "f"}, {"cmd": "battle"}], w)
	assert_eq(_drain(q), ["say", "battle"])
	assert_true(w.has_flag("f"))
	assert_true(q.is_done())


func test_if_flag_and_goto_with_labels() -> void:
	var w := WorldState.new()
	var cmds: Array = [{"cmd": "if_flag", "flag": "f", "goto": "fin"}, {"cmd": "say"}, {"cmd": "goto", "goto": "fin"},
		{"cmd": "give_item"}, {"cmd": "label", "name": "fin"}, {"cmd": "heal"}]
	assert_eq(_drain(CutsceneQueue.new(cmds, w)), ["say", "heal"], "sin flag: say y salta a fin")
	w.set_flag("f")
	assert_eq(_drain(CutsceneQueue.new(cmds, w)), ["heal"], "con flag: salta directo")


func test_resume_by_index() -> void:
	var w := WorldState.new()
	var cmds: Array = [{"cmd": "say"}, {"cmd": "battle"}, {"cmd": "heal"}]
	var q := CutsceneQueue.new(cmds, w)
	q.next()
	assert_eq(String(q.next()["cmd"]), "battle")
	var resumed := CutsceneQueue.new(cmds, w, q.index)
	assert_eq(_drain(resumed), ["heal"])


func test_ask_jump_and_errors() -> void:
	var w := WorldState.new()
	var cmds: Array = [{"cmd": "ask"}, {"cmd": "say"}, {"cmd": "label", "name": "b"}, {"cmd": "heal"}]
	var q := CutsceneQueue.new(cmds, w)
	assert_eq(String(q.next()["cmd"]), "ask")
	q.jump("b")
	assert_eq(_drain(q), ["heal"])
	var bad := CutsceneQueue.new([{"cmd": "goto", "goto": "nada"}, {"cmd": "say"}], w)
	assert_true(bad.next().is_empty())
	assert_eq(bad.errors.size(), 1)
	var loop := CutsceneQueue.new([{"cmd": "label", "name": "a"}, {"cmd": "goto", "goto": "a"}], w)
	assert_true(loop.next().is_empty(), "bucle infinito cortado")
	assert_gt(loop.errors.size(), 0)
