extends SceneTree
## Testes dos resumos ambientais anuais por região.
##   godot --headless -s tests/summary_tests.gd

var failures := 0

func check(ok: bool, message: String) -> void:
	print(("  ok    " if ok else "  FALHA ") + message)
	if not ok:
		failures += 1

func _init() -> void:
	test_summaries()
	print("\n%d falha(s)" % failures)
	quit(1 if failures > 0 else 0)

func test_summaries() -> void:
	print("Resumos anuais (3 anos, 48×48, 64 regiões)")
	var sim := Simulation.new(load("res://biome/varzea_do_sol_manchado.tres").duplicate(), 48, 48, 3)
	var soot: Soot
	for s in sim.systems:
		if s is Soot:
			soot = s
	var w := sim.world
	var source := SootSource.industrial(10, 12, 2500.0, PackedFloat32Array([0.6, 0.0, 0.2, 0.2]))
	soot.add_source(source)
	var summarizer := EnvironmentSummary.new(w, sim.biome)
	var t0 := Time.get_ticks_usec()
	var years := summarizer.run_years(sim, 3)
	var total_ms := (Time.get_ticks_usec() - t0) / 1000.0
	check(years.size() == 3 and years[0]["regions"].size() == 64, "3 anos × 64 regiões")
	check(years[0]["hours"] == 8640, "cada resumo cobre o ano inteiro (%d h)" % years[0]["hours"])
	var temp := EnvironmentSummary.mean_of(years[1], "temp_mean_c")
	check(temp > 20.0 and temp < 28.0, "temperatura média anual plausível (%.1f °C)" % temp)
	var tmin := 99.0
	var tmax := -99.0
	for row in years[1]["regions"]:
		tmin = minf(tmin, row["temp_min_c"])
		tmax = maxf(tmax, row["temp_max_c"])
	check(tmax > tmin + 8.0, "amplitude de temperatura %.1f … %.1f °C" % [tmin, tmax])
	# A chuva somada por região fecha com o total da Hidrologia (mesmo ano, média do mapa).
	var rain_sum := 0.0
	for y in years:
		rain_sum += EnvironmentSummary.mean_of(y, "rain_mm")
	check(absf(rain_sum - w.total_rainfall_mm) < 0.01 * w.total_rainfall_mm, "chuva dos resumos %.0f mm = chuva simulada %.0f mm" % [rain_sum, w.total_rainfall_mm])
	var rains := []
	for y in years:
		rains.append(EnvironmentSummary.mean_of(y, "rain_mm"))
	check(absf(rains[0] - rains[1]) > 5.0 or absf(rains[1] - rains[2]) > 5.0, "anos diferentes: chuva %.0f / %.0f / %.0f mm" % [rains[0], rains[1], rains[2]])
	# Cheias: algumas regiões alagam, outras não.
	var flooded := 0
	var never := 0
	var depth_max := 0.0
	for row in years[1]["regions"]:
		if row["flood_days"] > 0.0:
			flooded += 1
		else:
			never += 1
		depth_max = maxf(depth_max, row["flood_depth_max_mm"])
	check(flooded > 3 and never > 3, "cheia é espacial: %d regiões alagam, %d não" % [flooded, never])
	check(depth_max > 100.0, "lâmina máxima de cheia %.0f mm" % depth_max)
	var dry_regions := 0
	var moisture_spread := 0.0
	var lo := 9.0
	var hi := -9.0
	for row in years[1]["regions"]:
		if row["drought_days"] > 0.0:
			dry_regions += 1
		lo = minf(lo, row["soil_moisture_mean"])
		hi = maxf(hi, row["soil_moisture_mean"])
	check(hi - lo > 0.02, "umidade do solo difere entre regiões (%.2f … %.2f da capacidade)" % [lo, hi])
	print("  (regiões com dias de seca no ano 2: %d)" % dry_regions)
	# Fuligem: a região da fonte tem mais exposição e contaminação que as distantes.
	var src_region := (12 * 8 / 48) * 8 + (10 * 8 / 48)
	var near: Dictionary = years[2]["regions"][src_region]
	var far: Dictionary = years[2]["regions"][63]
	check(near["soot_total_mean"] > far["soot_total_mean"] * 3.0 and near["soot_exposure"] > far["soot_exposure"] * 3.0, "exposição à fuligem: fonte %.2f × longe %.2f" % [near["soot_exposure"], far["soot_exposure"]])
	# Com fonte constante o solo satura e o excedente sai por lavagem/sedimento (transporte na água
	# agora é horário e mais eficaz): a exposição estabiliza num patamar alto, sem crescer para sempre.
	# Medido (seed 3): 41,2 → 41,2 → 36,2. Exige patamar mantido (>70% do ano 1) e ainda >3× a região distante.
	var exp0: float = years[0]["regions"][src_region]["soot_exposure"]
	var exp2: float = years[2]["regions"][src_region]["soot_exposure"]
	check(exp2 > exp0 * 0.7, "exposição da região da fonte se mantém num patamar (ano 1 %.1f → ano 3 %.1f)" % [exp0, exp2])
	check(near["soot_peak_index"] >= near["soot_total_mean"], "pico registrado ≥ média")
	# CSV.
	var csv := EnvironmentSummary.to_csv(years)
	check(csv.split("\n", false).size() == 1 + 3 * 64, "CSV com cabeçalho + %d linhas" % (3 * 64))
	print("  custo total de 3 anos simulados (motor + resumos): %.0f s" % (total_ms / 1000.0))
