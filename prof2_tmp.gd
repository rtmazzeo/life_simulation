extends SceneTree
func _init():
	var ref := []
	for interval in [1, 3, 6, 12]:
		var biome: BiomeConfig = load("res://biome/varzea_do_sol_manchado.tres").duplicate()
		biome.soot_update_hours = interval
		var sim := Simulation.new(biome, 96, 96, 1)
		var soot: Soot
		for s in sim.systems:
			if s is Soot: soot = s
		soot.add_source(SootSource.industrial(30, 30, 3000.0, PackedFloat32Array([0.4,0.2,0.2,0.2])))
		soot.add_source(SootSource.recorrente(60, 40, 2000.0, 24 * 15, 48, PackedFloat32Array([0.0,0.5,0.5,0.0])))
		var t0 := Time.get_ticks_usec()
		sim.step(24*60)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0 / (24*60)
		var w := sim.world
		var spread := 0
		var tot := 0.0
		var cx := 0.0
		for i in w.size():
			if w.soot_total_index[i] > 0.5: spread += 1
			tot += w.soot_total_index[i]
			cx += (i % 96) * w.soot_total_index[i]
		var m := [Soot.stored_g(w,0), Soot.stored_g(w,1), Soot.stored_g(w,2), Soot.stored_g(w,3), Soot.removed_g(w), float(spread), cx/tot, tot]
		if interval == 1: ref = m
		var line := "INT %2d h: %.1f ms/h |" % [interval, ms]
		for k in m.size():
			if k == 6:
				line += " cx %.1f" % m[k]
			else:
				line += " %.0f (%+.0f%%)" % [m[k], 100.0 * (m[k] - ref[k]) / maxf(absf(ref[k]), 1e-9)]
		print(line)
	quit()
