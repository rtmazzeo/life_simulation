extends SceneTree
## godot --headless -s longtime/run.gd -- --years=100000 --seed=1 --soot=1

func _init() -> void:
	var args := {"years": 100000, "seed": 1, "soot": 1, "out": "results"}
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=")
		args[p[0]] = p[1]
	var sim := LongSim.new(load("res://biome/test_biome.tres"), int(args.seed), int(args.soot) == 1)
	var samples: Array = []
	for y in int(args.years):
		sim.step()
		if sim.year % 500 == 0:
			var soot_mean := 0.0
			for v in sim.soot:
				soot_mean += v / LongSim.REGIONS
			samples.append({"year": sim.year, "soot": soot_mean, "species": sim.summary()})
		if sim.year % 10000 == 0:
			var alive := sim.summary().filter(func(x): return x.biomass > 0.0).size()
			print("ano %d: %d espécies vivas" % [sim.year, alive])
	var born := sim.lineages.size() - Species.COUNT
	var file := FileAccess.open("%s/seed%s_soot%s.json" % [args.out, args.seed, args.soot], FileAccess.WRITE)
	file.store_string(JSON.stringify({"args": args, "names": Species.NAMES, "samples": samples,
		"events": sim.events, "lineages": sim.lineages, "new_lineages": born}))
	quit()
