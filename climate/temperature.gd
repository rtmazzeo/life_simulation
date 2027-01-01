class_name Temperature
extends SimSystem
## A temperatura de cada célula se aproxima aos poucos de um alvo, então não há
## salto entre dia e noite.

## Média diária aproximada da luz (meio período de sol senoidal).
const MEAN_DAILY_LIGHT := 0.318

var _lapse_term := PackedFloat32Array()   # resfriamento por altitude, fixo por célula
var _pool_term := PackedFloat32Array()    # ar frio que se acumula nas baixadas à noite (°C)

func setup(world: WorldState, biome: BiomeConfig, clock: SimClock) -> void:
	var n := world.size()
	_lapse_term.resize(n)
	_pool_term.resize(n)
	var relief := maxf(biome.max_altitude_m - biome.min_altitude_m, 1.0)
	for i in n:
		_lapse_term[i] = biome.lapse_per_100m * (world.altitude[i] - world.mean_altitude) / 100.0
		_pool_term[i] = biome.cold_pool_cooling_c * clampf((world.mean_altitude - world.altitude[i]) / (0.5 * relief), 0.0, 1.0)
	for i in n:
		world.temperature[i] = _target(world, biome, clock.season_wave(), i)
	world.mean_temperature_c = WorldState.average(world.temperature)

static func _target(world: WorldState, biome: BiomeConfig, season: float, i: int) -> float:
	var value := biome.temperature_mean \
		+ biome.seasonal_range * 0.5 * season \
		+ biome.day_night_range * (world.light[i] - MEAN_DAILY_LIGHT * biome.solar_intensity) \
		- biome.lapse_per_100m * (world.altitude[i] - world.mean_altitude) / 100.0
	return clampf(value, biome.temperature_min, biome.temperature_max)

func step(world: WorldState, biome: BiomeConfig, clock: SimClock) -> void:
	var rate := 1.0 - exp(-1.0 / maxf(biome.thermal_inertia_hours, 0.1))
	# Média sazonal + anomalia do tempo (frentes, ondas de calor); a luz (já reduzida por
	# nuvens) acrescenta o ciclo do dia.
	var base := biome.temperature_mean + biome.seasonal_range * 0.5 * clock.season_wave() + world.temp_anomaly_c + biome.temperature_weather_offset_c \
		- biome.day_night_range * MEAN_DAILY_LIGHT * biome.solar_intensity
	var range_dn := biome.day_night_range
	var lo := biome.temperature_min
	var hi := biome.temperature_max
	var temperature := world.temperature
	var light := world.light
	var lapse := _lapse_term
	var dark := world.soot_dark
	var offset := world.soot_temp_offset_c
	var dark_day := biome.soot_dark_day_heating_c
	var dark_night := biome.soot_dark_night_warming_c
	var total := 0.0
	if world.sun_intensity <= 0.0:
		# Noite: o ar frio se acumula nas baixadas; sem resfriamento por água.
		var pool := _pool_term
		for i in world.size():
			var target := clampf(base + range_dn * light[i] - lapse[i] - pool[i] + dark[i] * dark_night + offset[i], lo, hi)
			var t := temperature[i] + (target - temperature[i]) * rate
			temperature[i] = t
			total += t
	else:
		# Dia: células com água superficial esfriam por evaporação.
		var day_water := biome.water_cooling_c * world.sun_intensity
		var surface := world.surface_water_mm
		for i in world.size():
			var target := clampf(base + range_dn * light[i] - lapse[i] - day_water * minf(surface[i] * 0.005, 1.0) + dark[i] * dark_day * light[i] + offset[i], lo, hi)
			var t := temperature[i] + (target - temperature[i]) * rate
			temperature[i] = t
			total += t
	world.temperature = temperature
	world.mean_temperature_c = total / world.size()
