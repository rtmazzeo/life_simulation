class_name SolarCycle
extends SimSystem
## Nascer, meio-dia, pôr do sol e noite. A luz por célula considera a encosta:
## de manhã as faces leste recebem mais sol; à tarde, as faces oeste.

func setup(world: WorldState, biome: BiomeConfig, clock: SimClock) -> void:
	step(world, biome, clock)

## Retorna [nascer, pôr] como frações do dia.
static func sun_times(biome: BiomeConfig, clock: SimClock) -> Vector2:
	var hours := biome.daylight_hours + biome.daylight_seasonal_hours * 0.5 * clock.season_wave()
	var half := clampf(hours / 24.0, 0.0, 1.0) * 0.5
	return Vector2(0.5 - half, 0.5 + half)

func step(world: WorldState, biome: BiomeConfig, clock: SimClock) -> void:
	var times := sun_times(biome, clock)
	var t := clock.day_fraction()
	if t <= times.x or t >= times.y:
		world.sun_intensity = 0.0
		world.light.fill(0.0)
		return

	var progress := (t - times.x) / (times.y - times.x)  # 0 nascer, 1 pôr
	var elevation := sin(PI * progress)
	world.sun_intensity = elevation * biome.solar_intensity

	# Vetor do sol: x positivo = leste; z = altura.
	var sun := Vector3(cos(PI * progress), 0.0, maxf(elevation, 0.05)).normalized()
	var inv_cell := 1.0 / biome.cell_size
	for i in world.size():
		var normal := Vector3(-world.grad_x[i] * inv_cell, -world.grad_y[i] * inv_cell, 1.0).normalized()
		var facing := maxf(normal.dot(sun), 0.0) / sun.z  # 1 em terreno plano
		world.light[i] = clampf(world.sun_intensity * facing, 0.0, 1.0)
