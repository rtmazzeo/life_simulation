extends SceneTree
## "Impressão digital" determinística da Fuligem: roda um cenário fixo e imprime massas por reservatório e
## elemento, ledger, índices e efeitos. Serve para comparar ANTES e DEPOIS de otimizações:
## a saída deve ser idêntica (ou igual dentro de arredondamento float32).
##   godot --headless -s benchmarks/impressao_fuligem.gd > antes.txt

func _init() -> void:
	var biome: BiomeConfig = load("res://biome/varzea_do_sol_manchado.tres").duplicate()
	var sim := Simulation.new(biome, 96, 96, 1)
	var soot: Soot
	for s in sim.systems:
		if s is Soot:
			soot = s
	soot.add_source(SootSource.industrial(30, 30, 3000.0, PackedFloat32Array([0.4, 0.2, 0.2, 0.2])))
	soot.add_source(SootSource.recorrente(60, 40, 2000.0, 24 * 15, 48, PackedFloat32Array([0.0, 0.5, 0.5, 0.0])))
	var w := sim.world
	var c := w.index(20, 70)
	soot.add_deposit(w, 20, 70, 0.4, 0, 90000.0)          # calor arcano concentrado: vitrifica
	soot.add_deposit(w, 50, 20, 2.0, 3, 60000.0, Soot.Reservoir.SEDIMENT)
	for checkpoint in [24 * 10, 24 * 30, 24 * 60, 24 * 120, 24 * 240]:
		sim.step(checkpoint - sim.clock.total_hours)
		report(sim, checkpoint)
	quit()

func report(sim: Simulation, hour: int) -> void:
	var w := sim.world
	print("== hora %d" % hour)
	for e in w.soot_elements.size():
		var line := "  %-12s" % w.soot_elements[e]
		for r in 5:
			line += " %s %.2f" % [Soot.RESERVOIR_NAMES[r], Soot.stored_g(w, r, e)]
		line += " | emitido %.2f vento %.2f rio %.2f borda %.2f degr %.2f" % [w.soot_emitted_g[e], w.soot_out_wind_g[e], w.soot_out_river_g[e], w.soot_out_runoff_g[e], w.soot_degraded_g[e]]
		print(line)
	var burn := 0
	for v in w.soot_burn_zone:
		burn += v
	print("  erro balanço %.3f g" % Soot.balance_error_g(w))
	print("  índices: total %.2f ar %.2f solo %.2f água %.2f sed %.2f vit %.2f exposição %.1f pico %.1f queima %d (%.1f h)" % [sum(w.soot_total_index), sum(w.soot_air_index), sum(w.soot_soil_index), sum(w.soot_water_index), sum(w.soot_sediment_index), sum(w.soot_vitrified_index), sum(w.soot_exposure), sum(w.soot_peak_index), burn, sum(w.soot_burn_hours)])
	print("  efeitos: infiltração %.3f evap %.3f escuro %.3f temp %.3f névoa %.3f O2 %.3f decomp %.3f" % [sum(w.soot_infiltration_factor), sum(w.soot_evaporation_factor), sum(w.soot_dark), sum(w.soot_temp_offset_c), sum(w.soot_haze), sum(w.water_oxygen), sum(w.organic_decay_factor)])
	print("  ambiente: T média %.4f água superficial %.3f solo %.3f" % [w.mean_temperature_c, WorldState.average(w.surface_water_mm), WorldState.average(w.soil_water_mm)])

func sum(a: PackedFloat32Array) -> float:
	var t := 0.0
	for v in a:
		t += v
	return t
