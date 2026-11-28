extends GutTest
## Todos los data/maps reales: cargan sin errores, warps validos y simetricos, sprites existentes.



func test_legend_entries_point_inside_their_png() -> void:
	var legend: Dictionary = MapData.load_legend()
	for c: String in legend["chars"]:
		var e: Dictionary = legend["chars"][c]
		if not e.has("ts"):
			continue
		assert_true(legend["tilesets"].has(e["ts"]), "tileset de '%s'" % c)
		var tex: Texture2D = load(String(legend["root"]) + String(legend["tilesets"][e["ts"]])) as Texture2D
		assert_not_null(tex, "hoja de '%s'" % c)
		var sz: Vector2i = LegendEntry.size_of(e)
		for dy: int in sz.y:
			for dx: int in sz.x:
				var a: Vector2i = LegendEntry.atlas_at(e, dx, dy)
				if a.x >= 0:
					assert_true((a.x + 1) * 16 <= tex.get_width() and (a.y + 1) * 16 <= tex.get_height(), "atlas de '%s' dentro del PNG" % c)
		if e.has("under"):
			assert_true(legend["chars"].has(e["under"]), "under de '%s'" % c)


func test_start_map_exists_and_spawn_is_walkable() -> void:
	var st: Dictionary = DataDB.balance(&"overworld")["start"]
	var m: MapData = MapData.load_map(StringName(st["map"]))
	assert_eq(m.errors.size(), 0, str(m.errors))
	assert_false(m.is_solid(Vector2i(int(st["cell"][0]), int(st["cell"][1]))))


func test_all_maps_load_and_warps_are_valid_and_symmetric() -> void:
	var ids: Array[String] = MapData.map_ids()
	assert_gt(ids.size(), 0)
	for id: String in ids:
		var m: MapData = MapData.load_map(StringName(id))
		assert_eq(m.errors.size(), 0, "%s: %s" % [id, m.errors])
		assert_eq(String(m.id), id, "el id coincide con el fichero")
		if m.encounter_zone != &"":
			assert_false(DataDB.encounters(m.encounter_zone).is_empty(), "%s: zona de encuentros" % id)
		for w: Dictionary in m.warps:
			var to: String = String(w["to"])
			assert_true(MapData.map_exists(StringName(to)), "%s: warp a mapa inexistente %s" % [id, to])
			var dest: MapData = MapData.load_map(StringName(to))
			var at: Vector2i = MapData.cell_of(w["to_at"])
			assert_true(dest.in_bounds(at) and not dest.is_solid(at), "%s -> %s: casilla destino transitable" % [id, to])
			var back: bool = false
			for dw: Dictionary in dest.warps:
				if String(dw["to"]) == id:
					back = true
			assert_true(back, "%s -> %s: falta el regreso" % [id, to])
		for group: Array in [m.npcs, m.trainers, m.items]:
			for e: Dictionary in group:
				var at: Vector2i = MapData.cell_of(e["at"])
				assert_false(m.is_solid(at), "%s/%s: spawn en solido" % [id, e.get("id", "?")])
				if e.has("sprite"):
					assert_true(ResourceLoader.exists(CharFrames.sprite_path(String(e["sprite"]))), "%s: sprite %s" % [id, e["sprite"]])


func test_all_classes_have_existing_sprites() -> void:
	for c: Dictionary in DataDB.classes():
		for g: String in ["m", "f"]:
			var n: String = String(c.get("sprite", {}).get(g, ""))
			assert_true(n != "" and ResourceLoader.exists(CharFrames.sprite_path(n)), "%s %s" % [c["id"], g])


# ---------------------------------------------------------------- textos, scripts y datos referenciados

func _check_text(table: Dictionary, id: String, where: String) -> void:
	assert_true(table.has(id) and id != "" and not id.begins_with("_"), "%s: dialogo inexistente '%s'" % [where, id])


func _script_cmds_ok(m: MapData, script_name: String, where: String, table: Dictionary) -> void:
	if script_name.begins_with(ExamNpcScript.PREFIX):  # lo genera el codigo desde data/exam/exam.json
		var shift_id: String = script_name.trim_prefix(ExamNpcScript.PREFIX)
		assert_eq(shift_id, String(DataDB.data.exam().get("shift_id", "")), "%s: turno de examen existente" % where)
		return
	if GymScript.is_gym(script_name):  # los genera GymScript (ver test_gym_script)
		assert_true([GymScript.DESK, GymScript.SIGN].has(script_name) or script_name.begins_with("gym:helper:"), "%s: script del gimnasio '%s'" % [where, script_name])
		return
	assert_true(m.scripts.has(script_name), "%s: script inexistente '%s'" % [where, script_name])
	var cmds: Array = m.scripts.get(script_name, [])
	var labels: Array[String] = []
	for c: Dictionary in cmds:
		if String(c.get("cmd", "")) == "label":
			labels.append(String(c["name"]))
	for c: Dictionary in cmds:
		var cmd: String = String(c.get("cmd", ""))
		assert_true(["say", "ask", "move", "face", "wait", "battle", "set_flag", "if_flag", "if_won", "if_lost", "goto", "label",
			"give_item", "money", "reputation", "heal", "shop", "pc", "warp", "hide", "start_kit", "alert", "approach",
			"if_money", "if_period", "rent_info", "rent", "sleep", "mc_say", "mc_board"].has(cmd),
			"%s/%s: comando desconocido '%s'" % [m.id, script_name, cmd])
		if c.has("text"):
			_check_text(table, String(c["text"]), "%s/%s" % [m.id, script_name])
		for k: String in ["goto", "yes", "no"]:
			if c.has(k) and String(c[k]) != "":
				assert_true(labels.has(String(c[k])), "%s/%s: etiqueta '%s' inexistente" % [m.id, script_name, c[k]])
		if cmd == "shop":
			assert_false(DataDB.data.shop(StringName(c["shop"])).is_empty(), "tienda %s" % c["shop"])
		if cmd == "battle":
			assert_false(DataDB.trainer(StringName(c["trainer"])).is_empty(), "entrenador %s" % c["trainer"])
		if cmd == "give_item":
			assert_false(DataDB.item(StringName(c["item"])).is_empty())


func test_all_referenced_dialogues_scripts_and_data_exist() -> void:
	var table: Dictionary = DataDB.data.world_text()
	assert_gt(DialogueText.ids(table).size(), 40)
	for id: String in MapData.map_ids():
		var m: MapData = MapData.load_map(StringName(id))
		for n: Dictionary in m.npcs:
			var w: String = "%s/%s" % [id, n["id"]]
			if String(n.get("talk", "")) != "":
				_check_text(table, String(n["talk"]), w)
			if String(n.get("script", "")) != "":
				_script_cmds_ok(m, String(n["script"]), w, table)
			if String(n.get("talk", "")) == "" and String(n.get("script", "")) == "":
				fail_test("%s: NPC sin talk ni script" % w)
		for s: Dictionary in m.signs:
			if String(s.get("script", "")) != "":
				_script_cmds_ok(m, String(s["script"]), "%s/cartel" % id, table)
			else:
				_check_text(table, String(s.get("text", "")), "%s/cartel" % id)
		for t: Dictionary in m.trainers:
			var w: String = "%s/%s" % [id, t["id"]]
			for k: String in ["before", "defeat", "after"]:
				_check_text(table, String(t.get(k, "")), "%s.%s" % [w, k])
			assert_false(DataDB.trainer(StringName(t["trainer"])).is_empty(), "%s: datos del entrenador" % w)
			assert_gt(int(t.get("sight", 0)), 0)
		for it: Dictionary in m.items:
			assert_false(DataDB.item(StringName(it["item"])).is_empty(), "%s: objeto %s" % [id, it["item"]])
		for tr: Dictionary in m.triggers:
			_script_cmds_ok(m, String(tr["script"]), "%s/trigger" % id, table)
		for k: String in m.scripts:
			_script_cmds_ok(m, k, "%s/script" % id, table)


func test_dialogue_ids_used_by_ui_exist() -> void:
	var table: Dictionary = DataDB.data.dialogue(&"overworld_es")
	for id: String in ["dlg_guardado", "dlg_confirmar_guardar", "dlg_confirmar_nueva_partida", "dlg_confirmar_salir",
			"dlg_enfermera_cobro", "dlg_enfermera_curando", "dlg_enfermera_sin_dinero", "dlg_dependiente_comprar",
			"dlg_dependiente_compra_ok", "dlg_dependiente_falta_dinero", "dlg_objeto_encontrado", "dlg_madre_inicio"]:
		_check_text(table, id, "UI")


func test_centers_have_a_walkable_respawn_cell() -> void:
	var found: int = 0
	for id: String in MapData.map_ids():
		var m: MapData = MapData.load_map(StringName(id))
		if m.respawn_at.x > -9000:
			found += 1
			assert_true(m.in_bounds(m.respawn_at) and not m.is_solid(m.respawn_at), id)
	assert_gt(found, 0)


func test_tutorial_gate_blocks_north_exit_until_free_movement() -> void:
	# Sin licencia el agente ocupa la unica casilla del pasillo norte y su trigger devuelve al jugador.
	var m: MapData = MapData.load_map(&"pueblo")
	var gate: Dictionary = {}
	for n: Dictionary in m.npcs:
		if String(n.get("hide_if_flag", "")) == "free_movement":
			gate = n
	assert_false(gate.is_empty())
	var w := WorldState.new()
	var grid := MapGrid.new(m)
	grid.place(StringName(gate["id"]), MapData.cell_of(gate["at"]))
	var exit_cell: Vector2i = MapData.cell_of(m.warps.back()["at"])
	var reach: Dictionary = _flood(m, grid, Vector2i(14, 17))
	assert_false(reach.has(exit_cell), "sin licencia: el paso norte no se alcanza")
	var step: Vector2i = MapData.cell_of(gate["at"]) + Vector2i(0, 1)
	assert_eq(StepResolver.resolve(m, grid, w, step, {}, RandomNumberGenerator.new())["kind"], StepResolver.Kind.SCRIPT)
	w.set_flag("free_movement")
	grid.remove(StringName(gate["id"]))  # el agente se retira con la licencia
	assert_eq(StepResolver.resolve(m, grid, w, step, {}, RandomNumberGenerator.new())["kind"], StepResolver.Kind.NONE)
	assert_true(_flood(m, grid, Vector2i(14, 17)).has(exit_cell), "con licencia: se alcanza")


func _flood(m: MapData, grid: MapGrid, start: Vector2i) -> Dictionary:
	var seen: Dictionary = {start: true}
	var q: Array[Vector2i] = [start]
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for v: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n: Vector2i = c + v
			if not seen.has(n) and grid.can_enter(n):
				seen[n] = true
				q.append(n)
	return seen


func test_route_is_connected_and_trainers_are_reachable() -> void:
	var m: MapData = MapData.load_map(&"ruta3")
	var grid := MapGrid.new(m)
	var reach: Dictionary = _flood(m, grid, Vector2i(10, 38))
	for t: Dictionary in m.trainers:
		var at: Vector2i = MapData.cell_of(t["at"])
		var near: bool = false
		for v: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			near = near or reach.has(at + v)
		assert_true(near, "entrenador %s alcanzable" % t["id"])
	for it: Dictionary in m.items:
		assert_true(reach.has(MapData.cell_of(it["at"])), "objeto %s alcanzable" % it["id"])
	assert_true(reach.has(Vector2i(10, 3)), "el paso del Elegido se alcanza")
	# Cada entrenador cruza el camino: su linea de vision toca una casilla alcanzable del camino.
	for t: Dictionary in m.trainers:
		var f: Vector2i = Dir.vec(Dir.from_variant(t["facing"]))
		var seen_any: bool = false
		for i: int in range(1, int(t["sight"]) + 1):
			seen_any = seen_any or reach.has(MapData.cell_of(t["at"]) + f * i)
		assert_true(seen_any, "%s ve alguna casilla transitable" % t["id"])


# ---------------------------------------------------------------- fase 3: ayuntamiento, sala, almazara, cama

func test_locked_warps_have_flag_text_and_the_room_cells_are_walkable() -> void:
	var table: Dictionary = DataDB.data.world_text()
	var locked: int = 0
	for id: String in MapData.map_ids():
		var m: MapData = MapData.load_map(StringName(id))
		for w: Dictionary in m.warps:
			if w.has("if_flag"):
				locked += 1
				_check_text(table, String(w.get("locked_text", "")), "%s: warp con candado" % id)
	assert_gte(locked, 2, "almazara y sala de examen")
	var exam: Dictionary = DataDB.data.exam()
	var room: MapData = MapData.load_map(StringName(exam["room"]["map"]))
	var back: Dictionary = exam["room"]["leave"]
	var home: MapData = MapData.load_map(StringName(back["map"]))
	assert_eq(room.errors.size() + home.errors.size(), 0)
	for c: Array in [exam["room"]["at"], exam["room"]["aspirant_at"]]:
		assert_false(room.is_solid(MapData.cell_of(c)), "casilla de la sala")
	assert_false(home.is_solid(MapData.cell_of(back["at"])), "casilla frente al Jefe")
	var boss: Vector2i = MapData.cell_of(back["at"]) + Vector2i(0, -1)
	var has_boss: bool = false
	for n: Dictionary in home.npcs:
		has_boss = has_boss or (MapData.cell_of(n["at"]) == boss and String(n.get("script", "")).begins_with(ExamNpcScript.PREFIX))
	assert_true(has_boss, "el Jefe esta justo encima del punto de regreso")
	assert_false(room.outdoor)


func test_pueblo_new_buildings_are_reachable_and_outdoor_flags_are_right() -> void:
	var m: MapData = MapData.load_map(&"pueblo")
	assert_true(m.outdoor)
	var grid := MapGrid.new(m)
	var reach: Dictionary = _flood(m, grid, Vector2i(14, 3))
	var dests: Array[String] = []
	for w: Dictionary in m.warps:
		dests.append(String(w["to"]))
		if String(w["to"]) != "ruta3":
			var at: Vector2i = MapData.cell_of(w["at"])
			var near: bool = false
			for v: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				near = near or reach.has(at + v)
			assert_true(near, "puerta a %s alcanzable" % w["to"])
	assert_true(dests.has("ayuntamiento") and dests.has("almazara"))
	for id: String in ["ayuntamiento", "ayuntamiento_sala", "almazara", "casa"]:
		assert_false(MapData.load_map(StringName(id)).outdoor, id)
	for n: Dictionary in m.npcs:
		if String(n["id"]) == "agente_inmo":
			var at: Vector2i = MapData.cell_of(n["at"])
			var near: bool = false
			for v: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				near = near or reach.has(at + v)
			assert_true(near, "se puede hablar con el agente")


func test_home_has_a_bed_you_can_reach() -> void:
	var m: MapData = MapData.load_map(&"casa")
	var home: Dictionary = DataDB.balance(&"overworld")["home"]
	assert_eq(String(home["map"]), "casa")
	var spot: Vector2i = MapData.cell_of(home["cell"])
	assert_false(m.is_solid(spot))
	var beds: int = 0
	for s: Dictionary in m.signs:
		if String(s.get("script", "")) == "cama":
			beds += 1
			assert_true(m.is_solid(MapData.cell_of(s["at"])), "la cama es solida")
	assert_gte(beds, 2)
	var grid := MapGrid.new(m)
	var reach: Dictionary = _flood(m, grid, Vector2i(4, 7))
	assert_true(reach.has(spot), "el punto de despertar se alcanza desde la puerta")
