class_name Climate
extends SimSystem
## Tempo e clima regionais, com eventos estocásticos determinísticos (mesma semente, mesmo clima).
##
## Escreve em WorldState, a cada hora: chuva por célula (`rainfall_mm_hour`), nuvens, vento,
## pressão de vapor, anomalia de temperatura e vazão do rio. A hidrologia, a luz e a
## temperatura consomem esses campos; a chuva é um balanço, não um sorteio solto:
## a taxa de eventos é calibrada para que a média anual seja `annual_rainfall_mm`.
##
## Eventos:
##  - Convectivo: pancada curta (1–6 h), forte, irregular no espaço, mais à tarde.
##  - Frontal: chuva longa (10–40 h), fraca e quase uniforme. Na seca é a frente fria (friagem):
##    esfria vários graus por 2–4 dias e vira o vento para o sul.
##  - Onda de calor (ago–nov): aquece e seca o ar por 3–6 dias.
##  - Veranico (estação chuvosa): pausa de 7–20 dias na chuva, céu limpo.
## Além disso, cada ano sorteia uma anomalia de chuva, e a vazão do rio segue a chuva da bacia
## com atraso (média móvel exponencial), de modo que anos secos têm cheias menores.

enum Kind { CONVECTIVE, FRONTAL, HEAT_WAVE, VERANICO }

const ES_MIN := -5.0
const ES_ENTRIES := 240          # -5 a 55 °C em passos de 0,25 °C
const FRONT_SPATIAL_SIGMA := 0.25
const VERANICO_RAIN_FACTOR := 0.12
const WET_MONTHS_VERANICO := [11, 12, 1, 2, 3]
const HEAT_MONTHS := [8, 9, 10, 11]
const COLD_FRONT_MONTHS := [5, 6, 7, 8, 9]
## Fração das frentes de maio a setembro que chegam frias o bastante para ser friagem.
const COLD_FRONT_FRACTION := 0.4

static var _es_table := PackedFloat32Array()

var _seed: int
var _rng := RandomNumberGenerator.new()
var _events: Array[Dictionary] = []
var _field := PackedFloat32Array()   # padrão espacial periódico (-1..1)
var _mean_conv := 1.0
var _mean_front := 1.0
var _e_conv := 20.0                  # mm esperados por evento convectivo / frontal
var _e_front := 36.0
var _anomaly := 1.0
var _year := -1
var _basin := 0.0
var _q_lo := 0.0
var _q_hi := 1.0
var _veranico_comp := 1.0
var _off_conv := Vector2i.ZERO
var _off_front := Vector2i.ZERO
var _rain_dirty := false
var _weights := PackedFloat32Array()
var _weight_sum := 1.0
var _weight_max := 1.0

## Quantos eventos de cada tipo já começaram (para testes e relatórios).
var event_counts := {"convectiva": 0, "frontal": 0, "friagem": 0, "onda_de_calor": 0, "veranico": 0}

func _init(seed_value: int = 1) -> void:
	_seed = seed_value

# ------------------------------------------------------------------ vapor de água

static func saturation_kpa(temperature_c: float) -> float:
	return 0.6108 * exp(17.27 * temperature_c / (temperature_c + 237.3))

## Tabela de pressão de vapor de saturação (kPa), índice = int((T + 5) * 4).
static func es_table() -> PackedFloat32Array:
	if _es_table.is_empty():
		_es_table.resize(ES_ENTRIES)
		for k in ES_ENTRIES:
			_es_table[k] = saturation_kpa(ES_MIN + k * 0.25)
	return _es_table

# ------------------------------------------------------------------ preparo

func setup(world: WorldState, biome: BiomeConfig, clock: SimClock) -> void:
	world.climate_active = true
	_rng.seed = _seed * 104729 + 7
	_weights = biome.monthly_rainfall_weights
	_weight_sum = 0.0
	_weight_max = 0.000001
	for weight in _weights:
		_weight_sum += maxf(weight, 0.0)
		_weight_max = maxf(_weight_max, weight)
	_weight_sum = maxf(_weight_sum, 0.000001)
	_build_field(world)
	_compute_means(world.width, world.height, biome.storm_patchiness)
	_calibrate_events()
	var p_veranico := clampf(biome.veranicos_per_year * 13.5 / (WET_MONTHS_VERANICO.size() * float(biome.days_per_month)), 0.0, 0.8)
	_veranico_comp = 1.0 / (1.0 - p_veranico * (1.0 - VERANICO_RAIN_FACTOR))
	_calibrate_river(biome)
	_new_year(biome)
	_year = clock.year()
	world.vapor_pressure_kpa = biome.mean_relative_humidity * saturation_kpa(biome.temperature_mean)
	world.cloud_cover = 0.15
	_set_wind(world, biome, biome.wind_mean_speed_ms, 0.0, true)
	world.river_discharge_m3s = _discharge(biome)

## Soma de ondas senoidais com números inteiros de ciclos: periódica, sem emendas.
func _build_field(world: WorldState) -> void:
	var w := world.width
	var h := world.height
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed * 31 + 11
	var waves := []
	for k in 7:
		var kx := rng.randi_range(-3, 3)
		var ky := rng.randi_range(0, 3)
		if kx == 0 and ky == 0:
			kx = 1
		waves.append([kx, ky, rng.randf() * TAU])
	_field.resize(w * h)
	var peak := 0.000001
	for y in h:
		for x in w:
			var v := 0.0
			for wave in waves:
				v += sin(TAU * (wave[0] * float(x) / w + wave[1] * float(y) / h) + wave[2])
			_field[y * w + x] = v
			peak = maxf(peak, absf(v))
	for i in _field.size():
		_field[i] /= peak

func _calibrate_events() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed * 17 + 3
	var sum_c := 0.0
	var sum_f := 0.0
	var draws := 4000
	for k in draws:
		var c := _draw_convective(rng)
		sum_c += c.peak * _shape_sum(c.rain_dur)
		var f := _draw_frontal(rng)
		sum_f += f.peak * _shape_sum(f.rain_dur)
	_e_conv = sum_c / draws
	_e_front = sum_f / draws

static func _shape_sum(duration: int) -> float:
	var total := 0.0
	for a in duration:
		total += sin(PI * (a + 0.5) / duration)
	return total

static func _draw_convective(rng: RandomNumberGenerator) -> Dictionary:
	var duration := mini(1 + int(-log(maxf(1.0 - rng.randf(), 0.000001)) * 1.5), 6)
	return {"rain_dur": duration, "life": duration, "peak": minf(10.0 * exp(0.6 * rng.randfn()), 60.0)}

static func _draw_frontal(rng: RandomNumberGenerator) -> Dictionary:
	var duration := 10 + rng.randi_range(0, 30)
	return {"rain_dur": duration, "life": duration + 12, "peak": minf(1.2 * exp(0.4 * rng.randfn()), 6.0)}

# ------------------------------------------------------------------ calendário

func _weight(month: int) -> float:
	if _weights.is_empty():
		return 1.0 / 12.0
	return maxf(_weights[clampi(month - 1, 0, _weights.size() - 1)], 0.0)

## Chuva esperada do mês (mm), com a anomalia do ano.
func _month_mm(biome: BiomeConfig, month: int) -> float:
	return biome.annual_rainfall_mm * _weight(month) / _weight_sum

func _wetness(month: int) -> float:
	return _weight(month) / _weight_max

## Posição do mês entre o mais seco (-1) e o mais úmido (+1), em torno da média do ano.
func _season_index(month: int) -> float:
	var mean_w := _weight_sum / maxi(_weights.size(), 1) / _weight_max
	var lo := 1.0
	for weight in _weights:
		lo = minf(lo, weight / _weight_max)
	return clampf((_wetness(month) - mean_w) / maxf(maxf(1.0 - mean_w, mean_w - lo), 0.000001), -1.0, 1.0)

func _new_year(biome: BiomeConfig) -> void:
	_anomaly = clampf(1.0 + biome.rain_interannual_variability * _rng.randfn(), 0.55, 1.6)

## Vazão que o clima médio produz: define a escala (mínimo/máximo) da resposta da bacia.
func _calibrate_river(biome: BiomeConfig) -> void:
	var hours_month := biome.days_per_month * 24
	var tau := maxf(biome.river_basin_response_days * 24.0, 1.0)
	var k := 1.0 - exp(-1.0 / tau)
	var state := 0.0
	var lo := INF
	var hi := -INF
	for year in 6:
		if year == 5:
			_basin = state
		for month in range(1, biome.months_per_year + 1):
			var expected := _month_mm(biome, month) / hours_month
			for h in hours_month:
				state += (expected - state) * k
				if year == 5:
					lo = minf(lo, state)
					hi = maxf(hi, state)
	_q_lo = lo
	_q_hi = maxf(hi, lo + 0.000001)

func _discharge(biome: BiomeConfig) -> float:
	var level := clampf((_basin - _q_lo) / (_q_hi - _q_lo), 0.0, 1.7)
	return biome.river_base_discharge_m3s + (biome.river_flood_peak_m3s - biome.river_base_discharge_m3s) * level

# ------------------------------------------------------------------ eventos

func _has(kind: int) -> bool:
	for e in _events:
		if e.kind == kind:
			return true
	return false

func _add_event(kind: int, data: Dictionary) -> void:
	data["kind"] = kind
	data["age"] = 0
	_events.append(data)

func _spawn(world: WorldState, biome: BiomeConfig, month: int, hour: int) -> void:
	var hours_month := float(biome.days_per_month * 24)
	var veranico := _has(Kind.VERANICO)
	var factor := VERANICO_RAIN_FACTOR if veranico else 1.0
	var mm := _month_mm(biome, month) * _anomaly * factor
	if month in WET_MONTHS_VERANICO:
		mm *= _veranico_comp
	var wetness := _wetness(month)
	var share := lerpf(biome.frontal_share_dry, biome.frontal_share_wet, wetness)
	var diurnal := 1.0 + 0.9 * cos(TAU * (hour - 16.0) / 24.0)
	var lam_conv := mm * (1.0 - share) / (_e_conv * hours_month) * diurnal
	var lam_front := mm * share / (_e_front * hours_month)
	if _rng.randf() < lam_conv:
		var e := _draw_convective(_rng)
		_off_conv = Vector2i(_rng.randi_range(0, world.width - 1), _rng.randi_range(0, world.height - 1))
		_add_event(Kind.CONVECTIVE, e)
		event_counts["convectiva"] += 1
	if _rng.randf() < lam_front:
		var e := _draw_frontal(_rng)
		_off_front = Vector2i(_rng.randi_range(0, world.width - 1), _rng.randi_range(0, world.height - 1))
		if month in COLD_FRONT_MONTHS and wetness < 0.8 and _rng.randf() < COLD_FRONT_FRACTION:   # friagem
			e["cool"] = biome.friagem_cooling_c * _rng.randf_range(0.7, 1.3)
			e["life"] = maxi(e.life, 48 + _rng.randi_range(0, 48))
			event_counts["friagem"] += 1
		else:
			e["cool"] = biome.front_cooling_wet_c * _rng.randf_range(0.6, 1.4)
		event_counts["frontal"] += 1
		_add_event(Kind.FRONTAL, e)
	if month in WET_MONTHS_VERANICO and not veranico and biome.veranicos_per_year > 0.0:
		if _rng.randf() < biome.veranicos_per_year / (WET_MONTHS_VERANICO.size() * hours_month):
			_add_event(Kind.VERANICO, {"life": 24 * _rng.randi_range(7, 20), "rain_dur": 0})
			event_counts["veranico"] += 1
	if month in HEAT_MONTHS and not _has(Kind.HEAT_WAVE) and biome.heat_waves_per_year > 0.0:
		if _rng.randf() < biome.heat_waves_per_year / (HEAT_MONTHS.size() * hours_month):
			_add_event(Kind.HEAT_WAVE, {"life": 24 * _rng.randi_range(3, 6), "rain_dur": 0})
			event_counts["onda_de_calor"] += 1

# ------------------------------------------------------------------ passo horário

func step(world: WorldState, biome: BiomeConfig, clock: SimClock) -> void:
	var month := clock.month()
	var hour := clock.hour()
	if clock.year() != _year:
		_year = clock.year()
		_new_year(biome)
	_spawn(world, biome, month, hour)

	# Efeitos dos eventos ativos nesta hora.
	var rain_conv := 0.0
	var rain_front := 0.0
	var cooling := 0.0
	var front_ramp := 0.0
	var heat := 0.0
	var dry_spell := false
	var cold_front := false
	var survivors: Array[Dictionary] = []
	for e in _events:
		var age: int = e.age
		var life: int = e.life
		var ramp := clampf(minf((age + 1) / 12.0, (life - age) / 12.0), 0.0, 1.0)
		match e.kind:
			Kind.CONVECTIVE:
				rain_conv += e.peak * sin(PI * (age + 0.5) / e.rain_dur)
			Kind.FRONTAL:
				if age < e.rain_dur:
					rain_front += e.peak * sin(PI * (age + 0.5) / e.rain_dur)
				cooling = maxf(cooling, e.cool * ramp)
				front_ramp = maxf(front_ramp, ramp)
				if e.cool >= biome.friagem_cooling_c * 0.5:
					cold_front = true
			Kind.HEAT_WAVE:
				heat = maxf(heat, biome.heat_wave_warming_c * ramp)
			Kind.VERANICO:
				dry_spell = true
		e.age = age + 1
		var limit: int = e.life if e.kind != Kind.CONVECTIVE else e.rain_dur
		if e.age < limit:
			survivors.append(e)
	_events = survivors
	var raining := rain_conv + rain_front > 0.01

	var wetness := _wetness(month)
	var k2 := 1.0 - exp(-0.5)
	var k8 := 1.0 - exp(-0.125)

	# Anomalia de temperatura e nuvens.
	var anomaly_target := heat - cooling + (1.5 if dry_spell else 0.0)
	world.temp_anomaly_c += (anomaly_target - world.temp_anomaly_c) * k8
	var cloud_target := 0.10 + 0.25 * wetness + minf(0.6, rain_conv * 0.06) + minf(0.6, rain_front * 0.35)
	if front_ramp > 0.0:
		cloud_target += 0.25 * front_ramp
	if dry_spell or heat > 0.0:
		cloud_target *= 0.4
	world.cloud_cover += (clampf(cloud_target, 0.0, 1.0) - world.cloud_cover) * k2

	# Vento: predominante + tarde mais ventosa + frente fria (sul) + rajadas.
	var diurnal_wind := 1.0 + 0.4 * maxf(0.0, cos(TAU * (hour - 15.0) / 24.0))
	var speed := biome.wind_mean_speed_ms * diurnal_wind + 3.0 * front_ramp + minf(5.0, rain_conv * 0.4)
	_set_wind(world, biome, speed, front_ramp, false)

	# Umidade: o ar tende à umidade relativa do momento, por isso esfria e seca com o ciclo do dia.
	var rh := biome.mean_relative_humidity + biome.humidity_seasonal_amplitude * _season_index(month) \
		+ 0.15 * (world.cloud_cover - (0.10 + 0.25 * wetness)) + (0.06 if raining else 0.0) \
		- (0.12 if (dry_spell or heat > 0.0) else 0.0)
	var target_vapor := clampf(rh, 0.12, 0.98) * saturation_kpa(world.mean_temperature_c)
	world.vapor_pressure_kpa += (target_vapor - world.vapor_pressure_kpa) * k8

	# Chuva por célula.
	if raining:
		_fill_rain(world, biome, rain_conv, rain_front)
	elif _rain_dirty:
		world.rainfall_mm_hour.fill(0.0)
		_rain_dirty = false
		world.regional_rain_mm_hour = 0.0
	if not raining:
		world.regional_rain_mm_hour = 0.0

	# Rio: responde à chuva da bacia (muito maior que o mapa), com atraso.
	var expected := _month_mm(biome, month) * _anomaly / (biome.days_per_month * 24.0)
	if dry_spell:
		expected *= VERANICO_RAIN_FACTOR
	var inflow := 0.7 * expected + 0.3 * world.regional_rain_mm_hour
	_basin += (inflow - _basin) * (1.0 - exp(-1.0 / maxf(biome.river_basin_response_days * 24.0, 1.0)))
	world.river_discharge_m3s = _discharge(biome)

	world.weather_text = _describe(rain_conv, rain_front, cold_front, heat, dry_spell)

func _describe(rain_conv: float, rain_front: float, cold_front: bool, heat: float, dry_spell: bool) -> String:
	if cold_front:
		return "Frente fria (friagem)"
	if rain_front > 0.01:
		return "Chuva frontal"
	if rain_conv > 0.01:
		return "Pancada de chuva"
	if heat > 0.0:
		return "Onda de calor"
	if dry_spell:
		return "Veranico"
	return "Estável"

## Vento a partir de velocidade e giro para o sul (frente). `snap` ignora a inércia (início).
func _set_wind(world: WorldState, biome: BiomeConfig, speed: float, front_ramp: float, snap: bool) -> void:
	var from := deg_to_rad(biome.wind_prevailing_from_deg)
	var prevailing := Vector2(-sin(from), cos(from))
	var south_front := Vector2(0.0, -1.0)   # vento de sul sopra para o norte
	var direction := prevailing.lerp(south_front, front_ramp).normalized()
	var target := direction * speed
	if snap:
		world.wind_x = target.x
		world.wind_y = target.y
	else:
		var k := 1.0 - exp(-0.5)
		world.wind_x += (target.x - world.wind_x) * k
		world.wind_y += (target.y - world.wind_y) * k

func _fill_rain(world: WorldState, biome: BiomeConfig, rain_conv: float, rain_front: float) -> void:
	var w := world.width
	var h := world.height
	var rain := world.rainfall_mm_hour
	var field := _field
	var grad_x := world.grad_x
	var grad_y := world.grad_y
	var patch := biome.storm_patchiness
	var gain := biome.orographic_gain
	var ic := rain_conv / _mean_conv
	var iff := rain_front / _mean_front
	var wind := Vector2(world.wind_x, world.wind_y)
	var wd := wind.normalized() if wind.length() > 0.01 else Vector2.ZERO
	var total := 0.0
	for y in h:
		var row_c := ((y + _off_conv.y) % h) * w
		var row_f := ((y + _off_front.y) % h) * w
		var base := y * w
		for x in w:
			var xc := x + _off_conv.x
			if xc >= w:
				xc -= w
			var xf := x + _off_front.x
			if xf >= w:
				xf -= w
			var i := base + x
			var f_conv := maxf(0.0, 1.0 + patch * field[row_c + xc])
			var f_front := maxf(0.0, 1.0 + FRONT_SPATIAL_SIGMA * field[row_f + xf])
			var slope_along := grad_x[i] * wd.x + grad_y[i] * wd.y
			var oro := 1.0 + gain * clampf(slope_along * 0.3333, -1.0, 1.0)
			var r := (ic * f_conv + iff * f_front) * oro
			rain[i] = r
			total += r
	world.rainfall_mm_hour = rain
	world.regional_rain_mm_hour = total / (w * h)
	_rain_dirty = true

## Médias das máscaras de chuva: dividem a intensidade para a chuva média no mapa ser a regional.
func _compute_means(w: int, h: int, patch: float) -> void:
	var sc := 0.0
	var sf := 0.0
	for v in _field:
		sc += maxf(0.0, 1.0 + patch * v)
		sf += maxf(0.0, 1.0 + FRONT_SPATIAL_SIGMA * v)
	_mean_conv = maxf(sc / (w * h), 0.05)
	_mean_front = maxf(sf / (w * h), 0.05)
