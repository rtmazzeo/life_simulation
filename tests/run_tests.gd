extends SceneTree
## Testes sem janela:  godot --headless -s tests/run_tests.gd

var failures := 0

func check(ok: bool, message: String) -> void:
	print(("  ok    " if ok else "  FALHA ") + message)
	if not ok:
		failures += 1

func new_sim(size := 32, seed_value := 1) -> Simulation:
	return Simulation.new(load("res://biome/test_biome.tres").duplicate(), size, size, seed_value)

func _init() -> void:
	test_clock()
	test_day_night()
	test_gradual_and_regions()
	test_determinism()
	test_biome_parameters()
	test_environment_foundation()
	test_long_run()
	test_performance()
	print("\n%d falha(s)" % failures)
	quit(1 if failures > 0 else 0)

func test_clock() -> void:
	print("Relógio")
	var c := SimClock.new()
	c.total_hours = 24 * 360 + 24 * 31 + 5
	check(c.year() == 2 and c.month() == 2 and c.day_of_month() == 2 and c.hour() == 5, "calendário")

func test_day_night() -> void:
	print("Dia e noite")
	var sim := new_sim()
	sim.step(24)  # meia-noite
	check(sim.world.sun_intensity == 0.0, "noite sem sol")
	sim.step(12)
	check(sim.world.sun_intensity > 0.9, "sol forte ao meio-dia")
	var noon := WorldState.average(sim.world.temperature)
	sim.step(15)  # 03:00
	check(noon > WorldState.average(sim.world.temperature) + 2.0, "meio-dia mais quente que a madrugada")

func test_gradual_and_regions() -> void:
	print("Transições e regiões")
	var sim := new_sim()
	var previous := sim.world.temperature.duplicate()
	var biggest := 0.0
	for h in 24 * 60:
		sim.step()
		for i in sim.world.size():
			biggest = maxf(biggest, absf(sim.world.temperature[i] - previous[i]))
		previous = sim.world.temperature.duplicate()
	check(biggest < 4.0, "maior variação em 1 h: %.2f °C" % biggest)
	var low := 999.0
	var high := -999.0
	for t in sim.world.temperature:
		low = minf(low, t)
		high = maxf(high, t)
	check(high - low > 0.5, "regiões diferem em %.1f °C" % (high - low))

func test_determinism() -> void:
	print("Determinismo e velocidade")
	var a := new_sim()
	var b := new_sim()
	a.step(500)
	for i in 100:
		b.step(5)
	check(a.world.temperature == b.world.temperature, "lotes diferentes, mesmo resultado")
	check(new_sim(32, 2).world.altitude != a.world.altitude, "outra semente, outro mapa")

func test_biome_parameters() -> void:
	print("Parâmetros do bioma")
	var cold := new_sim()
	cold.biome.temperature_mean = 5.0
	cold.reset()
	check(WorldState.average(cold.world.temperature) < WorldState.average(new_sim().world.temperature) - 10.0,
		"mudar o bioma muda o mundo")

func test_long_run() -> void:
	print("Longa duração (3 anos)")
	var sim := new_sim(16)
	var valid := true
	for h in 24 * 360 * 3:
		sim.step()
		for t in sim.world.temperature:
			if is_nan(t) or t < sim.biome.temperature_min or t > sim.biome.temperature_max:
				valid = false
	check(valid, "temperaturas sempre válidas")
	check(sim.clock.year() == 4, "três anos completos")

func test_performance() -> void:
	print("Desempenho (96×96)")
	var sim := new_sim(96)
	var start := Time.get_ticks_usec()
	sim.step(240)
	var per_step := (Time.get_ticks_usec() - start) / 240.0 / 1000.0
	print("  %.2f ms por hora simulada; cerca de %.0f s por ano" % [per_step, per_step * 8.64])

func test_environment_foundation() -> void:
	print("Fundação ambiental e hidrologia")
	var config: BiomeConfig = load("res://biome/varzea_do_sol_manchado.tres")
	var a := Simulation.new(config.duplicate(), 24, 24, 73)
	var b := Simulation.new(config.duplicate(), 24, 24, 73)
	var altitude_valid := true
	for h in a.world.altitude:
		if h < config.min_altitude_m or h > config.max_altitude_m:
			altitude_valid = false
	check(altitude_valid, "altitude absoluta respeita 80–150 m")
	check(a.world.altitude == b.world.altitude, "terreno reproduzível por semente")
	a.step(24 * 45)
	b.step(24 * 45)
	check(a.world.soil_water_mm == b.world.soil_water_mm, "hidrologia determinística")
	var water_valid := true
	for i in a.world.size():
		if a.world.soil_water_mm[i] < 0.0 or a.world.groundwater_mm[i] < 0.0 or a.world.surface_water_mm[i] < 0.0:
			water_valid = false
		if a.world.soil_water_mm[i] > config.soil_storage_capacity_mm + 0.001:
			water_valid = false
		if a.world.groundwater_mm[i] > config.groundwater_capacity_mm + 0.001:
			water_valid = false
	check(water_valid, "reservatórios de água dentro dos limites")
	check(a.world.total_rainfall_mm > 0.0, "chuva acumulada positiva")
	check(a.world.total_evaporation_mm > 0.0, "evaporação acumulada positiva")
	check(a.world.total_stored_water_mm() > 0.0, "água permanece armazenada no sistema")
	var summer := SolarCycle.day_length_hours(config.latitude_degrees, 0.0)
	var winter := SolarCycle.day_length_hours(config.latitude_degrees, 0.5)
	check(absf(summer - winter) > 0.2, "latitude produz variação sazonal da duração do dia")
