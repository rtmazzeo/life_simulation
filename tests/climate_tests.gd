extends SceneTree
## Testes do clima (chuva, eventos, temperatura, umidade, vento) e da integração com a hidrologia.
##   godot --headless -s tests/climate_tests.gd

var failures := 0
var varzea: BiomeConfig

func check(ok: bool, message: String) -> void:
	print(("  ok    " if ok else "  FALHA ") + message)
	if not ok:
		failures += 1

func _init() -> void:
	varzea = load("res://biome/varzea_do_sol_manchado.tres")
	test_rain_calibration_and_events()
	test_determinism()
	test_rain_spatial_pattern()
	test_zero_rain()
	test_cloud_reduces_light()
	test_integrated_year()
	test_performance()
	print("\n%d falha(s)" % failures)
	quit(1 if failures > 0 else 0)

# ------------------------------------------------------------ montagem

class ClimateRig:
	var world: WorldState
	var biome: BiomeConfig
	var clock := SimClock.new()
	var climate: Climate

	func _init(config: BiomeConfig, size: int, seed_value: int) -> void:
		biome = config.duplicate()
		world = WorldState.new(size, size)
		world.mean_altitude = 100.0
		clock.days_per_month = biome.days_per_month
		clock.months_per_year = biome.months_per_year
		climate = Climate.new(seed_value)
		climate.setup(world, biome, clock)

	func step() -> void:
		clock.advance()
		climate.step(world, biome, clock)

func coefficient_of_variation(values: PackedFloat32Array) -> float:
	var mean := 0.0
	for v in values:
		mean += v
	mean /= values.size()
	if mean <= 0.0:
		return 0.0
	var variance := 0.0
	for v in values:
		variance += (v - mean) * (v - mean)
	return sqrt(variance / values.size()) / mean

# ------------------------------------------------------------ testes

func test_rain_calibration_and_events() -> void:
	print("Chuva: calibração, sazonalidade, eventos e rio (30 anos)")
	var rig := ClimateRig.new(varzea, 12, 11)
	var years := 30
	var annual: Array[float] = []
	var peaks: Array[float] = []
	var month_rain := PackedFloat64Array()
	month_rain.resize(12)
	var min_q := 1e9
	for year in years:
		var total := 0.0
		var peak := 0.0
		for month in 12:
			for h in 720:
				rig.step()
				var r := rig.world.regional_rain_mm_hour
				total += r
				month_rain[month] += r
				peak = maxf(peak, rig.world.river_discharge_m3s)
				min_q = minf(min_q, rig.world.river_discharge_m3s)
		annual.append(total)
		peaks.append(peak)
	var mean := 0.0
	for a in annual:
		mean += a / years
	var variance := 0.0
	for a in annual:
		variance += (a - mean) * (a - mean) / years
	var cv := sqrt(variance) / mean
	check(absf(mean - varzea.annual_rainfall_mm) < 0.10 * varzea.annual_rainfall_mm, "chuva média anual %.0f mm (meta %.0f ±10%%)" % [mean, varzea.annual_rainfall_mm])
	check(cv > 0.10 and cv < 0.40, "variação entre anos coerente (CV %.2f)" % cv)
	var wet := (month_rain[11] + month_rain[0] + month_rain[1] + month_rain[2]) / 4.0
	var dry := (month_rain[6] + month_rain[7] + month_rain[8]) / 3.0
	check(wet > 3.0 * dry, "estação chuvosa (dez–mar) > 3× a seca (jul–set) (%.0f contra %.0f mm/mês)" % [wet / years, dry / years])
	var counts := rig.climate.event_counts
	check(counts["friagem"] / float(years) >= 1.5 and counts["friagem"] / float(years) <= 7.0, "friagens por ano: %.1f" % (counts["friagem"] / float(years)))
	check(counts["onda_de_calor"] / float(years) >= 0.5 and counts["onda_de_calor"] / float(years) <= 3.0, "ondas de calor por ano: %.1f" % (counts["onda_de_calor"] / float(years)))
	check(counts["veranico"] / float(years) >= 0.4 and counts["veranico"] / float(years) <= 2.5, "veranicos por ano: %.1f" % (counts["veranico"] / float(years)))
	check(counts["convectiva"] > 0 and counts["frontal"] > 0, "há pancadas e chuvas frontais")
	# Rio acompanha a chuva da bacia.
	var mean_peak := 0.0
	for p in peaks:
		mean_peak += p / years
	check(min_q >= varzea.river_base_discharge_m3s - 0.01, "vazão nunca abaixo da estiagem (%.1f m³/s)" % min_q)
	check(mean_peak > 0.75 * varzea.river_flood_peak_m3s and mean_peak < 1.3 * varzea.river_flood_peak_m3s, "pico médio do rio %.0f m³/s (referência %.0f)" % [mean_peak, varzea.river_flood_peak_m3s])
	var cov := 0.0
	var var_rain := 0.0
	var var_peak := 0.0
	for k in years:
		cov += (annual[k] - mean) * (peaks[k] - mean_peak)
		var_rain += pow(annual[k] - mean, 2.0)
		var_peak += pow(peaks[k] - mean_peak, 2.0)
	var correlation := cov / sqrt(var_rain * var_peak)
	check(correlation > 0.5, "anos secos têm cheias menores (correlação chuva × pico: %.2f)" % correlation)

func test_determinism() -> void:
	print("Determinismo")
	var a := ClimateRig.new(varzea, 12, 4)
	var b := ClimateRig.new(varzea, 12, 4)
	var c := ClimateRig.new(varzea, 12, 5)
	var total_a := 0.0
	var total_c := 0.0
	for h in 24 * 360 * 3:
		a.step()
		b.step()
		c.step()
		total_a += a.world.regional_rain_mm_hour
		total_c += c.world.regional_rain_mm_hour
	check(a.world.rainfall_mm_hour == b.world.rainfall_mm_hour and a.world.cloud_cover == b.world.cloud_cover \
		and a.world.vapor_pressure_kpa == b.world.vapor_pressure_kpa and a.world.river_discharge_m3s == b.world.river_discharge_m3s, "mesma semente, mesmo tempo")
	check(absf(total_a - total_c) > 1.0, "sementes diferentes dão climas diferentes")

func test_rain_spatial_pattern() -> void:
	print("Chuva no espaço")
	var rig := ClimateRig.new(varzea, 24, 7)
	var conv_cv: Array[float] = []
	var front_cv: Array[float] = []
	var consistent := true
	for h in 24 * 30 * 12:
		rig.step()
		if rig.world.regional_rain_mm_hour > 0.2:
			var rain := rig.world.rainfall_mm_hour
			var mean := 0.0
			for v in rain:
				mean += v
			mean /= rain.size()
			if absf(mean - rig.world.regional_rain_mm_hour) > 1e-3 * maxf(mean, 1.0):
				consistent = false
			if rig.world.weather_text == "Pancada de chuva":
				conv_cv.append(coefficient_of_variation(rain))
			elif rig.world.weather_text == "Chuva frontal":
				front_cv.append(coefficient_of_variation(rain))
	var conv := 0.0
	for v in conv_cv:
		conv += v / maxf(conv_cv.size(), 1)
	var front := 0.0
	for v in front_cv:
		front += v / maxf(front_cv.size(), 1)
	check(conv_cv.size() > 20 and front_cv.size() > 20, "observadas %d horas de pancada e %d de chuva frontal" % [conv_cv.size(), front_cv.size()])
	check(consistent, "a chuva média das células é a chuva regional")
	check(conv > 0.3, "pancadas são irregulares no mapa (CV %.2f)" % conv)
	check(front < conv * 0.6, "chuva frontal é mais uniforme (CV %.2f)" % front)

func test_zero_rain() -> void:
	print("Sem chuva")
	var dry := varzea.duplicate()
	dry.annual_rainfall_mm = 0.0
	var rig := ClimateRig.new(dry, 12, 2)
	var total := 0.0
	var ok := true
	for h in 24 * 360 * 2:
		rig.step()
		total += rig.world.regional_rain_mm_hour
		if is_nan(rig.world.river_discharge_m3s) or rig.world.cloud_cover < 0.0 or rig.world.cloud_cover > 1.0:
			ok = false
	check(total == 0.0, "chuva anual zero não produz chuva")
	check(ok, "vazão, nuvens e vento continuam válidos")
	check(absf(rig.world.river_discharge_m3s - dry.river_base_discharge_m3s) < 0.01, "o rio fica na vazão de estiagem")

func test_cloud_reduces_light() -> void:
	print("Nuvens e luz")
	var sim := Simulation.new(varzea.duplicate(), 16, 16, 1)
	sim.step(12)
	var solar: SolarCycle = sim.systems[1]
	sim.world.cloud_cover = 0.0
	solar.step(sim.world, sim.biome, sim.clock)
	var clear := WorldState.average(sim.world.light)
	sim.world.cloud_cover = 0.8
	solar.step(sim.world, sim.biome, sim.clock)
	var cloudy := WorldState.average(sim.world.light)
	check(clear > 0.3 and cloudy < clear * 0.6, "céu encoberto corta a luz (%.2f → %.2f)" % [clear, cloudy])

func test_integrated_year() -> void:
	print("Clima integrado à hidrologia e à temperatura (3 anos)")
	var sim := Simulation.new(varzea.duplicate(), 24, 24, 3)
	var climate: Climate = sim.systems[0]
	var world := sim.world
	var initial := world.total_stored_water_mm() / world.size()
	var rain_sum := 0.0
	var month_t := PackedFloat64Array()
	month_t.resize(12)
	var month_rh := PackedFloat64Array()
	month_rh.resize(12)
	var month_evap := PackedFloat64Array()
	month_evap.resize(12)
	var evap_before := 0.0
	var wind_sum := Vector2.ZERO
	var front_wind_y := 0.0
	var front_hours := 0
	var valid := true
	var min_daily := PackedFloat64Array()
	min_daily.resize(12)
	min_daily.fill(99.0)
	var day_sum := 0.0
	var months := 36
	for month in months:
		for day in 30:
			day_sum = 0.0
			for h in 24:
				sim.step(1)
				rain_sum += world.regional_rain_mm_hour
				month_t[month % 12] += world.mean_temperature_c
				month_rh[month % 12] += world.vapor_pressure_kpa / Climate.saturation_kpa(world.mean_temperature_c)
				day_sum += world.mean_temperature_c
				wind_sum += Vector2(world.wind_x, world.wind_y)
				if world.weather_text == "Frente fria (friagem)":
					front_wind_y += world.wind_y
					front_hours += 1
				if is_nan(world.wind_x) or is_nan(world.vapor_pressure_kpa) or world.cloud_cover < 0.0 or world.cloud_cover > 1.0:
					valid = false
			min_daily[month % 12] = minf(min_daily[month % 12], day_sum / 24.0)
		month_evap[month % 12] += world.total_evaporation_mm - evap_before
		evap_before = world.total_evaporation_mm
	var per_month := 3.0 * 720.0
	var annual_t := 0.0
	var humidity_ok := true
	for m in 12:
		month_t[m] /= per_month
		month_rh[m] /= per_month
		annual_t += month_t[m] / 12.0
		if month_rh[m] < 0.4 or month_rh[m] > 0.99:
			humidity_ok = false
	# Temperatura.
	check(absf(annual_t - varzea.temperature_mean) < 1.2, "temperatura média anual %.1f °C (referência %.1f)" % [annual_t, varzea.temperature_mean])
	var warm := maxf(month_t[1], month_t[2])
	var cool := minf(month_t[6], month_t[7])
	check(warm - cool > 2.0, "sazonalidade térmica: %.1f contra %.1f °C" % [warm, cool])
	var winter_mean := (month_t[5] + month_t[6] + month_t[7]) / 3.0
	var winter_min := minf(min_daily[5], minf(min_daily[6], min_daily[7]))
	check(winter_min < winter_mean - 3.5, "frente fria derruba a média diária (%.1f contra %.1f °C)" % [winter_min, winter_mean])
	var within := true
	for t in world.temperature:
		if t < varzea.temperature_min or t > varzea.temperature_max:
			within = false
	check(within, "temperaturas dentro dos limites do bioma")
	# Umidade e vento.
	check(humidity_ok, "umidade relativa regional entre 40% e 99% o ano todo")
	check((month_rh[0] + month_rh[1] + month_rh[2]) / 3.0 > (month_rh[6] + month_rh[7] + month_rh[8]) / 3.0 + 0.12, "ar mais úmido na estação chuvosa")
	check(valid, "nuvens, vento e vapor sempre válidos")
	var mean_wind := wind_sum / (months * 720.0)
	var prevailing := Vector2(-sin(deg_to_rad(varzea.wind_prevailing_from_deg)), cos(deg_to_rad(varzea.wind_prevailing_from_deg)))
	check(mean_wind.length() > 1.0 and mean_wind.normalized().dot(prevailing) > 0.7, "vento predominante de %.0f° (%.1f m/s médios)" % [varzea.wind_prevailing_from_deg, mean_wind.length()])
	check(front_hours > 0 and front_wind_y / front_hours < 0.0, "frente fria vira o vento para o sul (%d h observadas)" % front_hours)
	# Evaporação segue o ar seco.
	var dry_evap := (month_evap[7] + month_evap[8] + month_evap[9]) / 3.0
	var wet_evap := (month_evap[1] + month_evap[2] + month_evap[3]) / 3.0
	check(dry_evap > wet_evap, "evaporação maior com ar seco (%.0f contra %.0f mm/mês)" % [dry_evap / 3.0, wet_evap / 3.0])
	# Integração: a hidrologia recebe exatamente a chuva do clima e o balanço fecha.
	var rain_error := absf(world.total_rainfall_mm - rain_sum)
	check(rain_error < 1e-3 * rain_sum, "chuva da hidrologia = chuva do clima (%.1f contra %.1f mm)" % [world.total_rainfall_mm, rain_sum])
	var stored := world.total_stored_water_mm() / world.size()
	var expected := initial + world.total_rainfall_mm + world.total_river_in_mm - world.total_evaporation_mm \
		- world.total_river_out_mm - world.total_runoff_out_mm
	var throughput := world.total_rainfall_mm + world.total_river_in_mm + world.total_evaporation_mm + world.total_river_out_mm
	check(absf(stored - expected) < 1e-4 * throughput, "balanço de massa fecha (erro %.3f mm em %.0f mm)" % [stored - expected, throughput])
	check(climate.event_counts["convectiva"] > 0, "eventos ocorreram durante a simulação")
	# Variação espacial da temperatura.
	spatial_temperature_checks()

func mean_temperature_where(world: WorldState, forms: Array, hour_filter: Callable) -> float:
	var total := 0.0
	var n := 0
	for i in world.size():
		if world.landform[i] in forms and hour_filter.call(i):
			total += world.temperature[i]
			n += 1
	return total / n if n > 0 else NAN

func spatial_temperature_checks() -> void:
	var sim := Simulation.new(varzea.duplicate(), 48, 48, 1)
	# Madrugada de um dia de seca: o ar frio se acumula na baixada.
	sim.step(24 * 30 * 7 + 4)
	var always := func(_i): return true
	var valley := mean_temperature_where(sim.world, [WorldState.Landform.FLOODPLAIN, WorldState.Landform.CHANNEL], always)
	var upland := mean_temperature_where(sim.world, [WorldState.Landform.UPLAND], always)
	check(valley < upland - 0.05, "madrugada: a baixada é mais fria que a terra firme (%.2f contra %.2f °C)" % [valley, upland])
	# Pico da cheia, meio-dia: células alagadas esfriam em relação às secas da várzea.
	# Sem anomalia de ano seco, para a cheia ocorrer de forma reprodutível.
	var average_year := varzea.duplicate()
	average_year.rain_interannual_variability = 0.0
	var flood := Simulation.new(average_year, 48, 48, 1)
	flood.step(24 * 30 * 5 + 12)
	var w := flood.world
	var wet := mean_temperature_where(w, [WorldState.Landform.FLOODPLAIN], func(i): return w.surface_water_mm[i] > 200.0)
	var wet_count := 0
	for v in w.surface_water_mm:
		if v > 200.0:
			wet_count += 1
	var dry := mean_temperature_where(w, [WorldState.Landform.FLOODPLAIN, WorldState.Landform.CAPAO], func(i): return w.surface_water_mm[i] < 1.0)
	check(not is_nan(wet) and not is_nan(dry) and wet < dry - 0.3, "meio-dia: a água esfria (alagado %.2f, seco %.2f °C)" % [wet, dry])

func test_performance() -> void:
	print("Desempenho do clima")
	var rig := ClimateRig.new(varzea, 96, 1)
	var start := Time.get_ticks_usec()
	var hours := 24 * 30 * 4
	for h in hours:
		rig.step()
	var per_hour := (Time.get_ticks_usec() - start) / float(hours) / 1000.0
	print("  %.2f ms por hora (96×96, só o clima, jan–abr)" % per_hour)
	check(per_hour < 2.0, "custo do clima abaixo de 2 ms/h (meta: ~1)")
