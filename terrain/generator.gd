class_name TerrainGenerator
extends RefCounted
## Gera relevo determinístico com altitude absoluta e tipos de solo.

static func generate(world: WorldState, biome: BiomeConfig, seed_value: int) -> void:
	var height_noise := FastNoiseLite.new()
	height_noise.seed = seed_value
	height_noise.frequency = 1.0 / maxf(biome.relief_scale, 1.0)
	height_noise.fractal_octaves = 4
	height_noise.fractal_gain = 0.4

	var soil_noise := FastNoiseLite.new()
	soil_noise.seed = seed_value + 1
	soil_noise.frequency = 2.0 / maxf(biome.relief_scale, 1.0)

	for y in world.height:
		for x in world.width:
			var i := world.index(x, y)
			var n := clampf(height_noise.get_noise_2d(x, y) * 0.8 + 0.5, 0.0, 1.0)
			world.altitude[i] = lerpf(biome.min_altitude_m, biome.max_altitude_m, n)

	for y in world.height:
		for x in world.width:
			var i := world.index(x, y)
			var west := world.altitude[world.index(maxi(x - 1, 0), y)]
			var east := world.altitude[world.index(mini(x + 1, world.width - 1), y)]
			var north := world.altitude[world.index(x, maxi(y - 1, 0))]
			var south := world.altitude[world.index(x, mini(y + 1, world.height - 1))]
			var dx := 1.0 if x == 0 or x == world.width - 1 else 2.0
			var dy := 1.0 if y == 0 or y == world.height - 1 else 2.0
			world.grad_x[i] = (east - west) / dx
			world.grad_y[i] = (south - north) / dy
			world.slope[i] = Vector2(world.grad_x[i], world.grad_y[i]).length()
			world.soil[i] = _pick_soil(world, biome, i, soil_noise.get_noise_2d(x, y))

	world.mean_altitude = WorldState.average(world.altitude)

static func _pick_soil(world: WorldState, biome: BiomeConfig, i: int, n: float) -> int:
	var relief := maxf(biome.max_altitude_m - biome.min_altitude_m, 1.0)
	if world.slope[i] > 0.18 or world.altitude[i] > biome.min_altitude_m + relief * 0.88:
		return WorldState.Soil.ROCK
	if n < -0.2:
		return WorldState.Soil.SAND
	if n > 0.2:
		return WorldState.Soil.CLAY
	return WorldState.Soil.LOAM
