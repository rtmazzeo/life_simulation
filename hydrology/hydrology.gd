class_name Hydrology
extends SimSystem
## Balanço hídrico por célula com escoamento lateral e rio.
## Unidades: lâminas em mm equivalentes por célula; volume (m³) = mm/1000 × cell_size².
##
## Ordem física de cada hora:
##  1. vertical: chuva + água superficial infiltram, evaporam, percolam e recarregam;
##  2. rio: entra na célula 0 do canal e atravessa o canal em cascata, retendo o nível
##     (curva-chave) e passando o excedente; o que passa da última célula sai do mapa;
##  3. lateral: células vizinhas trocam água pela diferença de nível (permite cheia,
##     enchimento de corixos/lagoas e retorno); a água que alcança a borda sul sai.
## Toda água que entra ou sai do mapa é contabilizada em WorldState.

const WET_EPS := 0.01   # mm; abaixo disso a célula é considerada seca no escoamento

var _seed: int
var _bed_mm := PackedFloat32Array()        # altitude em mm (cota do fundo)
var _spatial := PackedFloat32Array()       # fator espacial da chuva, fixo por célula
var _infil_rate := PackedFloat32Array()    # mm/h por tipo de solo
var _reverse := false

func _init(seed_value: int = 1) -> void:
	_seed = seed_value

func setup(world: WorldState, biome: BiomeConfig, _clock: SimClock) -> void:
	var n := world.size()
	_bed_mm.resize(n)
	_spatial.resize(n)
	_infil_rate.resize(n)
	for i in n:
		_bed_mm[i] = world.altitude[i] * 1000.0
		_spatial[i] = 0.82 + 0.36 * _spatial_variation(i)
		_infil_rate[i] = _infiltration_capacity(biome, world.soil[i])
	world.soil_water_mm.fill(biome.soil_storage_capacity_mm * 0.35)
	world.groundwater_mm.fill(biome.groundwater_capacity_mm * 0.25)
	world.surface_water_mm.fill(0.0)
	if biome.river_enabled:
		var depth := biome.river_low_depth_mm
		for i in world.river_path:
			world.surface_water_mm[i] = depth
	world.total_rainfall_mm = 0.0
	world.total_evaporation_mm = 0.0
	world.total_runoff_out_mm = 0.0
	world.total_river_in_mm = 0.0
	world.total_river_out_mm = 0.0

# ------------------------------------------------------------------ utilidades

static func mm_to_m3(mm: float, cell_size: float) -> float:
	return mm / 1000.0 * cell_size * cell_size

static func m3_to_mm(m3: float, cell_size: float) -> float:
	return m3 * 1000.0 / (cell_size * cell_size)

## Vazão do rio (m³/s): estiagem + pulso gaussiano de cheia, periódico no ano.
static func river_discharge(biome: BiomeConfig, year_fraction: float) -> float:
	var delta := absf(year_fraction - biome.river_flood_peak_year_fraction)
	delta = minf(delta, 1.0 - delta)
	var pulse := exp(-0.5 * pow(delta / biome.river_flood_width_year_fraction, 2.0))
	return biome.river_base_discharge_m3s + (biome.river_flood_peak_m3s - biome.river_base_discharge_m3s) * pulse

## Profundidade que o canal mantém para uma vazão (curva-chave), em mm.
static func river_stage_mm(biome: BiomeConfig, discharge: float) -> float:
	var ratio := maxf(discharge, 0.0) / maxf(biome.river_base_discharge_m3s, 0.001)
	return biome.river_low_depth_mm * pow(ratio, biome.river_rating_exponent)

# ------------------------------------------------------------------ passo horário

func step(world: WorldState, biome: BiomeConfig, clock: SimClock) -> void:
	var n := world.size()
	var inv_n := 1.0 / maxf(float(n), 1.0)

	# Chuva esperada nesta hora.
	var month_index := clampi(clock.month() - 1, 0, maxi(biome.monthly_rainfall_weights.size() - 1, 0))
	var weight_sum := 0.0
	for weight in biome.monthly_rainfall_weights:
		weight_sum += maxf(weight, 0.0)
	var month_weight := 0.0
	if not biome.monthly_rainfall_weights.is_empty():
		month_weight = maxf(biome.monthly_rainfall_weights[month_index], 0.0) / maxf(weight_sum, 0.000001)
	var monthly_rain := biome.annual_rainfall_mm * month_weight
	var expected_hourly_rain := monthly_rain / maxf(float(clock.days_per_month * clock.hours_per_day), 1.0)
	var seasonal_dry_factor := 0.65 + 0.35 * sin(TAU * (clock.year_fraction() - 0.25))
	var base_rain := expected_hourly_rain * _rain_pattern(clock, _seed)
	var evap_scale := (biome.dry_season_evaporation_mm_day / 24.0) * (0.5 + 0.5 * seasonal_dry_factor)
	var evap_temp := biome.evaporation_temperature_factor
	var humidity := biome.mean_relative_humidity
	var soil_cap := biome.soil_storage_capacity_mm
	var gw_cap := biome.groundwater_capacity_mm
	var drain := biome.soil_drainage_fraction_hour
	var release_fraction := biome.groundwater_release_fraction_hour

	# Cópias locais (escrita em lote; atribuídas de volta no fim, sem copiar por célula).
	var surface := world.surface_water_mm
	var soil_water := world.soil_water_mm
	var ground := world.groundwater_mm
	var rain_out := world.rainfall_mm_hour
	var evap_out := world.evaporation_mm_hour
	var temperature := world.temperature
	var light := world.light
	var spatial := _spatial
	var rate := _infil_rate

	var total_rain := 0.0
	var total_evap := 0.0
	for i in n:
		var rain := base_rain * spatial[i]
		var s := surface[i] + rain
		var sw := soil_water[i]
		var infiltrated := minf(s, minf(maxf(soil_cap - sw, 0.0), rate[i]))
		sw += infiltrated
		s -= infiltrated

		var potential := evap_scale * maxf(0.0, 1.0 + (temperature[i] - 26.0) * evap_temp) * (0.15 + 0.85 * light[i])
		var from_surface := minf(s, potential)
		s -= from_surface
		var from_soil := minf(sw, (potential - from_surface) * humidity)
		sw -= from_soil

		var gw := ground[i]
		var percolation := minf(sw * drain, maxf(gw_cap - gw, 0.0))
		sw -= percolation
		gw += percolation
		var release := gw * release_fraction
		gw -= release
		s += release

		surface[i] = s
		soil_water[i] = sw
		ground[i] = gw
		rain_out[i] = rain
		evap_out[i] = from_surface + from_soil
		total_rain += rain
		total_evap += from_surface + from_soil

	# Rio.
	var river_in := 0.0
	var river_out := 0.0
	var path := world.river_path
	if biome.river_enabled and path.size() > 0:
		var discharge := river_discharge(biome, clock.year_fraction())
		world.river_discharge_m3s = discharge
		river_in = m3_to_mm(discharge * 3600.0, biome.cell_size)
		var target := river_stage_mm(biome, discharge)
		var carry := river_in
		for i in path:
			var v := surface[i] + carry
			if v > target:
				carry = v - target
				surface[i] = target
			else:
				carry = 0.0
				surface[i] = v
		river_out = carry

	# Escoamento lateral entre vizinhos (varredura alternada para não privilegiar uma direção).
	_lateral(surface, world.width, world.height, biome.surface_exchange_coefficient)

	# Saída pela borda de jusante (sul), fora do canal.
	var edge_out := 0.0
	var fraction := biome.edge_drainage_fraction_hour
	var last_row := (world.height - 1) * world.width
	for x in world.width:
		var i := last_row + x
		if world.landform[i] == WorldState.Landform.CHANNEL:
			continue
		var out := surface[i] * fraction
		surface[i] -= out
		edge_out += out

	world.surface_water_mm = surface
	world.soil_water_mm = soil_water
	world.groundwater_mm = ground
	world.rainfall_mm_hour = rain_out
	world.evaporation_mm_hour = evap_out

	world.total_rainfall_mm += total_rain * inv_n
	world.total_evaporation_mm += total_evap * inv_n
	world.total_river_in_mm += river_in * inv_n
	world.total_river_out_mm += river_out * inv_n
	world.total_runoff_out_mm += edge_out * inv_n

## Troca pares de vizinhos (leste e sul) pela diferença de nível da água. Conserva massa:
## o que sai de uma célula entra na outra.
func _lateral(surface: PackedFloat32Array, w: int, h: int, k: float) -> void:
	if k <= 0.0:
		return
	var bed := _bed_mm
	_reverse = not _reverse
	for yy in h:
		var y := (h - 1 - yy) if _reverse else yy
		var row := y * w
		var has_south := y < h - 1
		for xx in w:
			var x := (w - 1 - xx) if _reverse else xx
			var i := row + x
			var si := surface[i]
			var hi := bed[i] + si
			# Vizinho horizontal (no sentido da varredura) e vizinho abaixo.
			var jx := x + (-1 if _reverse else 1)
			if jx >= 0 and jx < w:
				var j := row + jx
				var sj := surface[j]
				if si > WET_EPS or sj > WET_EPS:
					var dh := hi - (bed[j] + sj)
					if dh > 0.0:
						var t := minf(k * dh, si)
						si -= t
						hi -= t
						surface[j] = sj + t
					else:
						var t := minf(-k * dh, sj)
						si += t
						hi += t
						surface[j] = sj - t
			var jy := y + (-1 if _reverse else 1)
			if jy >= 0 and jy < h:
				var j := jy * w + x
				var sj := surface[j]
				if si > WET_EPS or sj > WET_EPS:
					var dh := hi - (bed[j] + sj)
					if dh > 0.0:
						var t := minf(k * dh, si)
						si -= t
						surface[j] = sj + t
					else:
						var t := minf(-k * dh, sj)
						si += t
						surface[j] = sj - t
			surface[i] = si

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
