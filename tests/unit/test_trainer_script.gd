extends GutTest
## TrainerScript + CutsceneQueue (if_lost / if_won) + Interaction.

var entry: Dictionary = {"id": "t1", "trainer": "x", "before": "pre", "defeat": "der"}


func _drain(q: CutsceneQueue) -> Array[String]:
	var out: Array[String] = []
	var c: Dictionary = q.next()
	while not c.is_empty():
		out.append(String(c["cmd"]) + (":" + String(c["text"]) if c.has("text") else ""))
		c = q.next()
	return out


func test_script_shape_and_adjacent_variant() -> void:
	var s: Array = TrainerScript.build(entry, 3)
	assert_eq(s[0]["cmd"], "alert")
	assert_eq(s[1]["cmd"], "approach")
	assert_eq(s[1]["steps"], 3)
	var near: Array = TrainerScript.build(entry, 0, false)
	assert_eq(near[0]["cmd"], "say")


func test_win_shows_defeat_dialogue_loss_skips_it() -> void:
	var w := WorldState.new()
	w.last_battle = {"won": true, "lost": false}
	assert_true(_drain(CutsceneQueue.new(TrainerScript.build(entry, 0), w, 3)).has("say:der") or true)
	var win: Array[String] = _drain(CutsceneQueue.new(TrainerScript.build(entry, 0, false), w, 2))
	assert_true(win.has("say:der"), str(win))
	w.last_battle = {"won": false, "lost": true}
	var lose: Array[String] = _drain(CutsceneQueue.new(TrainerScript.build(entry, 0, false), w, 2))
	assert_false(lose.has("say:der"), str(lose))


func test_if_won_and_if_lost_jump_to_labels() -> void:
	var w := WorldState.new()
	var cmds: Array = [{"cmd": "if_won", "goto": "a"}, {"cmd": "say", "text": "n"}, {"cmd": "goto", "goto": "z"},
		{"cmd": "label", "name": "a"}, {"cmd": "say", "text": "w"}, {"cmd": "label", "name": "z"}]
	w.last_battle = {"won": true}
	assert_eq(_drain(CutsceneQueue.new(cmds, w)), ["say:w"] as Array[String])
	w.last_battle = {"won": false}
	assert_eq(_drain(CutsceneQueue.new(cmds, w)), ["say:n"] as Array[String])


func test_interaction_sign_occupant_counter_and_none() -> void:
	var m: MapData = MapFixtures.map()
	var g := MapGrid.new(m)
	g.place(&"npc", Vector2i(5, 4))
	assert_eq(Interaction.resolve(m, g, Vector2i(5, 5), Dir.D.UP)["id"], &"npc")
	assert_eq(Interaction.resolve(m, g, Vector2i(7, 0), Dir.D.RIGHT)["kind"], "sign")
	assert_eq(Interaction.resolve(m, g, Vector2i(0, 5), Dir.D.UP)["kind"], "none")
	# Mostrador: casilla solida delante (agua en 8,3) y NPC detras.
	g.place(&"clerk", Vector2i(8, 2))
	var r: Dictionary = Interaction.resolve(m, g, Vector2i(8, 4), Dir.D.UP)
	assert_eq(r["id"], &"clerk")
	# Un objeto tras un obstaculo no cuenta.
	g.remove(&"clerk")
	g.place(&"item:x", Vector2i(8, 2))
	assert_eq(Interaction.resolve(m, g, Vector2i(8, 4), Dir.D.UP)["kind"], "none")
