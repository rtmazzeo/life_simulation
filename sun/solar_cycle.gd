class_name SolarCycle
extends SimSystem
## Ciclo solar com latitude, declinação sazonal e orientação das encostas.

func setup(world: WorldState, biome: BiomeConfig, clock: SimClock) -> void:
	step(world, biome, clock)

static func solar_declination(year_fraction: float) -> float:
	return deg_to_rad(23.44) * sin(TAU * (year_fraction - 0.218))

static func day_length_hours(latitude_degrees: float, year_fraction: float) -> float:
	var latitude := deg_to_rad(latitude_degrees)
	var declination := solar_declination(year_fraction)
	var denominator := cos(latitude) * cos(declination)
	if absf(denominator) < 0.00001:
		return 24.0 if sin(latitude) * sin(declination) > 0.0 else 0.0
	var cosine_hour_angle := -tan(latitude) * tan(declination)
	var hour_angle := acos(clampf(cosine_hour_angle, -1.0, 1.0))
	return 24.0 * hour_angle / PI

func step(world: WorldState, biome: BiomeConfig, clock: SimClock) -> void:
	var latitude := deg_to_rad(biome.latitude_degrees)
	var declination := solar_declination(clock.year_fraction())
	var solar_hour_angle := TAU * (clock.day_fraction() - 0.5)
	var sin_elevation := sin(latitude) * sin(declination) + cos(latitude) * cos(declination) * cos(solar_hour_angle)
	var elevation := maxf(sin_elevation, 0.0)
	world.sun_intensity = elevation * biome.solar_intensity
	if elevation <= 0.0:
		world.light.fill(0.0)
		return

	# Componentes leste/norte/vertical do vetor solar.
	var east := -cos(declination) * sin(solar_hour_angle)
	var north := cos(latitude) * sin(declination) - sin(latitude) * cos(declination) * cos(solar_hour_angle)
	var sun := Vector3(east, -north, elevation).normalized()
	var inv_cell := 1.0 / maxf(biome.cell_size, 0.01)
	for i in world.size():
		var normal := Vector3(-world.grad_x[i] * inv_cell, -world.grad_y[i] * inv_cell, 1.0).normalized()
		world.light[i] = clampf(maxf(normal.dot(sun), 0.0) * biome.solar_intensity, 0.0, 1.0)
