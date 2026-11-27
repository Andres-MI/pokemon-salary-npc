extends GutTest
## Ledger y PlayerState.add_money: unico punto de cambio de dinero.

var db: GameData = GameData.from_disk()


func test_record_totals_and_close_day() -> void:
	var l := Ledger.new()
	l.record(100, &"prize")
	l.record(-30, &"shop", "potion")
	l.record(50, &"prize")
	l.record(0, &"other")
	assert_eq(l.entries.size(), 3, "los 0 no se anotan")
	assert_eq(l.totals(), {"prize": 150, "shop": -30})
	var s: Dictionary = l.close_day(1)
	assert_eq(s["net"], 120)
	assert_eq(s["day"], 0)
	assert_eq((s["entries"] as Array).size(), 3)
	assert_true(l.entries.is_empty())
	assert_eq(l.day, 1)


func test_round_trip() -> void:
	var l := Ledger.new()
	l.day = 3
	l.record(-5, &"center")
	var r: Ledger = Ledger.from_dict(JSON.parse_string(JSON.stringify(l.to_dict())))
	assert_eq(r.to_dict(), l.to_dict())


func test_add_money_records_and_never_goes_negative() -> void:
	var p := PlayerState.new()
	assert_true(p.add_money(100, &"prize"))
	assert_false(p.add_money(-101, &"shop"))
	assert_eq(p.money, 100)
	assert_true(p.add_money(-40, &"shop", "x"))
	assert_eq(p.ledger.totals(), {"prize": 100, "shop": -40})


func test_new_game_start_kit_goes_through_ledger() -> void:
	var p: PlayerState = PlayerState.new_game(db, &"bug_catcher", &"f", &"caterpie", TestFixtures.rng(1))
	assert_eq(p.money, 1000)
	assert_eq(p.ledger.net(), 1000)


func test_battle_center_shop_go_through_ledger() -> void:
	var p: PlayerState = PlayerState.new_game(db, &"bug_catcher", &"f", &"caterpie", TestFixtures.rng(1), false)
	p.money = 1000
	var st := BattleState.new()
	st.is_wild = false
	st.prize_money = 200
	st.outcome = BattleState.Outcome.WIN
	BattleOutcome.apply(st, p)
	st.outcome = BattleState.Outcome.LOSE
	st.fine_pct = 10
	BattleOutcome.apply(st, p)
	PokeCenter.visit(p, db.battle_cfg())
	Shop.buy(p, &"potion", 1, 100)
	var t: Dictionary = p.ledger.totals()
	assert_eq(t["prize"], 200)
	assert_eq(t["fine"], -120)
	assert_eq(t["center"], -50)
	assert_eq(t["shop"], -100)
	assert_eq(p.ledger.net(), p.money - 1000)


func test_no_source_file_mutates_money_directly() -> void:
	var bad: PackedStringArray = []
	_scan("res://src", bad)
	assert_eq(bad, PackedStringArray(), "solo PlayerState.add_money toca money")


func _scan(dir: String, bad: PackedStringArray) -> void:
	for d: String in DirAccess.get_directories_at(dir):
		_scan(dir + "/" + d, bad)
	var rx := RegEx.new()
	rx.compile("\\bmoney\\s*(\\+=|-=|=[^=])")
	for f: String in DirAccess.get_files_at(dir):
		if not f.ends_with(".gd") or (dir + "/" + f) == "res://src/core/player_state.gd":
			continue
		var n: int = 0
		for line: String in FileAccess.get_file_as_string(dir + "/" + f).split("\n"):
			n += 1
			if line.strip_edges().begins_with("#"):
				continue
			var m: RegExMatch = rx.search(line)
			if m != null and not line.contains("var money") and not line.contains(".money ==") and not line.contains("\"money\""):
				bad.append("%s/%s:%d %s" % [dir, f, n, line.strip_edges()])
