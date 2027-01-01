class_name EnvironmentSummary
extends RefCounted
## Resumos ambientais anuais por região: temperatura, chuva, cheias, seca e exposição à Fuligem.
## Observa o motor horário sem alterá-lo. Chame `record()` depois de cada hora simulada e
## `close_year()` ao fim de cada ano (ou use `run_years()`). Temperatura, lâmina d'água, umidade do solo e
## índices da Fuligem são amostrados a cada `summary_sample_hours`; a chuva é somada hora a hora.
## Mínimos e máximos de temperatura são das amostras (não de cada hora).

var grid := 8
var regions := 64
var _w := 0
var _h := 0
var _hours_per_year := 8640
var _sample_hours := 6
var _region_of := PackedInt32Array()
var _cells := PackedInt32Array()          # células por região
var _cells_land := PackedInt32Array()     # células que não são o canal do rio
var _bounds: Array = []

var _rain_cell := PackedFloat32Array()
var _samples := 0
var _hours := 0
var _t_sum := PackedFloat64Array()
var _t_min := PackedFloat32Array()
var _t_max := PackedFloat32Array()
var _flood_samples := PackedInt32Array()
var _flood_depth_sum := PackedFloat64Array()
var _flood_depth_n := PackedInt32Array()
var _flood_depth_max := PackedFloat32Array()
var _flood_area_sum := PackedFloat64Array()
var _drought_samples := PackedInt32Array()
var _soil_sum := PackedFloat64Array()
var _soil_min := PackedFloat32Array()
var _soot_air := PackedFloat64Array()
var _soot_soil := PackedFloat64Array()
var _soot_water := PackedFloat64Array()
var _soot_total := PackedFloat64Array()
var _vit_sum := PackedFloat64Array()
var _exposure_start := PackedFloat32Array()
var _s_sum := PackedFloat64Array()     # escratch por amostra
var _s_soil := PackedFloat64Array()
var _s_flooded := PackedInt32Array()
var _s_depth := PackedFloat64Array()
var _s_surface := PackedFloat64Array()

func _init(world: WorldState, biome: BiomeConfig) -> void:
	grid = biome.summary_grid
	regions = grid * grid
	_w = world.width
	_h = world.height
	_sample_hours = biome.summary_sample_hours
	_hours_per_year = 24 * biome.days_per_month * biome.months_per_year
	var n := world.size()
	_region_of.resize(n)
	_cells.resize(regions)
	_cells_land.resize(regions)
	for i in n:
		var x := i % _w
		var y := i / _w
		var r := mini(y * grid / _h, grid - 1) * grid + mini(x * grid / _w, grid - 1)
		_region_of[i] = r
		_cells[r] += 1
		if world.landform[i] != WorldState.Landform.CHANNEL:
			_cells_land[r] += 1
	for r in regions:
		var gx := r % grid
		var gy := r / grid
		_bounds.append([gx * _w / grid, gy * _h / grid, (gx + 1) * _w / grid - 1, (gy + 1) * _h / grid - 1])
	_rain_cell.resize(n)
	_exposure_start.resize(n)
	_reset_year(world)

func _reset_year(world: WorldState) -> void:
	_samples = 0
	_hours = 0
	_rain_cell.fill(0.0)
	for array in [_t_sum, _flood_depth_sum, _flood_area_sum, _soil_sum, _soot_air, _soot_soil, _soot_water, _soot_total, _vit_sum,
		_s_sum, _s_soil, _s_depth, _s_surface]:
		array.resize(regions)
		array.fill(0.0)
	for array in [_flood_samples, _flood_depth_n, _drought_samples, _s_flooded]:
		array.resize(regions)
		array.fill(0)
	for array in [_t_min, _soil_min]:
		array.resize(regions)
		array.fill(1e9)
	for array in [_t_max, _flood_depth_max]:
		array.resize(regions)
		array.fill(-1e9)
	_flood_depth_max.fill(0.0)
	_exposure_start = world.soot_exposure.duplicate()

## Chamar depois de cada hora simulada.
func record(world: WorldState, biome: BiomeConfig, clock: SimClock) -> void:
	_hours += 1
	if world.regional_rain_mm_hour > 0.0:
		var rain := world.rainfall_mm_hour
		var acc := _rain_cell
		for i in world.size():
			acc[i] += rain[i]
		_rain_cell = acc
	if clock.total_hours % _sample_hours == 0:
		_sample(world, biome)

func _sample(world: WorldState, biome: BiomeConfig) -> void:
	_samples += 1
	for array in [_s_sum, _s_soil, _s_depth, _s_surface]:
		array.fill(0.0)
	_s_flooded.fill(0)
	var temperature := world.temperature
	var surface := world.surface_water_mm
	var soil := world.soil_water_mm
	var landform := world.landform
	var flood_mm := biome.summary_flood_depth_mm
	var region_of := _region_of
	var t_min := _t_min
	var t_max := _t_max
	var soot_on := world.soot_active
	var it := world.soot_total_index
	var ia := world.soot_air_index
	var is_ := world.soot_soil_index
	var iw := world.soot_water_index
	var iv := world.soot_vitrified_index
	for i in world.size():
		var r := region_of[i]
		var t := temperature[i]
		_s_sum[r] += t
		if t < t_min[r]:
			t_min[r] = t
		if t > t_max[r]:
			t_max[r] = t
		_s_soil[r] += soil[i]
		var s := surface[i]
		_s_surface[r] += s
		if s > flood_mm and landform[i] != WorldState.Landform.CHANNEL:
			_s_flooded[r] += 1
			_s_depth[r] += s
			if s > _flood_depth_max[r]:
				_flood_depth_max[r] = s
		if soot_on:
			_soot_air[r] += ia[i]
			_soot_soil[r] += is_[i]
			_soot_water[r] += iw[i]
			_soot_total[r] += it[i]
			_vit_sum[r] += iv[i]
	_t_min = t_min
	_t_max = t_max
	var cap := maxf(biome.soil_storage_capacity_mm, 1.0)
	for r in regions:
		var cells := float(_cells[r])
		_t_sum[r] += _s_sum[r] / cells
		var soil_frac := _s_soil[r] / cells / cap
		_soil_sum[r] += soil_frac
		if soil_frac < _soil_min[r]:
			_soil_min[r] = soil_frac
		var land := maxf(float(_cells_land[r]), 1.0)
		var flooded_fraction := _s_flooded[r] / land
		_flood_area_sum[r] += flooded_fraction
		if flooded_fraction >= biome.summary_flood_region_fraction:
			_flood_samples[r] += 1
		if _s_flooded[r] > 0:
			_flood_depth_sum[r] += _s_depth[r]
			_flood_depth_n[r] += _s_flooded[r]
		if soil_frac < biome.summary_drought_soil_fraction and _s_surface[r] / cells < 1.0:
			_drought_samples[r] += 1

## Fecha o ano: devolve {"year", "hours", "regions": [ {...}, ... ]} e zera os acumuladores.
func close_year(world: WorldState, year: int) -> Dictionary:
	var rain_region := PackedFloat64Array()
	rain_region.resize(regions)
	for i in world.size():
		rain_region[_region_of[i]] += _rain_cell[i]
	var exposure_gain := PackedFloat64Array()
	var peak := PackedFloat32Array()
	var burn := PackedInt32Array()
	exposure_gain.resize(regions)
	peak.resize(regions)
	burn.resize(regions)
	for i in world.size():
		var r := _region_of[i]
		exposure_gain[r] += world.soot_exposure[i] - _exposure_start[i]
		if world.soot_peak_index[i] > peak[r]:
			peak[r] = world.soot_peak_index[i]
		if world.soot_burn_zone[i] == 1:
			burn[r] += 1
	var sample_days := float(_sample_hours) / 24.0
	var count := maxf(float(_samples), 1.0)
	var rows: Array = []
	for r in regions:
		var cells := float(_cells[r])
		var b: Array = _bounds[r]
		var flood_n := maxi(_flood_depth_n[r], 1)
		rows.append({
			"region": r,
			"x0": b[0], "y0": b[1], "x1": b[2], "y1": b[3],
			"temp_mean_c": _t_sum[r] / count,
			"temp_min_c": _t_min[r],
			"temp_max_c": _t_max[r],
			"rain_mm": rain_region[r] / cells,
			"flood_days": _flood_samples[r] * sample_days,
			"flooded_area_fraction": _flood_area_sum[r] / count,
			"flood_depth_mean_mm": _flood_depth_sum[r] / flood_n if _flood_depth_n[r] > 0 else 0.0,
			"flood_depth_max_mm": _flood_depth_max[r],
			"drought_days": _drought_samples[r] * sample_days,
			"soil_moisture_mean": _soil_sum[r] / count,
			"soil_moisture_min": _soil_min[r],
			"soot_air_mean": _soot_air[r] / cells / count,
			"soot_soil_mean": _soot_soil[r] / cells / count,
			"soot_water_mean": _soot_water[r] / cells / count,
			"soot_total_mean": _soot_total[r] / cells / count,
			"soot_vitrified_mean": _vit_sum[r] / cells / count,
			"soot_exposure": exposure_gain[r] / cells / maxf(float(_hours), 1.0),
			"soot_peak_index": peak[r],
			"burn_zone_fraction": burn[r] / cells,
		})
	var result := {"year": year, "hours": _hours, "regions": rows}
	_reset_year(world)
	return result

## Simula `years` anos e devolve um resumo por ano.
func run_years(sim: Simulation, years: int) -> Array:
	var out: Array = []
	for y in years:
		for h in _hours_per_year:
			sim.step(1)
			record(sim.world, sim.biome, sim.clock)
		out.append(close_year(sim.world, sim.clock.year() - 1))
	return out

static func mean_of(summary: Dictionary, key: String) -> float:
	var total := 0.0
	var rows: Array = summary["regions"]
	for row in rows:
		total += row[key]
	return total / maxf(rows.size(), 1)

static func to_csv(summaries: Array) -> String:
	if summaries.is_empty():
		return ""
	var keys: Array = summaries[0]["regions"][0].keys()
	var lines := PackedStringArray(["year," + ",".join(PackedStringArray(keys))])
	for summary in summaries:
		for row in summary["regions"]:
			var cells := PackedStringArray([str(summary["year"])])
			for key in keys:
				var v = row[key]
				cells.append(str(v) if v is int else "%.4f" % v)
			lines.append(",".join(cells))
	return "\n".join(lines) + "\n"
