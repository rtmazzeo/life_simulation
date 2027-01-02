class_name Soot
extends SimSystem
## Fuligem Mística: uma substância física com massa conservada em seis reservatórios
## (ar, solo, água, sedimento, vitrificado, removido), rastreada por elemento.
## Ver docs/FULIGEM.md. Massa em gramas por célula; densidade = massa / área da célula.
##
## Cada hora (ou a cada `soot_update_hours`, acumulando chuva, vento e fluxos d'água):
##  emissão → ar; transporte do ar (vento, difusão, barreiras do relevo); deposição seca e chuva negra;
##  ressuspensão (vento, tempestade); lixiviação; transporte na água com os fluxos da Hidrologia;
##  sedimentação e ressuspensão do sedimento; exposição do sedimento; vitrificação; degradação;
##  índices, efeitos e memória ambiental.

enum Reservoir { AIR, SOIL, WATER, SEDIMENT, VITRIFIED, REMOVED }
const RESERVOIR_NAMES := ["Ar", "Solo", "Água", "Sedimento", "Vitrificado", "Removido"]
enum Role { NONE, FIRE, ICE, ELECTRICITY, PUTREFACTION }
const ROLE_BY_NAME := {"fogo": 1, "gelo": 2, "eletricidade": 3, "putrefacao": 4}
const STAGE_NAMES := ["Limpo", "Traço", "Acumulado", "Saturado", "Zona de Queima"]
const EPS := 1e-9
## Massa por célula abaixo da qual o resíduo é contado como degradado (0,05 g ≈ 1e-4 do índice); mantém a pluma esparsa.
const MIN_G := 0.05

var sources: Array[SootSource] = []

var _w := 0
var _h := 0
var _ne := 0
var _area := 900.0
var _roles: Array[int] = []
var _decay := PackedFloat32Array()
var _storm_gain := PackedFloat32Array()
var _dep_mult := PackedFloat32Array()
var _expo := PackedFloat32Array()
var _fac_e := PackedFloat32Array()
var _fac_w := PackedFloat32Array()
var _fac_s := PackedFloat32Array()
var _fac_n := PackedFloat32Array()
var _source_cells: Array = []
var _border_cells := PackedInt32Array()   # células da borda do mapa (transporte do ar com testes de limite)

var _hours := 0
var _rain_any := false
var _wind_x_acc := 0.0
var _wind_y_acc := 0.0
var _rain_acc := PackedFloat32Array()

var _buf := PackedFloat32Array()
var _fr_e := PackedFloat32Array()
var _fr_w := PackedFloat32Array()
var _fr_s := PackedFloat32Array()
var _fr_n := PackedFloat32Array()
var _fr_edge := PackedFloat32Array()
var _fr_river := PackedFloat32Array()
var _turb := PackedFloat32Array()
var _d_air := PackedFloat32Array()
var _d_soil := PackedFloat32Array()
var _d_water := PackedFloat32Array()
var _d_sed := PackedFloat32Array()
var _d_vit := PackedFloat32Array()
var _fire_soil := PackedFloat32Array()
var _ice_soil := PackedFloat32Array()
var _ice_water := PackedFloat32Array()
var _putr_soil := PackedFloat32Array()
var _putr_water := PackedFloat32Array()
var _dummy := PackedFloat32Array()
var _world: WorldState
## Tempo gasto por fase (µs), para o benchmark.
var profile_us := {"fracoes": 0, "ar": 0, "local": 0, "agua": 0, "efeitos": 0, "atualizacoes": 0}

# ------------------------------------------------------------------ preparo

func setup(world: WorldState, biome: BiomeConfig, _clock: SimClock) -> void:
	_world = world
	_w = world.width
	_h = world.height
	var n := world.size()
	_area = biome.cell_size * biome.cell_size
	_ne = biome.soot_elements.size()
	world.soot_elements = biome.soot_elements
	world.soot_active = false
	_roles.clear()
	_decay.resize(_ne)
	_storm_gain.resize(_ne)
	for e in _ne:
		_roles.append(ROLE_BY_NAME.get(String(biome.soot_elements[e]), Role.NONE))
		_decay[e] = biome.soot_decay_hour[e] if e < biome.soot_decay_hour.size() else 0.000001
		_storm_gain[e] = biome.soot_storm_gain[e] if e < biome.soot_storm_gain.size() else 1.0
	for list in [world.soot_air, world.soot_soil, world.soot_water, world.soot_sediment, world.soot_vitrified]:
		list.clear()
		for e in _ne:
			var a := PackedFloat32Array()
			a.resize(n)
			list.append(a)
	for ledger in [&"soot_emitted_g", &"soot_out_wind_g", &"soot_out_river_g", &"soot_out_runoff_g", &"soot_degraded_g"]:
		var ar := PackedFloat64Array()
		ar.resize(_ne)
		world.set(ledger, ar)
	for array in [_rain_acc, _buf, _fr_e, _fr_w, _fr_s, _fr_n, _fr_edge, _fr_river, _turb,
		_d_air, _d_soil, _d_water, _d_sed, _d_vit, _fire_soil, _ice_soil, _ice_water,
		_putr_soil, _putr_water, _dummy]:
		array.resize(n)
	world.soot_infiltration_factor.fill(1.0)
	world.soot_evaporation_factor.fill(1.0)
	world.water_oxygen.fill(1.0)
	world.organic_decay_factor.fill(1.0)
	for array in [world.soot_air_index, world.soot_soil_index, world.soot_water_index, world.soot_sediment_index,
		world.soot_total_index, world.soot_vitrified_index, world.soot_exposure, world.soot_peak_index,
		world.soot_burn_hours, world.soot_dark, world.soot_temp_offset_c, world.soot_haze]:
		array.fill(0.0)
	world.soot_burn_zone.fill(0)
	world.flow_east_mm.fill(0.0)
	world.flow_south_mm.fill(0.0)
	world.flow_river_mm.fill(0.0)
	world.flow_edge_mm.fill(0.0)
	_hours = 0
	_wind_x_acc = 0.0
	_wind_y_acc = 0.0
	_prepare_terrain(world, biome)
	_border_cells.clear()
	for i in n:
		var bx := i % _w
		var by := i / _w
		if bx == 0 or by == 0 or bx == _w - 1 or by == _h - 1:
			_border_cells.append(i)
	_source_cells.clear()
	for s in sources:
		_source_cells.append(_cells_of(s))

func _prepare_terrain(world: WorldState, biome: BiomeConfig) -> void:
	var n := world.size()
	for array in [_dep_mult, _expo, _fac_e, _fac_w, _fac_s, _fac_n]:
		array.resize(n)
		array.fill(1.0)
	var alt := world.altitude
	var k := biome.soot_barrier_per_m
	for y in _h:
		for x in _w:
			var i := y * _w + x
			var mean := 0.0
			var count := 0
			if x > 0:
				_fac_w[i] = exp(-k * maxf(alt[i - 1] - alt[i], 0.0))
				mean += alt[i - 1]
				count += 1
			if x < _w - 1:
				_fac_e[i] = exp(-k * maxf(alt[i + 1] - alt[i], 0.0))
				mean += alt[i + 1]
				count += 1
			if y > 0:
				_fac_n[i] = exp(-k * maxf(alt[i - _w] - alt[i], 0.0))
				mean += alt[i - _w]
				count += 1
			if y < _h - 1:
				_fac_s[i] = exp(-k * maxf(alt[i + _w] - alt[i], 0.0))
				mean += alt[i + _w]
				count += 1
			var depression := clampf((mean / maxf(count, 1) - alt[i]) / 0.5, 0.0, 1.0)
			var mult := 1.0 + biome.soot_depression_deposition_gain * depression
			var expo := 1.0 - 0.5 * depression
			match world.landform[i]:
				WorldState.Landform.CAPAO:
					mult *= biome.soot_capao_deposition_gain
					expo *= 0.3
				WorldState.Landform.CORIXO:
					expo *= 0.6
				WorldState.Landform.CHANNEL:
					mult *= 0.7
			_dep_mult[i] = mult
			_expo[i] = expo

func _cells_of(s: SootSource) -> Array:
	var cells := PackedInt32Array()
	var weights := PackedFloat32Array()
	var r := maxf(s.radius_cells, 0.3)
	var reach := int(ceil(2.0 * r))
	var total := 0.0
	for dy in range(-reach, reach + 1):
		for dx in range(-reach, reach + 1):
			var x := s.x + dx
			var y := s.y + dy
			if x < 0 or y < 0 or x >= _w or y >= _h:
				continue
			var weight := exp(-0.5 * (dx * dx + dy * dy) / (r * r))
			cells.append(y * _w + x)
			weights.append(weight)
			total += weight
	for k in weights.size():
		weights[k] /= total
	return [cells, weights]

## Registra uma fonte (pode ser chamada antes ou depois do `setup`).
func add_source(source: SootSource) -> void:
	sources.append(source)
	if _w > 0:
		_source_cells.append(_cells_of(source))

# ------------------------------------------------------------------ utilidades públicas

static func stage_of(index: float, limits: PackedFloat32Array) -> int:
	if index <= 0.0001:
		return 0
	if index <= limits[0]:
		return 1
	if index <= limits[1]:
		return 2
	if index <= limits[2]:
		return 3
	return 4

## Massa guardada (g) de um elemento num reservatório (0–4); -1 no total de todos os elementos.
static func stored_g(world: WorldState, reservoir: int, element := -1) -> float:
	var list: Array
	match reservoir:
		Reservoir.AIR: list = world.soot_air
		Reservoir.SOIL: list = world.soot_soil
		Reservoir.WATER: list = world.soot_water
		Reservoir.SEDIMENT: list = world.soot_sediment
		_: list = world.soot_vitrified
	var total := 0.0
	for e in list.size():
		if element >= 0 and e != element:
			continue
		var a: PackedFloat32Array = list[e]
		var sum := 0.0
		for v in a:
			sum += v
		total += sum
	return total

## Massa que saiu do sistema (g): vento, rio, escoamento de borda e degradação.
static func removed_g(world: WorldState, element := -1) -> float:
	var total := 0.0
	for e in world.soot_emitted_g.size():
		if element >= 0 and e != element:
			continue
		total += world.soot_out_wind_g[e] + world.soot_out_river_g[e] + world.soot_out_runoff_g[e] + world.soot_degraded_g[e]
	return total

static func emitted_g(world: WorldState, element := -1) -> float:
	var total := 0.0
	for e in world.soot_emitted_g.size():
		if element < 0 or e == element:
			total += world.soot_emitted_g[e]
	return total

## Emitido − (guardado + removido), em g. Deve ser ~0 (erro de arredondamento float32).
static func balance_error_g(world: WorldState, element := -1) -> float:
	var stored := 0.0
	for r in 5:
		stored += stored_g(world, r, element)
	return emitted_g(world, element) - stored - removed_g(world, element)

## Deposita massa já existente (contaminação histórica) no solo ou sedimento; conta como emitida.
func add_deposit(world: WorldState, x: int, y: int, radius: float, element: int, grams: float, reservoir: int = Reservoir.SOIL) -> void:
	var tmp := SootSource.new(x, y)
	tmp.radius_cells = radius
	var c := _cells_of(tmp)
	var cells: PackedInt32Array = c[0]
	var weights: PackedFloat32Array = c[1]
	var target: PackedFloat32Array = (world.soot_sediment if reservoir == Reservoir.SEDIMENT else world.soot_soil)[element]
	for k in cells.size():
		target[cells[k]] += grams * weights[k]
	(world.soot_sediment if reservoir == Reservoir.SEDIMENT else world.soot_soil)[element] = target
	world.soot_emitted_g[element] += grams
	world.soot_active = true

## Choque (terremoto, evento mágico): levanta `fraction` do solo e do sedimento de um raio para o ar.
func shock(world: WorldState, x: int, y: int, radius: float, fraction: float) -> void:
	var tmp := SootSource.new(x, y)
	tmp.radius_cells = radius
	var cells: PackedInt32Array = _cells_of(tmp)[0]
	for e in _ne:
		var air: PackedFloat32Array = world.soot_air[e]
		var soil: PackedFloat32Array = world.soot_soil[e]
		var sed: PackedFloat32Array = world.soot_sediment[e]
		for i in cells:
			var moved := (soil[i] + sed[i]) * fraction
			soil[i] *= 1.0 - fraction
			sed[i] *= 1.0 - fraction
			air[i] += moved
		world.soot_air[e] = air
		world.soot_soil[e] = soil
		world.soot_sediment[e] = sed

# ------------------------------------------------------------------ passo horário

func step(world: WorldState, biome: BiomeConfig, clock: SimClock) -> void:
	_emit(world, clock.total_hours)
	if not world.soot_active:
		return
	_hours += 1
	_wind_x_acc += world.wind_x
	_wind_y_acc += world.wind_y
	if world.regional_rain_mm_hour > 0.0:
		var rain := world.rainfall_mm_hour
		var acc := _rain_acc
		for i in world.size():
			acc[i] += rain[i]
		_rain_acc = acc
		_rain_any = true
	if _hours < biome.soot_update_hours:
		return
	_process(world, biome, float(_hours))
	_hours = 0
	_wind_x_acc = 0.0
	_wind_y_acc = 0.0
	_rain_acc.fill(0.0)
	_rain_any = false
	world.flow_east_mm.fill(0.0)
	world.flow_south_mm.fill(0.0)
	world.flow_river_mm.fill(0.0)
	world.flow_edge_mm.fill(0.0)

func _emit(world: WorldState, hour: int) -> void:
	for k in sources.size():
		var s := sources[k]
		var amount := s.emission_at(hour)
		if amount <= 0.0:
			continue
		world.soot_active = true
		s.emitted_g += amount
		var cells: PackedInt32Array = _source_cells[k][0]
		var weights: PackedFloat32Array = _source_cells[k][1]
		var norm := 0.0
		for e in _ne:
			norm += s.mix[e] if e < s.mix.size() else 0.0
		if norm <= 0.0:
			continue
		for e in _ne:
			var part := (s.mix[e] if e < s.mix.size() else 0.0) / norm * amount
			if part <= 0.0:
				continue
			var air: PackedFloat32Array = world.soot_air[e]
			for c in cells.size():
				air[cells[c]] += part * weights[c]
			world.soot_air[e] = air
			world.soot_emitted_g[e] += part

func _process(world: WorldState, biome: BiomeConfig, dt: float) -> void:
	var n := world.size()
	var wx := _wind_x_acc / dt
	var wy := _wind_y_acc / dt
	var wind := sqrt(wx * wx + wy * wy)
	var t := Time.get_ticks_usec()
	_prepare_water_fractions(world, biome, 1.0 / dt)
	profile_us["fracoes"] += Time.get_ticks_usec() - t
	profile_us["atualizacoes"] += 1
	for array in [_d_air, _d_soil, _d_water, _d_sed, _d_vit, _fire_soil, _ice_soil, _ice_water, _putr_soil, _putr_water]:
		array.fill(0.0)
	for e in _ne:
		if world.soot_emitted_g[e] <= 0.0:
			continue
		t = Time.get_ticks_usec()
		_transport_air(world, biome, e, wx, wy, dt)
		var t1 := Time.get_ticks_usec()
		_local(world, biome, e, wind, dt)
		var t2 := Time.get_ticks_usec()
		_transport_water(world, e, maxi(1, ceili(dt - 0.0001)))
		var t3 := Time.get_ticks_usec()
		profile_us["ar"] += t1 - t
		profile_us["local"] += t2 - t1
		profile_us["agua"] += t3 - t2
	t = Time.get_ticks_usec()
	_effects(world, biome, dt)
	profile_us["efeitos"] += Time.get_ticks_usec() - t

## Frações da água de cada célula que saem por face, borda e rio (fluxo / (lâmina + saídas)).
func _prepare_water_fractions(world: WorldState, _biome: BiomeConfig, scale: float) -> void:
	_fr_e.fill(0.0)
	_fr_w.fill(0.0)
	_fr_s.fill(0.0)
	_fr_n.fill(0.0)
	_fr_edge.fill(0.0)
	_fr_river.fill(0.0)
	_turb.fill(0.0)
	var surface := world.surface_water_mm
	var fe := world.flow_east_mm
	var fs := world.flow_south_mm
	var fedge := world.flow_edge_mm
	var friver := world.flow_river_mm
	var fr_e := _fr_e
	var fr_w := _fr_w
	var fr_s := _fr_s
	var fr_n := _fr_n
	var fr_edge := _fr_edge
	var fr_river := _fr_river
	var turb := _turb
	var w := _w
	var n := world.size()
	# Laço plano sem testes de borda: fe nunca é gravado na última coluna nem fs na última linha (a
	# Hidrologia só grava faces que existem), então ler fe[i - 1] na 1ª coluna ou fs[i] na última linha
	# devolve 0. A 1ª linha (sem vizinho ao norte) é tratada à parte.
	for i in n:
		var oe := fe[i] * scale
		var os := fs[i] * scale
		var oed := fedge[i] * scale
		var ori := friver[i] * scale
		var ow := 0.0
		if i > 0:
			ow = -fe[i - 1] * scale
		var on := 0.0
		if i >= w:
			on = -fs[i - w] * scale
		if oe < 0.0:
			oe = 0.0
		if os < 0.0:
			os = 0.0
		if ow < 0.0:
			ow = 0.0
		if on < 0.0:
			on = 0.0
		var total := oe + ow + os + on + oed + ori
		if total <= 0.0001:
			continue
		var inv := 1.0 / (surface[i] + total)
		fr_e[i] = oe * inv
		fr_w[i] = ow * inv
		fr_s[i] = os * inv
		fr_n[i] = on * inv
		fr_edge[i] = oed * inv
		fr_river[i] = ori * inv
		var t := total * inv
		turb[i] = 1.0 if t > 1.0 else t

## Advecção e difusão do ar em subpassos de no máximo 1 h: os limites por passo (`soot_advection_max` e a
## difusão) fariam o ar andar menos se um passo cobrisse várias horas (achado da auditoria de desempenho:
## com 3 h a pluma chegava a 60% da extensão do passo de 1 h). A ordem dos processos é a mesma.
func _transport_air(world: WorldState, biome: BiomeConfig, e: int, wx: float, wy: float, dt: float) -> void:
	var cur: PackedFloat32Array = world.soot_air[e]
	var sub := maxi(1, ceili(dt - 0.0001))
	var sub_dt := dt / sub
	var ax := minf(absf(wx) * biome.soot_advection_per_ms * sub_dt, biome.soot_advection_max)
	var ay := minf(absf(wy) * biome.soot_advection_per_ms * sub_dt, biome.soot_advection_max)
	var sx := 1 if wx > 0.0 else -1
	var sy := 1 if wy > 0.0 else -1
	var facx := _fac_e if wx > 0.0 else _fac_w
	var facy := _fac_s if wy > 0.0 else _fac_n
	var q := minf(biome.soot_diffusion_hour * sub_dt, 0.3) * 0.25
	var w := _w
	var h := _h
	var exported := 0.0
	var exported_small := 0.0
	var syw := sy * w
	var border := _border_cells
	for step in sub:
		var out := _buf
		out.fill(0.0)
		# Miolo do mapa: todos os vizinhos existem, sem testes de borda.
		for y in range(1, h - 1):
			var row := y * w
			for i in range(row + 1, row + w - 1):
				var m := cur[i]
				if m <= MIN_G:
					exported_small += m
					continue
				var keep := m
				var fx := ax * facx[i]
				if fx > 0.0:
					var moved := m * fx
					keep -= moved
					out[i + sx] += moved
				var fy := ay * facy[i]
				if fy > 0.0:
					var moved := m * fy
					keep -= moved
					out[i + syw] += moved
				var part := m * q
				out[i - 1] += part
				out[i + 1] += part
				out[i - w] += part
				out[i + w] += part
				keep -= part
				keep -= part
				keep -= part
				keep -= part
				out[i] += keep
		# Bordas (poucas células): com testes de limite; o que sai do mapa entra no ledger.
		for i in border:
			var m := cur[i]
			if m <= MIN_G:
				exported_small += m
				continue
			var x := i % w
			var y := i / w
			var keep := m
			var fx := ax * facx[i]
			if fx > 0.0:
				var moved := m * fx
				keep -= moved
				var nx := x + sx
				if nx < 0 or nx >= w:
					exported += moved
				else:
					out[i + sx] += moved
			var fy := ay * facy[i]
			if fy > 0.0:
				var moved := m * fy
				keep -= moved
				var ny := y + sy
				if ny < 0 or ny >= h:
					exported += moved
				else:
					out[i + syw] += moved
			var part := m * q
			if x > 0:
				out[i - 1] += part
				keep -= part
			if x < w - 1:
				out[i + 1] += part
				keep -= part
			if y > 0:
				out[i - w] += part
				keep -= part
			if y < h - 1:
				out[i + w] += part
				keep -= part
			out[i] += keep
		_buf = cur
		cur = out
	world.soot_out_wind_g[e] += exported
	world.soot_degraded_g[e] += exported_small
	world.soot_air[e] = cur

func _local(world: WorldState, biome: BiomeConfig, e: int, wind: float, dt: float) -> void:
	var air: PackedFloat32Array = world.soot_air[e]
	var soil: PackedFloat32Array = world.soot_soil[e]
	var water: PackedFloat32Array = world.soot_water[e]
	var sed: PackedFloat32Array = world.soot_sediment[e]
	var vit: PackedFloat32Array = world.soot_vitrified[e]
	var surface := world.surface_water_mm
	var rain := _rain_acc
	var role: int = _roles[e]
	var soil_dst := _fire_soil if role == Role.FIRE else (_ice_soil if role == Role.ICE else (_putr_soil if role == Role.PUTREFACTION else _dummy))
	var water_dst := _ice_water if role == Role.ICE else (_putr_water if role == Role.PUTREFACTION else _dummy)
	var has_soil_dst := role == Role.FIRE or role == Role.ICE or role == Role.PUTREFACTION
	var has_water_dst := role == Role.ICE or role == Role.PUTREFACTION
	var d_air := _d_air
	var d_soil := _d_soil
	var d_water := _d_water
	var d_sed := _d_sed
	var d_vit := _d_vit
	var turb := _turb
	var dep_mult := _dep_mult
	var expo := _expo

	var wet_thr := biome.soot_wet_threshold_mm
	var decay := minf(_decay[e] * dt, 0.5)
	var dep_base := minf(biome.soot_dry_deposition_hour * dt, 0.5) / (1.0 + biome.soot_wind_deposition_damping * wind)
	var wash_k := biome.soot_washout_per_mm
	var above := maxf(wind - biome.soot_wind_threshold_ms, 0.0)
	var wind_term := biome.soot_wind_resuspension * above * above * dt
	var storm_mm := biome.soot_storm_threshold_mm_hour * dt
	var storm_rate := minf(biome.soot_storm_resuspension * _storm_gain[e] * dt, 0.6)
	var leach := biome.soot_leaching_hour * dt
	var rain_wash := biome.soot_rain_wash_soil_per_mm
	var settle := biome.soot_settling_hour * dt
	var dry_settle := biome.soot_dry_settling_hour
	var sed_res := biome.soot_sediment_resuspension * dt   # × turbulência média por hora (turb é por hora)
	var sed_exp := minf(biome.soot_sediment_exposure_hour * dt, 1.0)
	var degraded := 0.0
	var dry_settle_dt := dry_settle * dt

	var inv_wet := 1.0 / wet_thr
	var rain_on := _rain_any
	var has_decay := decay > 0.0
	for i in world.size():
		var am := air[i]
		var so := soil[i]
		var wa := water[i]
		var se := sed[i]
		var vi := vit[i]
		var sum := am + so + wa + se
		if sum <= MIN_G:
			if sum > 0.0:
				degraded += sum
				air[i] = 0.0
				soil[i] = 0.0
				water[i] = 0.0
				sed[i] = 0.0
			if vi > 0.0:
				d_vit[i] += vi
			continue
		var wet := surface[i] * inv_wet
		if wet > 1.0:
			wet = 1.0
		var r := rain[i] if rain_on else 0.0
		# Degradação natural (ar, solo e água).
		if has_decay:
			degraded += (am + so + wa) * decay
			var keep_f := 1.0 - decay
			am *= keep_f
			so *= keep_f
			wa *= keep_f
		# Deposição seca + chuva negra: o ar cai sobre água (se alagado) ou solo.
		if am > 0.0:
			var fall := dep_base * dep_mult[i]
			if fall > 0.6:
				fall = 0.6
			if r > 0.0:
				fall = 1.0 - (1.0 - fall) * exp(-wash_k * r)
			var moved := am * fall
			am -= moved
			var to_water := moved * wet
			wa += to_water
			so += moved - to_water
		if so > 0.0:
			# Ressuspensão: vento em solo seco e tempestade.
			var rate := wind_term * expo[i] * (1.0 - wet)
			if r > storm_mm:
				rate += storm_rate * (1.0 - 0.5 * wet)
			if rate > 0.8:
				rate = 0.8
			# Lixiviação e arraste da chuva sobre o solo (solo → água).
			var leach_rate := leach * wet
			if r > 0.0 and surface[i] > 0.5:
				leach_rate += rain_wash * r
			if leach_rate > 0.9 - rate:
				leach_rate = 0.9 - rate
			var up := so * rate
			var down := so * leach_rate
			so -= up + down
			am += up
			wa += down
		# Água: sedimenta (mais quando a célula seca); correnteza levanta o sedimento.
		if wa > 0.0:
			var settle_rate := settle + (1.0 - wet) * dry_settle_dt
			if settle_rate > 1.0:
				settle_rate = 1.0
			var settled := wa * settle_rate
			wa -= settled
			se += settled
		if se > 0.0:
			if wet > 0.0:
				var res := sed_res * turb[i] * wet
				if res > 0.5:
					res = 0.5
				var lifted := se * res
				se -= lifted
				wa += lifted
			var exp_rate := sed_exp * (1.0 - wet)
			if exp_rate > 0.0:
				var exposed := se * exp_rate
				se -= exposed
				so += exposed
		air[i] = am
		soil[i] = so
		water[i] = wa
		sed[i] = se
		d_air[i] += am
		d_soil[i] += so
		d_water[i] += wa
		d_sed[i] += se
		if vi > 0.0:
			d_vit[i] += vi
		if has_soil_dst:
			soil_dst[i] += so
		if has_water_dst:
			water_dst[i] += wa
	world.soot_air[e] = air
	world.soot_soil[e] = soil
	world.soot_water[e] = water
	world.soot_sediment[e] = sed
	world.soot_degraded_g[e] += degraded

func _transport_water(world: WorldState, e: int, sub: int) -> void:
	var cur: PackedFloat32Array = world.soot_water[e]
	var fr_e := _fr_e
	var fr_w := _fr_w
	var fr_s := _fr_s
	var fr_n := _fr_n
	var fr_edge := _fr_edge
	var fr_river := _fr_river
	var w := _w
	var runoff := 0.0
	var pruned := 0.0
	var river_out := 0.0
	# `sub` subpassos com as frações POR HORA (os fluxos acumulados foram divididos pelo intervalo).
	for step in sub:
		var out := _buf
		out.fill(0.0)
		for i in cur.size():
			var m := cur[i]
			if m <= MIN_G:
				pruned += m
				continue
			var keep := m
			var f := fr_e[i]
			if f > 0.0:
				out[i + 1] += m * f
				keep -= m * f
			f = fr_w[i]
			if f > 0.0:
				out[i - 1] += m * f
				keep -= m * f
			f = fr_s[i]
			if f > 0.0:
				out[i + w] += m * f
				keep -= m * f
			f = fr_n[i]
			if f > 0.0:
				out[i - w] += m * f
				keep -= m * f
			f = fr_edge[i]
			if f > 0.0:
				runoff += m * f
				keep -= m * f
			out[i] += keep
		# Rio: cascata ao longo do canal (como a água na Hidrologia).
		var carry := 0.0
		for i in world.river_path:
			var pool := out[i] + carry
			var moved := pool * fr_river[i]
			out[i] = pool - moved
			carry = moved
		river_out += carry
		_buf = cur
		cur = out
	world.soot_out_river_g[e] += river_out
	world.soot_out_runoff_g[e] += runoff
	world.soot_degraded_g[e] += pruned
	world.soot_water[e] = cur

func _effects(world: WorldState, biome: BiomeConfig, dt: float) -> void:
	var k := 100.0 / (maxf(biome.soot_reference_g_m2, 0.001) * _area)   # índice por g de massa na célula
	var limits := biome.soot_stage_limits
	var burn_in := limits[2]
	var burn_out := biome.soot_burn_zone_exit_index
	var ia_arr := world.soot_air_index
	var is_arr := world.soot_soil_index
	var iw_arr := world.soot_water_index
	var ise_arr := world.soot_sediment_index
	var iv_arr := world.soot_vitrified_index
	var it_arr := world.soot_total_index
	var exposure := world.soot_exposure
	var peak := world.soot_peak_index
	var burn_hours := world.soot_burn_hours
	var burn := world.soot_burn_zone
	var dark := world.soot_dark
	var haze := world.soot_haze
	var infil := world.soot_infiltration_factor
	var evap := world.soot_evaporation_factor
	var offset := world.soot_temp_offset_c
	var oxygen := world.water_oxygen
	var decay_f := world.organic_decay_factor
	# Todas as constantes e arrays ficam em variáveis locais: ler propriedade de Resource ou de membro
	# dentro do laço por célula custa muito mais que uma variável local.
	var d_air := _d_air
	var d_soil := _d_soil
	var d_water := _d_water
	var d_sed := _d_sed
	var d_vit := _d_vit
	var fire_soil := _fire_soil
	var ice_soil := _ice_soil
	var ice_water := _ice_water
	var putr_soil := _putr_soil
	var putr_water := _putr_water
	var imperm := biome.soot_impermeabilization
	var sealing := biome.soot_vitrified_sealing
	var vit_min := biome.soot_vitrify_index_min
	var vit_fire := biome.soot_vitrify_fire_g_m2 * _area
	var vit_rate := minf(biome.soot_vitrify_hour * dt, 1.0)
	var fire_evap := biome.soot_fire_evaporation_gain
	var ice_evap := biome.soot_ice_evaporation_reduction
	var fire_heat := biome.soot_fire_heating_c
	var ice_cool := biome.soot_ice_cooling_c
	var o2_loss := biome.soot_putrefaction_oxygen_loss
	var decay_gain := biome.soot_putrefaction_decay_gain
	var k_fire_ice := k / 50.0
	var k_crust := k / 20.0
	for i in world.size():
		var gv := d_vit[i]
		var total_g := d_air[i] + d_soil[i] + d_water[i] + d_sed[i] + gv
		if total_g <= MIN_G:
			if it_arr[i] > 0.0:   # esvaziou: volta ao neutro, mantendo exposição, pico e Zona de Queima
				ia_arr[i] = 0.0
				is_arr[i] = 0.0
				iw_arr[i] = 0.0
				ise_arr[i] = 0.0
				iv_arr[i] = 0.0
				it_arr[i] = 0.0
				dark[i] = 0.0
				haze[i] = 0.0
				infil[i] = 1.0
				evap[i] = 1.0
				offset[i] = 0.0
				oxygen[i] = 1.0
				decay_f[i] = 1.0
			continue
		var ia := d_air[i] * k
		if ia > 100.0:
			ia = 100.0
		var is_ := d_soil[i] * k
		if is_ > 100.0:
			is_ = 100.0
		var iw := d_water[i] * k
		if iw > 100.0:
			iw = 100.0
		var ise := d_sed[i] * k
		if ise > 100.0:
			ise = 100.0
		var iv := gv * k
		if iv > 100.0:
			iv = 100.0
		var it := total_g * k
		if it > 100.0:
			it = 100.0
		ia_arr[i] = ia
		is_arr[i] = is_
		iw_arr[i] = iw
		ise_arr[i] = ise
		iv_arr[i] = iv
		it_arr[i] = it
		var exposed := ia + is_ + iw
		if exposed > 100.0:
			exposed = 100.0
		exposure[i] += exposed * dt
		if it > peak[i]:
			peak[i] = it
		if it > burn_in:
			burn[i] = 1
		elif burn[i] == 1 and it < burn_out:
			burn[i] = 0
		if burn[i] == 1:
			burn_hours[i] += dt
		# Efeitos sobre os outros sistemas.
		var v := (is_ + iv) * 0.01
		dark[i] = 1.0 if v > 1.0 else v
		v = ia / 50.0
		haze[i] = 1.0 if v > 1.0 else v
		v = (is_ + 0.5 * ise) * 0.01
		var seal := 1.0 - imperm * (1.0 if v > 1.0 else v)
		v = iv / 30.0
		infil[i] = seal * (1.0 - sealing * (1.0 if v > 1.0 else v))
		var fs := fire_soil[i]
		var fire := fs * k_fire_ice
		if fire > 1.0:
			fire = 1.0
		var ice := ice_soil[i] * k_fire_ice
		if ice > 1.0:
			ice = 1.0
		var crust := ice_water[i] * k_crust
		if crust > 1.0:
			crust = 1.0
		var ev := 1.0 + fire_evap * fire - ice_evap * crust
		evap[i] = 0.05 if ev < 0.05 else ev
		offset[i] = fire_heat * fire - ice_cool * ice
		v = putr_water[i] * k_crust
		oxygen[i] = 1.0 - o2_loss * (1.0 if v > 1.0 else v)
		v = putr_soil[i] * k_fire_ice
		decay_f[i] = 1.0 + decay_gain * (1.0 if v > 1.0 else v)
		# Vitrificação: solo saturado com calor arcano (densidade de fogo) forma superfície vitrificada.
		if is_ >= vit_min and fs >= vit_fire:
			for e in _ne:
				var soil: PackedFloat32Array = world.soot_soil[e]
				var moved := soil[i] * vit_rate
				if moved > 0.0:
					soil[i] -= moved
					var vit: PackedFloat32Array = world.soot_vitrified[e]
					vit[i] += moved
					world.soot_vitrified[e] = vit
					world.soot_soil[e] = soil
	world.soot_air_index = ia_arr
	world.soot_soil_index = is_arr
	world.soot_water_index = iw_arr
	world.soot_sediment_index = ise_arr
	world.soot_vitrified_index = iv_arr
	world.soot_total_index = it_arr
	world.soot_exposure = exposure
	world.soot_peak_index = peak
	world.soot_burn_hours = burn_hours
	world.soot_burn_zone = burn
	world.soot_dark = dark
	world.soot_haze = haze
	world.soot_infiltration_factor = infil
	world.soot_evaporation_factor = evap
	world.soot_temp_offset_c = offset
	world.water_oxygen = oxygen
	world.organic_decay_factor = decay_f
