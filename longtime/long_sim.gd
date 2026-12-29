class_name LongSim
extends RefCounted
## Modo de tempo longo: 1 passo = 1 ano, sobre uma grade de regiões derivada do
## terreno do motor. Cada espécie é uma população por região com 4
## características médias herdáveis.

enum { T_OPT, DRY_TOL, SOOT_RES, SIZE, TRAITS }

const SIDE := 8
const REGIONS := SIDE * SIDE
const SUBSTEPS := 4
const MIN_POP := 0.002
const HALF_SAT := 1.2
const SPLIT_DISTANCE := 1.6
const SPLIT_CHECK := 250   # anos

var rng := RandomNumberGenerator.new()
var soot_enabled: bool
var year := 0

var altitude := PackedFloat64Array()
var base_temp := PackedFloat64Array()
var base_water := PackedFloat64Array()
var water := PackedFloat64Array()
var temp := PackedFloat64Array()
var soot := PackedFloat64Array()
var neighbors: Array = []

var pop := PackedFloat64Array()     # [espécie * REGIONS + região]
var trait_value := PackedFloat64Array()  # [(espécie * REGIONS + região) * TRAITS + t]
var lineage := PackedInt32Array()
var lineages: Array = []            # {species, born, died, parent, traits}
var events: Array = []
var alive_species: Array = []
var path: PathogenModel
var extinct_flags := [false, false, false]

var _wet_anomaly := 0.0
var _temp_anomaly := 0.0

func _init(biome: BiomeConfig, seed_value: int, with_soot: bool, with_path := false) -> void:
	rng.seed = seed_value
	soot_enabled = with_soot
	_build_regions(biome, seed_value)
	_seed_life()
	if with_path:
		path = PathogenModel.new(self)

func _build_regions(biome: BiomeConfig, seed_value: int) -> void:
	var world := WorldState.new(SIDE * 8, SIDE * 8)
	TerrainGenerator.generate(world, biome, seed_value)
	for a in [altitude, base_temp, base_water, water, temp, soot]:
		a.resize(REGIONS)
	for r in REGIONS:
		var total := 0.0
		for y in 8:
			for x in 8:
				total += world.altitude[world.index((r % SIDE) * 8 + x, (r / SIDE) * 8 + y)]
		altitude[r] = total / 64.0
	var low := 1e9
	var high := -1e9
	for r in REGIONS:
		low = minf(low, altitude[r])
		high = maxf(high, altitude[r])
	for r in REGIONS:
		var h := (altitude[r] - low) / maxf(high - low, 1.0)
		base_water[r] = clampf(0.95 - h * 0.9, 0.05, 0.95)
		base_temp[r] = biome.temperature_mean + 3.0 - 6.0 * h
		var list: Array = []
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var p: Vector2i = Vector2i(r % SIDE, r / SIDE) + d
			if p.x >= 0 and p.x < SIDE and p.y >= 0 and p.y < SIDE:
				list.append(p.y * SIDE + p.x)
		neighbors.append(list)

func _seed_life() -> void:
	var n := Species.COUNT * REGIONS
	pop.resize(n)
	lineage.resize(n)
	trait_value.resize(n * TRAITS)
	for s in Species.COUNT:
		lineages.append({"species": s, "born": 0, "died": -1, "parent": -1, "traits": [22.0, 0.0, 0.0, 0.0] if s == Species.NEUTRAL else [22.0, 0.2, 0.1, 0.0]})
		alive_species.append(true)
		for r in REGIONS:
			var k := s * REGIONS + r
			lineage[k] = s
			pop[k] = 0.3 if s != Species.CENTIPEDE else 0.1
			for t in TRAITS:
				trait_value[k * TRAITS + t] = lineages[s].traits[t]

func _climate() -> void:
	# Ciclos longos + anomalias com memória + extremos raros.
	_wet_anomaly = 0.9 * _wet_anomaly + rng.randfn(0.0, 0.03)
	_temp_anomaly = 0.9 * _temp_anomaly + rng.randfn(0.0, 0.25)
	var cycle_t := 2.5 * sin(TAU * year / 41000.0) + 1.0 * sin(TAU * year / 23000.0)
	var cycle_w := 0.15 * sin(TAU * year / 19000.0 + 1.0)
	var extreme := 0.0
	if rng.randf() < 0.004:
		extreme = -0.35 if rng.randf() < 0.5 else 0.3
	for r in REGIONS:
		temp[r] = base_temp[r] + cycle_t + _temp_anomaly
		water[r] = clampf(base_water[r] + cycle_w + _wet_anomaly + extreme, 0.0, 1.0)

func _soot_step() -> void:
	if not soot_enabled:
		return
	# Persistência muito longa; a água leva parte para regiões mais baixas.
	for r in REGIONS:
		var lowest := r
		for n in neighbors[r]:
			if altitude[n] < altitude[lowest]:
				lowest = n
		var moved := soot[r] * 0.002 * water[r]
		soot[r] -= moved + soot[r] * 0.0004
		soot[lowest] += moved
	# Grandes conjurações: raras, concentradas numa área.
	if rng.randf() < 1.0 / 4000.0:
		var center := rng.randi() % REGIONS
		var power := rng.randf_range(0.3, 0.8)
		soot[center] = minf(soot[center] + power, 1.0)
		for n in neighbors[center]:
			soot[n] = minf(soot[n] + power * 0.5, 1.0)
		events.append([year, "Grande conjuração contamina a região %d" % center])
	# Moinho de essência ativo entre os anos 30.000 e 60.000.
	if year >= 30000 and year < 60000:
		var mill := REGIONS / 2 + SIDE / 2
		soot[mill] = minf(soot[mill] + 0.002, 1.0)

func step() -> void:
	year += 1
	_climate()
	_soot_step()
	for r in REGIONS:
		_region_step(r)
	if path != null:
		path.step(year)
	_migrate()
	if year % SPLIT_CHECK == 0:
		_update_lineages()
	_check_extinctions()

func _region_step(r: int) -> void:
	var w := water[r]
	var s_soot := soot[r]
	var tree := pop[Species.TREE * REGIONS + r]
	var stock := PackedFloat64Array()
	stock.resize(Species.ALL)
	var perf := PackedFloat64Array()
	perf.resize(Species.COUNT)
	var growth_mod: Array = []
	growth_mod.resize(Species.COUNT)
	growth_mod.fill(1.0)
	var pred_mod: Array = []
	pred_mod.resize(Species.COUNT)
	pred_mod.fill(1.0)
	var extra_death: Array = []
	extra_death.resize(Species.COUNT)
	extra_death.fill(0.0)
	if path != null:
		path.region_effects(r, growth_mod, pred_mod, extra_death)
	for s in Species.COUNT:
		var k := s * REGIONS + r
		stock[s] = pop[k]
		var base := k * TRAITS
		var dt: float = (temp[r] - trait_value[base + T_OPT]) / Species.THERMAL_WIDTH[s]
		var need: float = Species.WATER_NEED[s]
		var stress := need * (1.0 - w) if need > 0.0 else -need * w
		perf[s] = exp(-dt * dt) \
			* (1.0 - stress * (1.0 - trait_value[base + DRY_TOL])) * (1.0 - 0.2 * trait_value[base + DRY_TOL]) \
			* (1.0 - 0.8 * s_soot * (1.0 - trait_value[base + SOOT_RES])) * (1.0 - 0.15 * trait_value[base + SOOT_RES])
	stock[Species.ALGAE] = 3.0 * w * (1.0 - 0.6 * s_soot)
	stock[Species.DETRITUS] = 0.6 + 0.5 * tree
	stock[Species.SEEDS] = 0.2 + 0.6 * tree * (1.0 - 0.5 * s_soot)

	var intake := PackedFloat64Array()
	intake.resize(Species.COUNT)
	var eaten := PackedFloat64Array()
	for sub in SUBSTEPS:
		eaten.resize(0)
		eaten.resize(Species.COUNT)
		intake.fill(0.0)
		for predator: int in Species.DIET:
			var amount := stock[predator]
			if amount <= 0.0:
				continue
			var food := 0.0
			for link in Species.DIET[predator]:
				food += stock[link[0]] * link[1]
			# Resposta em S: presa rara é difícil de achar (refúgio).
			var got := food * food / (food * food + HALF_SAT * HALF_SAT)
			intake[predator] = got
			for link in Species.DIET[predator]:
				var prey: int = link[0]
				if prey >= Species.COUNT or (predator == Species.MOSQUITO and prey in Species.BLOOD_HOSTS):
					continue
				var size_guard := pow(2.0, -0.4 * trait_value[(prey * REGIONS + r) * TRAITS + SIZE])
				eaten[prey] += 0.22 * amount * got * stock[prey] * link[1] / maxf(food, 1e-6) * size_guard * perf[predator] * pred_mod[prey]
		for s in Species.COUNT:
			var amount := stock[s]
			if amount <= 0.0:
				continue
			var size := trait_value[(s * REGIONS + r) * TRAITS + SIZE]
			var gain: float
			if s == Species.TREE:
				gain = Species.GROWTH[s] * perf[s] * (0.3 + 0.7 * w)
			elif s == Species.NEPENTHES:
				gain = Species.GROWTH[s] * perf[s] * (0.25 + 0.75 * intake[s]) / (1.0 + 0.15 * tree)
			else:
				gain = Species.GROWTH[s] * perf[s] * intake[s]
			gain *= pow(2.0, -0.25 * size)
			gain *= growth_mod[s]
			var rate: float = gain - Species.DEATH[s] - Species.CROWD[s] * amount * pow(2.0, 0.5 * size) - eaten[s] / amount - extra_death[s]
			stock[s] = amount * exp(clampf(rate / SUBSTEPS, -1.0, 1.0))

	for s in Species.COUNT:
		var k := s * REGIONS + r
		if pop[k] <= 0.0:
			continue
		pop[k] = stock[s] if stock[s] >= MIN_POP else 0.0
		if pop[k] > 0.0:
			_evolve(s, r, k, intake[s], eaten[s] / maxf(stock[s], MIN_POP))

## Equação do criador simplificada: a média anda na direção que aumenta a
## aptidão, com deriva maior em populações pequenas.
func _evolve(s: int, r: int, k: int, got: float, predation: float) -> void:
	var base := k * TRAITS
	var t_opt := trait_value[base + T_OPT]
	var tol := trait_value[base + DRY_TOL]
	var res := trait_value[base + SOOT_RES]
	var size := trait_value[base + SIZE]
	var need: float = Species.WATER_NEED[s]
	var stress := need * (1.0 - water[r]) if need > 0.0 else -need * water[r]
	var width: float = Species.THERMAL_WIDTH[s]
	var poison := 0.8 * soot[r]
	var g_temp := 2.0 * (temp[r] - t_opt) / (width * width)
	var g_tol := stress / maxf(1.0 - stress * (1.0 - tol), 0.05) - 0.2 / (1.0 - 0.2 * tol)
	var g_res := poison / maxf(1.0 - poison * (1.0 - res), 0.05) - 0.15 / (1.0 - 0.15 * res)
	var hunger := 0.0 if s in Species.PRODUCERS else 1.0 - got
	var g_size := 0.28 * minf(predation, 1.0) - 0.04 * hunger - 0.015 - 0.01 * size

	var gens: float = minf(Species.GENERATIONS[s], 4.0)
	var mutation := 1.0 + 2.0 * soot[r]
	var drift := sqrt(gens * mutation / (2000.0 * (pop[k] + 0.05)))
	trait_value[base + T_OPT] = t_opt + 0.02 * gens * mutation * g_temp + 0.15 * drift * rng.randfn()
	trait_value[base + DRY_TOL] = clampf(tol + 0.0006 * gens * mutation * g_tol + 0.008 * drift * rng.randfn(), 0.0, 1.0)
	trait_value[base + SOOT_RES] = clampf(res + 0.0006 * gens * mutation * g_res + 0.008 * drift * rng.randfn(), 0.0, 1.0)
	trait_value[base + SIZE] = clampf(size + 0.0015 * gens * mutation * g_size + 0.012 * drift * rng.randfn(), -3.0, Species.SIZE_MAX[s])

## Indivíduos se espalham entre vizinhos. Só há troca de genes dentro da mesma
## linhagem; linhagens diferentes não invadem uma região já ocupada.
func _migrate() -> void:
	for s in Species.COUNT:
		if not alive_species[s]:
			continue
		var rate: float = Species.MIGRATION[s]
		for r in REGIONS:
			var k := s * REGIONS + r
			if pop[k] <= MIN_POP * 4.0:
				continue
			var list: Array = neighbors[r]
			var target: int = list[rng.randi() % list.size()]
			var j := s * REGIONS + target
			var moved := pop[k] * rate
			if pop[j] <= 0.0:
				if moved < MIN_POP:
					continue
				lineage[j] = lineage[k]
				for t in TRAITS:
					trait_value[j * TRAITS + t] = trait_value[k * TRAITS + t]
			elif lineage[j] == lineage[k]:
				var share := moved / (pop[j] + moved)
				for t in TRAITS:
					trait_value[j * TRAITS + t] = lerpf(trait_value[j * TRAITS + t], trait_value[k * TRAITS + t], share)
			else:
				continue
			pop[k] -= moved
			pop[j] += moved

static func distance(a: Array, b: Array) -> float:
	return Vector4((a[0] - b[0]) / 3.0, (a[1] - b[1]) / 0.25, (a[2] - b[2]) / 0.25, (a[3] - b[3]) / 0.7).length()

## Uma região que divergiu muito da média da sua linhagem funda uma linhagem nova,
## junto com as vizinhas parecidas com ela.
func _update_lineages() -> void:
	var sums := {}
	for s in Species.COUNT:
		for r in REGIONS:
			var k := s * REGIONS + r
			if pop[k] <= 0.0:
				continue
			var id := lineage[k]
			if not sums.has(id):
				sums[id] = [0.0, 0.0, 0.0, 0.0, 0.0]
			for t in TRAITS:
				sums[id][t] += trait_value[k * TRAITS + t] * pop[k]
			sums[id][TRAITS] += pop[k]
	for id: int in sums:
		var v: Array = sums[id]
		lineages[id].traits = [v[0] / v[4], v[1] / v[4], v[2] / v[4], v[3] / v[4]]
	for id in lineages.size():
		if lineages[id].died < 0 and not sums.has(id):
			lineages[id].died = year
	for id: int in sums:
		var s: int = lineages[id].species
		var far := -1
		var best := SPLIT_DISTANCE
		var count := 0
		for r in REGIONS:
			var k := s * REGIONS + r
			if pop[k] > 0.0 and lineage[k] == id:
				count += 1
				var d := distance(_traits_of(k), lineages[id].traits)
				if d > best:
					best = d
					far = r
		if far < 0 or count < 4:
			continue
		var founder := _traits_of(s * REGIONS + far)
		var new_id := lineages.size()
		lineages.append({"species": s, "born": year, "died": -1, "parent": id, "traits": founder})
		var queue := [far]
		lineage[s * REGIONS + far] = new_id
		while not queue.is_empty():
			var current: int = queue.pop_back()
			for n: int in neighbors[current]:
				var k := s * REGIONS + n
				if pop[k] > 0.0 and lineage[k] == id and distance(_traits_of(k), founder) < distance(_traits_of(k), lineages[id].traits):
					lineage[k] = new_id
					queue.append(n)

func _traits_of(k: int) -> Array:
	var b := k * TRAITS
	return [trait_value[b], trait_value[b + 1], trait_value[b + 2], trait_value[b + 3]]

func _check_extinctions() -> void:
	for s in Species.COUNT:
		if not alive_species[s]:
			continue
		var any := false
		for r in REGIONS:
			if pop[s * REGIONS + r] > 0.0:
				any = true
				break
		if not any:
			alive_species[s] = false
			events.append([year, "Extinção: %s" % Species.NAMES[s]])

## Resumo por espécie: biomassa, regiões ocupadas, linhagens vivas e médias.
func summary() -> Array:
	var out: Array = []
	for s in Species.COUNT:
		var total := 0.0
		var occupied := 0
		var ids := {}
		var mean := [0.0, 0.0, 0.0, 0.0]
		for r in REGIONS:
			var k := s * REGIONS + r
			if pop[k] > 0.0:
				total += pop[k]
				occupied += 1
				ids[lineage[k]] = true
				for t in TRAITS:
					mean[t] += trait_value[k * TRAITS + t] * pop[k]
		if total > 0.0:
			for t in TRAITS:
				mean[t] /= total
		out.append({"biomass": total, "regions": occupied, "lineages": ids.size(), "traits": mean})
	return out
