class_name TerrainGenerator
extends RefCounted
## Gera relevo determinístico com altitude absoluta, tipos de solo e formas do relevo.
## Com `river_enabled`, o terreno é hidrologicamente coerente: um rio entra pela borda
## norte e sai pela sul, com várzea, corixos, lagoas e capões. Sem rio, é relevo fractal.

static func generate(world: WorldState, biome: BiomeConfig, seed_value: int) -> void:
	world.landform.fill(WorldState.Landform.UPLAND)
	world.river_path = PackedInt32Array()
	if biome.river_enabled:
		_generate_varzea(world, biome, seed_value)
	else:
		_generate_fractal(world, biome, seed_value)
	_derive(world, biome, seed_value)

# ---------------------------------------------------------------- relevo fractal

static func _generate_fractal(world: WorldState, biome: BiomeConfig, seed_value: int) -> void:
	var height_noise := FastNoiseLite.new()
	height_noise.seed = seed_value
	height_noise.frequency = 1.0 / maxf(biome.relief_scale, 1.0)
	height_noise.fractal_octaves = 4
	height_noise.fractal_gain = 0.4
	for y in world.height:
		for x in world.width:
			var n := clampf(height_noise.get_noise_2d(x, y) * 0.8 + 0.5, 0.0, 1.0)
			world.altitude[world.index(x, y)] = lerpf(biome.min_altitude_m, biome.max_altitude_m, n)

# ---------------------------------------------------------------- Várzea

## Superfície da várzea (m acima da altitude mínima): cai de norte (y = 0) para sul.
static func _floodplain_surface(biome: BiomeConfig, y: int, height: int) -> float:
	return 4.0 + biome.floodplain_drop_m * (1.0 - float(y) / maxf(float(height - 1), 1.0))

## Quantidade escalada pela área do mapa. Zero desliga o elemento; acima de zero, mínimo 1.
static func _count(base: int, world: WorldState) -> int:
	if base <= 0:
		return 0
	var ratio := float(world.size()) / 9216.0
	return maxi(1, roundi(base * ratio))

static func _generate_varzea(world: WorldState, biome: BiomeConfig, seed_value: int) -> void:
	var w := world.width
	var h := world.height
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 13
	var relief := biome.max_altitude_m - biome.min_altitude_m
	var fp_half := biome.floodplain_half_width_fraction * w
	var terrace_w := maxf(0.22 * w, 2.0)
	var terrace_rise := relief - 4.0 - biome.floodplain_drop_m - 1.0

	# Eixo do rio: serpenteia, mas entra na borda norte e sai na sul.
	var amp1 := 0.07 * w
	var amp2 := 0.025 * w
	var phase1 := rng.randf() * TAU
	var phase2 := rng.randf() * TAU
	var centre := PackedFloat32Array()
	centre.resize(h)
	for y in h:
		var c := 0.5 * w + amp1 * sin(TAU * y / (h * 0.8) + phase1) + amp2 * sin(TAU * y / (h * 0.31) + phase2)
		centre[y] = clampf(c, 3.0, w - 4.0)

	var low_noise := FastNoiseLite.new()
	low_noise.seed = seed_value
	low_noise.frequency = 1.0 / maxf(0.4 * w, 4.0)
	var detail_noise := FastNoiseLite.new()
	detail_noise.seed = seed_value + 5
	detail_noise.frequency = 1.0 / maxf(0.12 * w, 3.0)

	# Altura (m acima da mínima) = várzea + dique natural + terraços.
	var above := PackedFloat32Array()
	above.resize(w * h)
	for y in h:
		var surface := _floodplain_surface(biome, y, h)
		for x in w:
			var d := absf(x - centre[y])
			var t := smoothstep(0.0, 1.0, (d - fp_half) / terrace_w)
			var levee := 0.5 * exp(-pow((d - 1.8) / 1.2, 2.0))
			above[y * w + x] = surface + 0.35 * low_noise.get_noise_2d(x, y) * (1.0 - t) \
				+ levee * (1.0 - t) + t * (terrace_rise + 3.0 * detail_noise.get_noise_2d(x, y))

	var tag := world.landform

	# Lagoas: depressões da várzea, longe do canal.
	for k in _count(biome.lagoa_count, world):
		var cy := rng.randi_range(maxi(int(0.1 * h), 1), maxi(int(0.9 * h), 2))
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var dist := rng.randf_range(6.0, maxf(fp_half - 4.0, 7.0)) * minf(w / 96.0, 1.0) + 3.0
		var cx := clampf(centre[clampi(cy, 0, h - 1)] + side * dist, 2.0, w - 3.0)
		var radius := rng.randf_range(2.5, 5.0) * maxf(w / 96.0, 0.5)
		var depth := rng.randf_range(1.0, 1.8)
		_stamp(world, above, cx, cy, radius, -depth, WorldState.Landform.LAGOA, 0.35)

	# Capões: elevações da várzea que não alagam.
	for k in _count(biome.capao_count, world):
		var cy := rng.randi_range(maxi(int(0.05 * h), 1), maxi(int(0.95 * h), 2))
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var dist := rng.randf_range(4.0, maxf(fp_half - 2.0, 5.0)) * minf(w / 96.0, 1.0) + 2.0
		var cx := clampf(centre[clampi(cy, 0, h - 1)] + side * dist, 2.0, w - 3.0)
		var radius := rng.randf_range(2.0, 3.5) * maxf(w / 96.0, 0.5)
		var rise := rng.randf_range(1.2, 2.5)
		_stamp(world, above, cx, cy, radius, rise, WorldState.Landform.CAPAO, 0.4)

	# Corixos: canais laterais temporários que saem do rio e voltam a ele mais abaixo.
	var corixos := _count(biome.corixo_count, world)
	for k in corixos:
		var y0 := int((0.08 + 0.7 * (k + rng.randf() * 0.6) / corixos) * h)
		var length := rng.randf_range(0.18, 0.30) * h
		var y1 := mini(int(y0 + length), h - 2)
		var side := 1.0 if k % 2 == 0 else -1.0
		var reach := minf(rng.randf_range(0.10, 0.20) * w, fp_half - 3.0)
		var wiggle_phase := rng.randf() * TAU
		var previous := Vector2i(-1, -1)
		var samples := maxi(int(length * 4.0), 8)
		for n in samples + 1:
			var s := float(n) / samples
			var yy := lerpf(y0, y1, s)
			var xx := centre[clampi(roundi(yy), 0, h - 1)] + side * reach * pow(sin(PI * s), 0.8) + 1.2 * sin(s * 14.0 + wiggle_phase) * sin(PI * s)
			var cell := Vector2i(clampi(roundi(xx), 1, w - 2), clampi(roundi(yy), 0, h - 1))
			for c in _connect(previous, cell):
				_carve_corixo(world, above, biome, c)
			previous = cell

	# Canal principal: uma célula de largura, caminho 4-conectado da entrada à saída.
	var xi := PackedInt32Array()
	xi.resize(h)
	for y in h:
		xi[y] = roundi(centre[y])
	var path := PackedInt32Array()
	for y in h:
		var target := xi[y + 1] if y < h - 1 else xi[y]
		var x := xi[y]
		path.append(world.index(x, y))
		while x != target:
			x += 1 if target > x else -1
			path.append(world.index(x, y))
	for i in path:
		var y := i / w
		above[i] = _floodplain_surface(biome, y, h) - biome.river_bank_depth_m
		tag[i] = WorldState.Landform.CHANNEL
	world.river_path = path

	for i in w * h:
		world.altitude[i] = clampf(biome.min_altitude_m + above[i], biome.min_altitude_m, biome.max_altitude_m)
		if tag[i] == WorldState.Landform.UPLAND:
			var d := absf((i % w) - centre[i / w])
			if d <= fp_half:
				tag[i] = WorldState.Landform.FLOODPLAIN

## Aplica uma depressão (delta < 0) ou elevação (delta > 0) gaussiana e marca as células centrais.
static func _stamp(world: WorldState, above: PackedFloat32Array, cx: float, cy: float,
		radius: float, delta: float, form: int, threshold: float) -> void:
	var reach := int(ceil(radius * 2.0))
	for y in range(maxi(int(cy) - reach, 0), mini(int(cy) + reach + 1, world.height)):
		for x in range(maxi(int(cx) - reach, 0), mini(int(cx) + reach + 1, world.width)):
			var factor := exp(-(pow(x - cx, 2.0) + pow(y - cy, 2.0)) / (radius * radius))
			var i := world.index(x, y)
			above[i] += delta * factor
			if factor > threshold:
				world.landform[i] = form

## Células entre duas amostras consecutivas, sem saltos diagonais (conexão por lados).
static func _connect(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if a.x < 0:
		cells.append(b)
		return cells
	var p := a
	while p != b:
		if p.x != b.x:
			p.x += signi(b.x - p.x)
			cells.append(p)
		if p.y != b.y:
			p.y += signi(b.y - p.y)
			cells.append(p)
	return cells

static func _carve_corixo(world: WorldState, above: PackedFloat32Array, biome: BiomeConfig, c: Vector2i) -> void:
	var i := world.index(c.x, c.y)
	above[i] = minf(above[i], _floodplain_surface(biome, c.y, world.height) - 1.3)
	world.landform[i] = WorldState.Landform.CORIXO

# ---------------------------------------------------------------- derivadas

static func _derive(world: WorldState, biome: BiomeConfig, seed_value: int) -> void:
	var soil_noise := FastNoiseLite.new()
	soil_noise.seed = seed_value + 1
	soil_noise.frequency = 2.0 / maxf(biome.relief_scale, 1.0)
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
	if biome.river_enabled:
		match world.landform[i]:
			WorldState.Landform.CHANNEL:
				return WorldState.Soil.SAND
			WorldState.Landform.CORIXO, WorldState.Landform.LAGOA:
				return WorldState.Soil.CLAY
			WorldState.Landform.CAPAO:
				return WorldState.Soil.SAND if n < 0.0 else WorldState.Soil.LOAM
			WorldState.Landform.FLOODPLAIN:
				if n < -0.25:
					return WorldState.Soil.SAND
				return WorldState.Soil.CLAY if n > 0.0 else WorldState.Soil.LOAM
		# Terra firme: encostas íngremes e o topo são rochosos (declive em m/m).
		if world.slope[i] / maxf(biome.cell_size, 0.01) > 0.10:
			return WorldState.Soil.ROCK
		if world.altitude[i] > biome.max_altitude_m - (biome.max_altitude_m - biome.min_altitude_m) * 0.08:
			return WorldState.Soil.ROCK
		return WorldState.Soil.SAND if n < -0.2 else (WorldState.Soil.CLAY if n > 0.2 else WorldState.Soil.LOAM)
	var relief := maxf(biome.max_altitude_m - biome.min_altitude_m, 1.0)
	if world.slope[i] > 0.18 or world.altitude[i] > biome.min_altitude_m + relief * 0.88:
		return WorldState.Soil.ROCK
	if n < -0.2:
		return WorldState.Soil.SAND
	if n > 0.2:
		return WorldState.Soil.CLAY
	return WorldState.Soil.LOAM
