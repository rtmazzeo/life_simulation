class_name Temperature
extends SimSystem
## A temperatura de cada célula se aproxima aos poucos de um alvo, então não há
## salto entre dia e noite.

## Média diária aproximada da luz (meio período de sol senoidal).
const MEAN_DAILY_LIGHT := 0.318

var _lapse_term := PackedFloat32Array()   # resfriamento por altitude, fixo por célula

func setup(world: WorldState, biome: BiomeConfig, clock: SimClock) -> void:
	_lapse_term.resize(world.size())
	for i in world.size():
		_lapse_term[i] = biome.lapse_per_100m * (world.altitude[i] - world.mean_altitude) / 100.0
	for i in world.size():
		world.temperature[i] = _target(world, biome, clock.season_wave(), i)

static func _target(world: WorldState, biome: BiomeConfig, season: float, i: int) -> float:
	var value := biome.temperature_mean \
		+ biome.seasonal_range * 0.5 * season \
		+ biome.day_night_range * (world.light[i] - MEAN_DAILY_LIGHT * biome.solar_intensity) \
		- biome.lapse_per_100m * (world.altitude[i] - world.mean_altitude) / 100.0
	return clampf(value, biome.temperature_min, biome.temperature_max)

func step(world: WorldState, biome: BiomeConfig, clock: SimClock) -> void:
	var rate := 1.0 - exp(-1.0 / maxf(biome.thermal_inertia_hours, 0.1))
	var base := biome.temperature_mean + biome.seasonal_range * 0.5 * clock.season_wave() \
		- biome.day_night_range * MEAN_DAILY_LIGHT * biome.solar_intensity
	var range_dn := biome.day_night_range
	var lo := biome.temperature_min
	var hi := biome.temperature_max
	var temperature := world.temperature
	var light := world.light
	var lapse := _lapse_term
	for i in world.size():
		var target := clampf(base + range_dn * light[i] - lapse[i], lo, hi)
		var t := temperature[i]
		temperature[i] = t + (target - t) * rate
	world.temperature = temperature
