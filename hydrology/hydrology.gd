class_name Hydrology
extends SimSystem
## Balanço hídrico inicial por célula. Não modela ainda canais nem roteamento lateral.
## Cada compartimento usa mm equivalentes: chuva entra, evaporação sai, água infiltra/percola.

var _seed: int

func _init(seed_value: int = 1) -> void:
	_seed = seed_value

func setup(world: WorldState, biome: BiomeConfig, clock: SimClock) -> void:
	world.soil_water_mm.fill(biome.soil_storage_capacity_mm * 0.35)
	world.groundwater_mm.fill(biome.groundwater_capacity_mm * 0.25)
	world.surface_water_mm.fill(0.0)
	step(world, biome, clock)

func step(world: WorldState, biome: BiomeConfig, clock: SimClock) -> void:
	var month_index := clampi(clock.month() - 1, 0, biome.monthly_rainfall_weights.size() - 1)
	var weight_sum := 0.0
	for weight in biome.monthly_rainfall_weights:
		weight_sum += maxf(weight, 0.0)
	var month_weight := 0.0
	if not biome.monthly_rainfall_weights.is_empty():
		month_weight = maxf(biome.monthly_rainfall_weights[month_index], 0.0) / maxf(weight_sum, 0.000001)
	var monthly_rain := biome.annual_rainfall_mm * month_weight
	var expected_hourly_rain := monthly_rain / maxf(float(clock.days_per_month * clock.hours_per_day), 1.0)
	var annual_fraction := clock.year_fraction()
	var seasonal_dry_factor := 0.65 + 0.35 * sin(TAU * (annual_fraction - 0.25))
	var rain_event_factor := _rain_pattern(clock, world_seed_offset())
	var total_rain := 0.0
	var total_evap := 0.0

	for i in world.size():
		var spatial_factor := 0.82 + 0.36 * _spatial_variation(i)
		var rain := expected_hourly_rain * rain_event_factor * spatial_factor
		var available_soil := maxf(biome.soil_storage_capacity_mm - world.soil_water_mm[i], 0.0)
		var infiltration_capacity := _infiltration_capacity(biome, world.soil[i])
		var infiltrated := minf(rain, minf(available_soil, infiltration_capacity))
		var excess := rain - infiltrated
		world.soil_water_mm[i] += infiltrated
		world.surface_water_mm[i] += excess

		var temp_factor := maxf(0.0, 1.0 + (world.temperature[i] - 26.0) * biome.evaporation_temperature_factor)
		var radiation_factor := 0.15 + 0.85 * world.light[i]
		var potential_evap := (biome.dry_season_evaporation_mm_day / 24.0) * temp_factor * radiation_factor * (0.5 + 0.5 * seasonal_dry_factor)
		var from_surface := minf(world.surface_water_mm[i], potential_evap)
		world.surface_water_mm[i] -= from_surface
		var remaining_demand := potential_evap - from_surface
		var from_soil := minf(world.soil_water_mm[i], remaining_demand * biome.mean_relative_humidity)
		world.soil_water_mm[i] -= from_soil
		var evap := from_surface + from_soil
		world.evaporation_mm_hour[i] = evap
		world.rainfall_mm_hour[i] = rain
		world.runoff_mm_hour[i] = 0.0

		var percolation := minf(world.soil_water_mm[i], world.soil_water_mm[i] * biome.soil_drainage_fraction_hour)
		var groundwater_room := maxf(biome.groundwater_capacity_mm - world.groundwater_mm[i], 0.0)
		var accepted := minf(percolation, groundwater_room)
		world.soil_water_mm[i] -= accepted
		world.groundwater_mm[i] += accepted
		# A descarga subterrânea alimenta a água superficial local; não desaparece do balanço.
		var release := minf(world.groundwater_mm[i], world.groundwater_mm[i] * biome.groundwater_release_fraction_hour)
		world.groundwater_mm[i] -= release
		world.surface_water_mm[i] += release

		total_rain += rain
		total_evap += evap

	world.total_rainfall_mm += total_rain / maxf(float(world.size()), 1.0)
	world.total_evaporation_mm += total_evap / maxf(float(world.size()), 1.0)

func _infiltration_capacity(biome: BiomeConfig, soil_type: int) -> float:
	match soil_type:
		WorldState.Soil.SAND:
			return biome.infiltration_sand_mm_hour
		WorldState.Soil.LOAM:
			return biome.infiltration_loam_mm_hour
		WorldState.Soil.CLAY:
			return biome.infiltration_clay_mm_hour
		_:
			return biome.infiltration_rock_mm_hour

func _rain_pattern(clock: SimClock, seed_value: int) -> float:
	# Oscilação determinística: preserva reprodutibilidade entre execuções.
	var phase := float(clock.total_hours + seed_value * 17)
	var pulse := 0.55 + 0.45 * sin(phase * 0.017 + sin(phase * 0.0013) * 2.0)
	return maxf(0.0, pulse * 1.65)

func _spatial_variation(index: int) -> float:
	var value := sin(float(index + _seed * 31) * 12.9898) * 43758.5453
	return value - floor(value)

func world_seed_offset() -> int:
	return _seed
