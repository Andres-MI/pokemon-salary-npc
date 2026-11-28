extends SceneTree
## Simulador de balance del gimnasio con el motor real, sin autoloads ni nodos. Ver tools/sim/README.md.
## godot --headless -s tools/sim/gym_day.gd -- --days 30 --seed 1 --rep 0,25,50 --helpers becario --upgrades goteras --level 15

func _init() -> void:
	var args: Dictionary = _parse(OS.get_cmdline_user_args())
	var db: GameData = GameData.from_disk()
	var opts: Dictionary = {"days": int(args.get("days", "30")), "seed": int(args.get("seed", "1")),
		"reputations": _ints(String(args.get("rep", "0,25,50"))), "level": int(args.get("level", "15")),
		"helpers": _strs(String(args.get("helpers", ""))), "upgrades": _strs(String(args.get("upgrades", ""))),
		"open_days": int(args.get("open-days", "5")), "leader_profile": String(args.get("profile", "prepared"))}
	if args.has("type"):
		opts["type"] = String(args["type"])
	if args.has("leader-win-rate"):
		opts["leader_win_rate"] = float(args["leader-win-rate"])
	var res: Dictionary = GymDaySim.run_many(db, opts)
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


func _strs(csv: String) -> Array:
	var out: Array = []
	for p: String in csv.split(","):
		if p.strip_edges() != "":
			out.append(p.strip_edges())
	return out
