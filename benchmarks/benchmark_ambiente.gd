extends SceneTree
## Benchmark de referência do motor ambiental horário (não roda no CI).
##   godot --headless -s benchmarks/benchmark_ambiente.gd -- [anos] [semente ...]
## Mede custo por sistema (ms por hora simulada), extensão alagada por mês, vazão do rio e
## fechamento do balanço de massa, em 96×96 com a Várzea do Sol Manchado.

const SIZE := 96

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var years := int(args[0]) if args.size() > 0 else 2
	var seeds: Array[int] = []
	for k in range(1, args.size()):
		seeds.append(int(args[k]))
	if seeds.is_empty():
		seeds = [1, 2, 3]
	print("# Benchmark do motor ambiental — %s" % Time.get_datetime_string_from_system())
	print("# Godot %s · CPU: %s · núcleos: %d · grade %d×%d · %d ano(s)" % [Engine.get_version_info().string, OS.get_processor_name(), OS.get_processor_count(), SIZE, SIZE, years])
	var base: BiomeConfig = load("res://biome/varzea_do_sol_manchado.tres")
	for seed_value in seeds:
		run_seed(base, seed_value, years)
	quit()

func run_seed(base: BiomeConfig, seed_value: int, years: int) -> void:
	var t0 := Time.get_ticks_usec()
	var sim := Simulation.new(base.duplicate(), SIZE, SIZE, seed_value)
	var build_ms := (Time.get_ticks_usec() - t0) / 1000.0
	var world := sim.world
	var initial := world.total_stored_water_mm() / world.size()
	var names: Array[String] = []
	var spent := PackedFloat64Array()
	for system in sim.systems:
		names.append(system.get_script().get_global_name())
		spent.append(0.0)
	var months := years * sim.biome.months_per_year
	var hours_month := sim.biome.days_per_month * 24
	print("\n## Semente %d (criação do mundo: %.0f ms)" % [seed_value, build_ms])
	print("mês | vazão m³/s | >50 mm % | >500 mm % | água superficial mm | chuva do mês mm | T média °C | erro balanço mm")
	var peak := 0.0
	var dry := 1.0
	var rain_before := 0.0
	var temperature_sum := 0.0
	for month in months:
		for h in hours_month:
			sim.clock.advance()
			for k in sim.systems.size():
				var t := Time.get_ticks_usec()
				sim.systems[k].step(world, sim.biome, sim.clock)
				spent[k] += Time.get_ticks_usec() - t
		temperature_sum = WorldState.average(world.temperature) * sim.biome.days_per_month   # amostra no fim do mês
		var wet := 0
		var deep := 0
		for v in world.surface_water_mm:
			if v > 50.0:
				wet += 1
			if v > 500.0:
				deep += 1
		var frac := float(wet) / world.size()
		peak = maxf(peak, frac)
		dry = minf(dry, frac)
		var stored := world.total_stored_water_mm() / world.size()
		var err := stored - initial - (world.total_rainfall_mm + world.total_river_in_mm - world.total_evaporation_mm - world.total_river_out_mm - world.total_runoff_out_mm)
		print("%3d | %6.1f | %5.1f | %5.1f | %7.1f | %6.1f | %5.1f | %+.4f" % [month + 1, world.river_discharge_m3s, 100.0 * frac, 100.0 * float(deep) / world.size(), WorldState.average(world.surface_water_mm), world.total_rainfall_mm - rain_before, temperature_sum / sim.biome.days_per_month, err])
		rain_before = world.total_rainfall_mm
		temperature_sum = 0.0
	var total_hours := float(months * hours_month)
	var line := "custo (ms/h):"
	var sum := 0.0
	for k in names.size():
		var ms := spent[k] / total_hours / 1000.0
		sum += ms
		line += "  %s %.2f" % [names[k], ms]
	print(line + "  | total %.2f ms/h  (≈ %.0f s por ano simulado)" % [sum, sum * 8640.0 / 1000.0])
	print("alagado >50 mm: mínimo %.1f%%, máximo %.1f%%" % [dry * 100.0, peak * 100.0])
	print("chuva %.0f mm · evaporação %.0f mm (acumulados, %d anos)" % [world.total_rainfall_mm, world.total_evaporation_mm, years])
