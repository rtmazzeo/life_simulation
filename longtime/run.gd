extends SceneTree
## godot --headless -s longtime/run.gd -- --years=200000 --seed=1 --soot=1 --path=1 --out=results/patogenos

func _init() -> void:
	var args := {"years": 100000, "seed": 1, "soot": 1, "path": 0, "out": "results"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1]
	var sim := LongSim.new(load("res://biome/test_biome.tres"), int(args.seed), int(args.soot) == 1, int(args.path) == 1)
	var samples: Array = []
	var start := Time.get_ticks_msec()
	for y in int(args.years):
		sim.step()
		if sim.year % 500 == 0:
			var soot_mean := 0.0
			for v in sim.soot:
				soot_mean += v / LongSim.REGIONS
			var sample := {"year": sim.year, "soot": soot_mean, "species": sim.summary()}
			if sim.path != null:
				var list: Array = []
				for p in PathogenModel.COUNT:
					list.append(sim.path.summary(p))
				sample["pathogens"] = list
			samples.append(sample)
		if sim.year % 10000 == 0:
			print("ano %d (%d s)" % [sim.year, (Time.get_ticks_msec() - start) / 1000])
	var file := FileAccess.open("%s/seed%s_soot%s_path%s.json" % [args.out, args.seed, args.soot, args.path], FileAccess.WRITE)
	file.store_string(JSON.stringify({"args": args, "names": Species.NAMES, "path_names": PathogenModel.NAMES,
		"samples": samples, "events": sim.events, "lineages": sim.lineages, "new_lineages": sim.lineages.size() - Species.COUNT}))
	quit()
