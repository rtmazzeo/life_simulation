extends SceneTree
## Testes de hidrologia (roteamento, depressões, rio, balanço de massa).
##   godot --headless -s tests/hydrology_tests.gd

var failures := 0

func check(ok: bool, message: String) -> void:
	print(("  ok    " if ok else "  FALHA ") + message)
	if not ok:
		failures += 1

func _init() -> void:
	test_units()
	test_slope_flow()
	test_convergence()
	test_closed_depression()
	test_overflow_depression()
	test_channel_and_boundary()
	test_mass_balance_varzea()
	test_flood_pulse()
	test_stability_and_determinism()
	test_terrain_structure()
	print("\n%d falha(s)" % failures)
	quit(1 if failures > 0 else 0)

# ------------------------------------------------------------ mapas artificiais

## Bioma isolado: sem chuva, evaporação, infiltração nem rio, para testar só o transporte.
func isolated_biome() -> BiomeConfig:
	var b := BiomeConfig.new()
	b.annual_rainfall_mm = 0.0
	b.dry_season_evaporation_mm_day = 0.0
	b.infiltration_sand_mm_hour = 0.0
	b.infiltration_loam_mm_hour = 0.0
	b.infiltration_clay_mm_hour = 0.0
	b.infiltration_rock_mm_hour = 0.0
	b.soil_drainage_fraction_hour = 0.0
	b.groundwater_release_fraction_hour = 0.0
	b.edge_drainage_fraction_hour = 0.0
	b.river_enabled = false
	return b

class Rig:
	var world: WorldState
	var biome: BiomeConfig
	var hydro: Hydrology
	var clock := SimClock.new()

	func _init(w: int, h: int, b: BiomeConfig, altitude: Callable) -> void:
		world = WorldState.new(w, h)
		biome = b
		for y in h:
			for x in w:
				var i := world.index(x, y)
				world.altitude[i] = altitude.call(x, y)
				world.soil[i] = WorldState.Soil.LOAM
				world.temperature[i] = 26.0
		world.mean_altitude = WorldState.average(world.altitude)
		hydro = Hydrology.new(1)
		hydro.setup(world, biome, clock)
		world.surface_water_mm.fill(0.0)
		world.soil_water_mm.fill(0.0)
		world.groundwater_mm.fill(0.0)

	func run(hours: int) -> void:
		for i in hours:
			clock.advance()
			hydro.step(world, biome, clock)

	func surface_total() -> float:
		var t := 0.0
		for v in world.surface_water_mm:
			t += v
		return t

# ------------------------------------------------------------ testes

func test_units() -> void:
	print("Conversão de unidades")
	var m3 := Hydrology.mm_to_m3(12.5, 30.0)
	check(is_equal_approx(m3, 11.25), "12,5 mm em célula de 30 m = 11,25 m³")
	check(is_equal_approx(Hydrology.m3_to_mm(m3, 30.0), 12.5), "volta a 12,5 mm sem perda")
	var biome := BiomeConfig.new()
	check(Hydrology.river_stage_mm(biome, biome.river_base_discharge_m3s) == biome.river_low_depth_mm, "curva-chave na vazão de estiagem")
	check(Hydrology.river_stage_mm(biome, biome.river_flood_peak_m3s) > biome.river_low_depth_mm, "cheia sobe o nível do canal")

func test_slope_flow() -> void:
	print("Fluxo em declive simples")
	var b := isolated_biome()
	b.edge_drainage_fraction_hour = 0.5
	var rig := Rig.new(8, 12, b, func(_x, y): return 100.0 - 0.2 * y)
	for x in range(2, 6):
		rig.world.surface_water_mm[rig.world.index(x, 1)] = 40.0
	var initial := rig.surface_total()
	var north := 0.0
	rig.run(6)
	for y in range(0, 4):
		for x in 8:
			north += rig.world.surface_water_mm[rig.world.index(x, y)]
	var south := 0.0
	for y in range(6, 12):
		for x in 8:
			south += rig.world.surface_water_mm[rig.world.index(x, y)]
	check(south > north, "água desce o declive (sul %.1f > norte %.1f)" % [south, north])
	rig.run(300)
	var out := rig.world.total_runoff_out_mm * rig.world.size()
	check(absf(rig.surface_total() + out - initial) < 0.01, "o que sai pela borda sul é contabilizado (%.1f mm de %.1f)" % [out, initial])
	check(out > 0.9 * initial, "quase toda a água deixa o mapa por jusante")

func test_convergence() -> void:
	print("Convergência de dois lados")
	var b := isolated_biome()
	var rig := Rig.new(11, 8, b, func(x, _y): return 100.0 + 0.4 * absf(x - 5.0))
	rig.world.surface_water_mm[rig.world.index(0, 3)] = 30.0
	rig.world.surface_water_mm[rig.world.index(10, 3)] = 50.0
	rig.run(400)
	var centre := 0.0
	for y in 8:
		centre += rig.world.surface_water_mm[rig.world.index(5, y)]
	check(absf(rig.surface_total() - 80.0) < 0.01, "volumes dos dois lados somam sem duplicar")
	check(centre > 70.0, "a água se concentra no fundo do vale (%.1f de 80 mm)" % centre)

func test_closed_depression() -> void:
	print("Depressão fechada")
	var b := isolated_biome()
	# Bacia central de 1,0 m de profundidade cercada por terreno plano mais alto.
	var rig := Rig.new(9, 9, b, func(x, y): return 99.0 if (x >= 3 and x <= 5 and y >= 3 and y <= 5) else 100.0)
	for x in range(3, 6):
		for y in range(3, 6):
			rig.world.surface_water_mm[rig.world.index(x, y)] = 300.0
	var initial := rig.surface_total()
	rig.run(500)
	check(absf(rig.surface_total() - initial) < 0.01, "acumula sem perder água")
	var inside := 0.0
	for x in range(3, 6):
		for y in range(3, 6):
			inside += rig.world.surface_water_mm[rig.world.index(x, y)]
	check(inside > initial - 0.01, "toda a água permanece na bacia (nível abaixo da borda)")

func test_overflow_depression() -> void:
	print("Depressão com extravasamento")
	var b := isolated_biome()
	b.edge_drainage_fraction_hour = 0.5
	# Bacia de 1,0 m com saída para o sul por um sulco mais baixo que a borda.
	var rig := Rig.new(9, 12, b, func(x, y):
		if x >= 3 and x <= 5 and y >= 3 and y <= 5:
			return 99.0
		return 100.0 - 0.05 * y)
	for x in range(3, 6):
		for y in range(3, 6):
			rig.world.surface_water_mm[rig.world.index(x, y)] = 300.0   # 2,7 m³ de nível: abaixo da borda
	rig.run(200)
	check(rig.world.total_runoff_out_mm == 0.0, "nada sai enquanto o nível está abaixo da borda")
	for x in range(3, 6):
		for y in range(3, 6):
			rig.world.surface_water_mm[rig.world.index(x, y)] += 1500.0   # passa da borda
	var before := rig.surface_total()
	rig.run(600)
	var out := rig.world.total_runoff_out_mm * rig.world.size()
	check(out > 0.0, "ao passar da cota, a água extravasa e sai (%.0f mm)" % out)
	check(absf(rig.surface_total() + out - before) < 0.05, "extravasamento conserva a massa")
	var level_max := 0.0
	for x in range(3, 6):
		for y in range(3, 6):
			level_max = maxf(level_max, rig.world.surface_water_mm[rig.world.index(x, y)])
	check(level_max < 1500.0, "a bacia esvazia até perto da cota de extravasamento (%.0f mm)" % level_max)

func test_channel_and_boundary() -> void:
	print("Canal e borda de saída")
	var b := isolated_biome()
	b.river_enabled = true
	b.river_flood_peak_m3s = b.river_base_discharge_m3s
	# Leito 2 m abaixo das margens, como o canal da Várzea.
	var rig := Rig.new(7, 20, b, func(x, y): return 100.0 - 0.3 * y - (2.0 if x == 3 else 0.0))
	var path := PackedInt32Array()
	for y in 20:
		path.append(rig.world.index(3, y))
		rig.world.landform[rig.world.index(3, y)] = WorldState.Landform.CHANNEL
	rig.world.river_path = path
	for i in path:
		rig.world.surface_water_mm[i] = b.river_low_depth_mm
	rig.run(48)
	var inflow := rig.world.total_river_in_mm
	var outflow := rig.world.total_river_out_mm
	check(inflow > 0.0, "o rio traz água pela borda norte")
	check(outflow > 0.95 * inflow, "a água percorre o canal e sai pela borda sul (%.0f%% da entrada)" % (100.0 * outflow / inflow))
	var held := 0.0
	for i in path:
		held += rig.world.surface_water_mm[i]
	check(absf(held / 20.0 - b.river_low_depth_mm) < 1.0, "o canal mantém o nível da vazão de estiagem")
	var side := 0.0
	for y in 20:
		side += rig.world.surface_water_mm[rig.world.index(2, y)] + rig.world.surface_water_mm[rig.world.index(4, y)]
	check(side < 1.0, "sem cheia, a água não sai do canal")

func balance_error(sim: Simulation, initial_mean: float) -> float:
	var w := sim.world
	var stored := w.total_stored_water_mm() / w.size()
	var expected := initial_mean + w.total_rainfall_mm + w.total_river_in_mm \
		- w.total_evaporation_mm - w.total_river_out_mm - w.total_runoff_out_mm
	return stored - expected

func test_mass_balance_varzea() -> void:
	print("Balanço de massa na Várzea")
	var config: BiomeConfig = load("res://biome/varzea_do_sol_manchado.tres")
	var sim := Simulation.new(config.duplicate(), 32, 32, 5)
	var initial := sim.world.total_stored_water_mm() / sim.world.size()
	sim.step(24 * 30 * 4)   # inclui a subida da cheia
	var w := sim.world
	var throughput := w.total_rainfall_mm + w.total_river_in_mm + w.total_evaporation_mm + w.total_river_out_mm
	var err := balance_error(sim, initial)
	check(absf(err) < 1e-4 * throughput, "erro de balanço %.4f mm em %.0f mm de fluxo (< 0,01%%)" % [err, throughput])
	check(w.total_river_in_mm > 0.0 and w.total_river_out_mm > 0.0, "entrada e saída do rio registradas")

func flooded_fraction(world: WorldState, threshold_mm: float) -> float:
	var n := 0
	for v in world.surface_water_mm:
		if v > threshold_mm:
			n += 1
	return float(n) / world.size()

func test_flood_pulse() -> void:
	print("Cheia sazonal")
	var config: BiomeConfig = load("res://biome/varzea_do_sol_manchado.tres").duplicate()
	config.rain_interannual_variability = 0.0   # ano médio: o pulso fica reprodutível
	var sim := Simulation.new(config, 32, 32, 5)
	var series: Array[float] = []
	var discharge: Array[float] = []
	for month in 24:
		sim.step(24 * 30)
		series.append(flooded_fraction(sim.world, 100.0))
		discharge.append(sim.world.river_discharge_m3s)
	var dry := minf(series[7], series[8])
	var peak := maxf(series[2], series[3])
	check(peak > dry + 0.15, "área alagada responde à vazão (seca %.0f%%, pico %.0f%%)" % [dry * 100.0, peak * 100.0])
	var wet_months := 0
	for f in series.slice(0, 12):
		if f > dry + 0.10:
			wet_months += 1
	check(wet_months >= 2 and wet_months <= 8, "a inundação dura %d meses" % wet_months)
	var peak2 := maxf(series[14], series[15])
	check(peak2 > dry + 0.15, "a cheia volta no segundo ano (%.0f%% e %.0f%%; varia com o tempo de cada ano)" % [peak * 100.0, peak2 * 100.0])
	var q_min := 1e9
	var q_max := 0.0
	for q in discharge.slice(0, 12):
		q_min = minf(q_min, q)
		q_max = maxf(q_max, q)
	check(q_max > 2.0 * q_min, "a vazão tem estação: %.0f a %.0f m³/s" % [q_min, q_max])
	check(series[8] < peak - 0.1, "a água recua depois da cheia")

func test_stability_and_determinism() -> void:
	print("Estabilidade e determinismo")
	var config: BiomeConfig = load("res://biome/varzea_do_sol_manchado.tres")
	var a := Simulation.new(config.duplicate(), 24, 24, 9)
	var b := Simulation.new(config.duplicate(), 24, 24, 9)
	a.step(24 * 360)
	b.step(24 * 360)
	check(a.world.surface_water_mm == b.world.surface_water_mm, "mesma semente, mesma água superficial após 1 ano")
	var valid := true
	for i in a.world.size():
		for v in [a.world.surface_water_mm[i], a.world.soil_water_mm[i], a.world.groundwater_mm[i]]:
			if is_nan(v) or is_inf(v) or v < 0.0:
				valid = false
		if a.world.soil_water_mm[i] > config.soil_storage_capacity_mm + 0.01 or a.world.groundwater_mm[i] > config.groundwater_capacity_mm + 0.01:
			valid = false
	check(valid, "sem NaN, infinito, negativo nem reservatório acima da capacidade")
	var start := Time.get_ticks_usec()
	var perf := Simulation.new(config.duplicate(), 96, 96, 1)
	perf.step(120)
	var per_hour := (Time.get_ticks_usec() - start) / 120.0 / 1000.0
	print("  %.2f ms por hora simulada (96×96, inclui criação do terreno)" % per_hour)
	check(per_hour < 25.0, "desempenho dentro do limite de segurança do teste (25 ms/h; meta 8 ms/h)")

func test_terrain_structure() -> void:
	print("Estrutura do terreno da Várzea")
	var config: BiomeConfig = load("res://biome/varzea_do_sol_manchado.tres")
	var sim := Simulation.new(config.duplicate(), 96, 96, 1)
	var w := sim.world
	var path := w.river_path
	check(path.size() >= 96, "canal atravessa o mapa (%d células)" % path.size())
	check(path[0] / w.width == 0 and path[path.size() - 1] / w.width == w.height - 1, "entra pela borda norte e sai pela sul")
	var connected := true
	for k in range(1, path.size()):
		var a := Vector2i(path[k - 1] % w.width, path[k - 1] / w.width)
		var c := Vector2i(path[k] % w.width, path[k] / w.width)
		if absi(a.x - c.x) + absi(a.y - c.y) != 1:
			connected = false
	check(connected, "canal contínuo, sem saltos")
	var descending := true
	for k in range(1, path.size()):
		if w.altitude[path[k]] > w.altitude[path[k - 1]] + 0.01:
			descending = false
	check(descending, "o leito nunca sobe rio abaixo")
	var counts := {}
	for f in w.landform:
		counts[f] = counts.get(f, 0) + 1
	for form in [WorldState.Landform.CHANNEL, WorldState.Landform.CORIXO, WorldState.Landform.LAGOA, WorldState.Landform.CAPAO, WorldState.Landform.FLOODPLAIN, WorldState.Landform.UPLAND]:
		check(counts.get(form, 0) > 0, "existe %s" % WorldState.LANDFORM_NAMES[form])
	var lowest_lagoa := 1e9
	var capao_mean := 0.0
	var capao_n := 0
	var floodplain_mean := 0.0
	var floodplain_n := 0
	for i in w.size():
		match w.landform[i]:
			WorldState.Landform.LAGOA:
				lowest_lagoa = minf(lowest_lagoa, w.altitude[i])
			WorldState.Landform.CAPAO:
				capao_mean += w.altitude[i]
				capao_n += 1
			WorldState.Landform.FLOODPLAIN:
				floodplain_mean += w.altitude[i]
				floodplain_n += 1
	check(capao_mean / capao_n > floodplain_mean / floodplain_n, "capões ficam acima da média da várzea")
	var empty := config.duplicate()
	empty.lagoa_count = 0
	empty.corixo_count = 0
	empty.capao_count = 0
	var bare := Simulation.new(empty, 96, 96, 1).world
	var found := {}
	for f in bare.landform:
		found[f] = true
	check(not found.has(WorldState.Landform.LAGOA) and not found.has(WorldState.Landform.CORIXO) and not found.has(WorldState.Landform.CAPAO), "contagem zero não cria lagoas, corixos nem capões")
	var altitude_ok := true
	for h in w.altitude:
		if h < config.min_altitude_m or h > config.max_altitude_m:
			altitude_ok = false
	check(altitude_ok, "altitudes dentro de 80–150 m")
