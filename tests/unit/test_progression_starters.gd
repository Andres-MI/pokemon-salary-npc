extends GutTest
## Los iniciales de todas las clases empiezan con algún movimiento de daño.

const STARTER_LEVEL := 5


func test_all_class_starters_have_damaging_move() -> void:
	var db: GameData = DataDB.data
	for c: Dictionary in db.classes():
		for st: String in c["starters"]:
			var moves := Progression.initial_moves(StringName(st), STARTER_LEVEL, db)
			var ok := false
			for m: StringName in moves:
				var mv: Dictionary = db.move(m)
				if (mv.get("power") != null and int(mv["power"]) > 0) or mv.get("fixed_damage") != null:
					ok = true
			assert_true(ok, "%s (%s) sin movimiento de daño: %s" % [st, c["id"], moves])
