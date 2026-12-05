extends GutTest
## Criterio 14 (logica): claves por fase/medallas, variantes estables, titulares ordenados y limitados, historial.

var db: GameData = GameData.from_disk()
var texts: Dictionary = db.world_text()


func test_news_and_rumor_keys_follow_phase_and_medals() -> void:
	assert_eq(McNews.news_key(&"arriving", 0), &"dlg_news_llegada")
	assert_eq(McNews.news_key(&"touring", 1), &"dlg_news_medalla_1_3")
	assert_eq(McNews.news_key(&"touring", 3), &"dlg_news_medalla_1_3")
	assert_eq(McNews.news_key(&"touring", 4), &"dlg_news_medalla_4_7")
	assert_eq(McNews.news_key(&"hesperia", 8), &"dlg_news_hesperia")
	assert_eq(McNews.news_key(&"liga", 8), &"dlg_news_liga")
	assert_eq(McNews.news_key(&"crowned", 8), &"dlg_news_coronado")
	assert_eq(McNews.rumor_key(&"arriving", 0), &"dlg_rumor_0")
	assert_eq(McNews.rumor_key(&"touring", 2), &"dlg_rumor_1_3")
	assert_eq(McNews.rumor_key(&"touring", 6), &"dlg_rumor_4_7")
	assert_eq(McNews.rumor_key(&"hesperia", 8), &"dlg_rumor_8")
	assert_eq(McNews.rumor_key(&"liga", 8), &"dlg_rumor_liga")
	assert_eq(McNews.rumor_key(&"crowned", 8), &"dlg_rumor_campeon")


func test_all_keys_exist_in_dialogue() -> void:
	var s: McState = McState.new_seeded(1)
	for cday: int in 21:
		var info: Dictionary = McSimulation.cycle_info(s, db, cday)
		assert_true(texts.has(String(McNews.news_key(info["phase"], info["medals"]))), "news cday %d" % cday)
		assert_true(texts.has(String(McNews.rumor_key(info["phase"], info["medals"]))), "rumor cday %d" % cday)


func test_variants_and_stable_pick() -> void:
	var v: Array[StringName] = McNews.variants(texts, &"dlg_news_llegada")
	assert_eq(v.size(), 3)
	assert_eq(v[0], &"dlg_news_llegada")
	for d: int in 10:
		assert_eq(McNews.pick(texts, &"dlg_news_llegada", 5, d), McNews.pick(texts, &"dlg_news_llegada", 5, d))
		assert_true(v.has(McNews.pick(texts, &"dlg_news_llegada", 5, d)))
	assert_eq(McNews.pick({}, &"zzz", 1, 1), &"zzz")


func test_headlines_newest_first_limited() -> void:
	var s: McState = McState.new_seeded(1)
	var h: Array[Dictionary] = McNews.headlines(s, db, 12, texts, 3)
	assert_eq(h.size(), 3)
	assert_eq(h[0]["day"], 11, "medalla 6 el dia 11")
	assert_eq(h[1]["day"], 9)
	assert_eq(h[2]["day"], 7)
	assert_eq(h[0]["vars"]["badges"], 6)
	assert_eq(h[0]["vars"]["day"], 12)
	assert_eq(h[0]["vars"]["name"], "el de la gorra")
	assert_eq(h, McNews.headlines(s, db, 12, texts, 3), "determinista")
	var all: Array[Dictionary] = McNews.headlines(s, db, 20, texts, 50)
	assert_eq(all[0]["day"], 20)
	assert_eq(all.size(), 11, "llegada + 7 medallas + hesperia + liga + coronacion")
	assert_eq(McNews.headlines(s, db, 12, texts, 0).size(), 0)


func test_status_matches_medals_and_cday() -> void:
	var s: McState = McState.new_seeded(1)
	for cday: int in 21:
		var info: Dictionary = McSimulation.cycle_info(s, db, cday)
		var st: Dictionary = McNews.status(info)
		assert_eq(st["badges"], ElegidoSchedule.medals(db.elegidos_schedule(), cday))
		assert_eq(st["day"], cday + 1)
		assert_eq(st["crowned"], cday == 20)


func test_history_rows_count_wins() -> void:
	var s: McState = McState.new_seeded(1)
	s.history = [{"cycle": 0, "archetype": "elegido", "name": "x", "medals": 8, "crowned": true,
		"results": {"c0:ruta3:2": "win", "c0:ruta3:6": "loss", "c0:ruta3:10": "missed"}}]
	var rows: Array[Dictionary] = McNews.history_rows(s)
	assert_eq(rows.size(), 1)
	assert_eq(rows[0]["wins"], 1)
	assert_eq(rows[0]["results"].size(), 3)
	assert_eq(rows[0]["results"][0]["result"], "win")
