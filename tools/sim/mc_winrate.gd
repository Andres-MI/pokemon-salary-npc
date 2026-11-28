extends SceneTree
## Simulador de balance de Elegidos/MC con el motor real, sin autoloads ni nodos. Ver tools/sim/README.md.
## godot --headless -s tools/sim/mc_winrate.gd -- --n 500 --seed 1 --archetypes all --levels 10,20,30 --limit 3

func _init() -> void:
	var args: Dictionary = _parse(OS.get_cmdline_user_args())
	var db: GameData = GameData.from_disk()
	var opts: Dictionary = {
		"n": int(args.get("n", "100")), "seed": int(args.get("seed", "1")), "limit": int(args.get("limit", "3")),
		"levels": _ints(String(args.get("levels", "10,20,30"))),
		"streaks": _ints(String(args.get("streak", "0"))),
		"medals": _ints("1,2,3,4,5,6,7") if String(args.get("medals", "all")) == "all" else _ints(String(args["medals"])),
		"profiles": String(args.get("profile", "prepared")).split(","),
		"archetypes": db.mc_ids() if String(args.get("archetypes", "all")) == "all" else Array(String(args["archetypes"]).split(","))}
	if args.has("max-turns"):
		opts["max_turns"] = int(args["max-turns"])
	var res: Dictionary = McDuelSim.run(db, opts)
	res["opts"] = opts
	print(JSON.stringify(res))
	quit()


func _parse(argv: PackedStringArray) -> Dictionary:
	var out: Dictionary = {}
	var i: int = 0
	while i < argv.size():
		if argv[i].begins_with("--"):
			var key: String = argv[i].substr(2)
			if i + 1 < argv.size() and not argv[i + 1].begins_with("--"):
				out[key] = argv[i + 1]
				i += 1
			else:
				out[key] = "true"
		i += 1
	return out


func _ints(csv: String) -> Array:
	var out: Array = []
	for p: String in csv.split(","):
		if p.strip_edges().is_valid_int():
			out.append(p.strip_edges().to_int())
	return out
