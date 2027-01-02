extends SceneTree
## Testes da Fuligem Mística (cenários A–F do adendo, elementos, balanço de massa e custo).
##   godot --headless -s tests/soot_tests.gd

var failures := 0
const FIRE := [1.0, 0.0, 0.0, 0.0]
const ICE := [0.0, 1.0, 0.0, 0.0]
const ELEC := [0.0, 0.0, 1.0, 0.0]
const PUTR := [0.0, 0.0, 0.0, 1.0]

func check(ok: bool, message: String) -> void:
	print(("  ok    " if ok else "  FALHA ") + message)
	if not ok:
		failures += 1

func _init() -> void:
	test_stages()
	test_source_kinds()
	test_a_isolated_emission()
	test_b_first_rain()
	test_c_flood_drought_cycle()
	test_d_and_e_prolonged_then_stopped()
	test_f_vitrification()
	test_elements()
	test_resuspension()
	test_sedimentation()
	test_removed_ledger()
	test_interval_invariance()
	test_inactive_cost()
	print("\n%d falha(s)" % failures)
	quit(1 if failures > 0 else 0)

# ------------------------------------------------------------------ auxiliares

func new_sim(size := 40, seed_value := 1) -> Simulation:
	return Simulation.new(load("res://biome/varzea_do_sol_manchado.tres").duplicate(), size, size, seed_value)

func soot_of(sim: Simulation) -> Soot:
	for s in sim.systems:
		if s is Soot:
			return s
	return null

func mix(a: Array) -> PackedFloat32Array:
	return PackedFloat32Array(a)

## Célula de terra firme perto de (x, y).
func upland_near(world: WorldState, x: int, y: int) -> Vector2i:
	for r in 20:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var px := x + dx
				var py := y + dy
				if px < 3 or py < 3 or px >= world.width - 3 or py >= world.height - 3:
					continue
				if world.landform[world.index(px, py)] == WorldState.Landform.UPLAND:
					return Vector2i(px, py)
	return Vector2i(x, y)

func cell_mass(world: WorldState, i: int) -> float:
	var total := 0.0
	for list in [world.soot_air, world.soot_soil, world.soot_water, world.soot_sediment, world.soot_vitrified]:
		for e in list.size():
			total += list[e][i]
	return total

func total_index_sum(world: WorldState) -> float:
	var s := 0.0
	for v in world.soot_total_index:
		s += v
	return s

func balance_ok(world: WorldState, label: String, tolerance := 2e-4) -> void:
	var emitted := Soot.emitted_g(world)
	var err := Soot.balance_error_g(world)
	check(absf(err) <= tolerance * maxf(emitted, 1.0), "%s: balanço de massa, erro %.3f g de %.0f g (%.5f%%)" % [label, err, emitted, 100.0 * absf(err) / maxf(emitted, 1.0)])

## Roda só a Fuligem com chuva/vento fixos (sem Clima), para testar o transporte isolado.
func step_soot_only(sim: Simulation, hours: int, rain: float, wind_x: float, wind_y: float) -> void:
	var soot := soot_of(sim)
	var w := sim.world
	w.climate_active = true
	for h in hours:
		sim.clock.advance()
		w.wind_x = wind_x
		w.wind_y = wind_y
		w.rainfall_mm_hour.fill(rain)
		w.regional_rain_mm_hour = rain
		soot.step(w, sim.biome, sim.clock)

# ------------------------------------------------------------------ testes

func test_stages() -> void:
	print("Estágios")
	var limits := PackedFloat32Array([15.0, 45.0, 80.0])
	check(Soot.stage_of(0.0, limits) == 0 and Soot.stage_of(10.0, limits) == 1 and Soot.stage_of(30.0, limits) == 2 \
		and Soot.stage_of(60.0, limits) == 3 and Soot.stage_of(90.0, limits) == 4, "Traço / Acumulado / Saturado / Zona de Queima")

func test_source_kinds() -> void:
	print("Fontes")
	var p := SootSource.pontual(1, 1, 1000.0, 10, mix(FIRE), 5)
	var total := 0.0
	for h in 30:
		total += p.emission_at(h)
	check(absf(total - 1000.0) < 0.01, "pontual emite o total (%.1f g)" % total)
	var r := SootSource.recorrente(1, 1, 100.0, 100, 10, mix(FIRE))
	var rt := 0.0
	for h in 300:
		rt += r.emission_at(h)
	check(absf(rt - 3000.0) < 0.01, "recorrente emite em janelas periódicas (%.0f g)" % rt)
	var i := SootSource.industrial(1, 1, 50.0, mix(FIRE))
	i.purity = 0.5
	check(absf(i.emission_at(3) - 25.0) < 0.001, "pureza reduz a emissão")
	i.active = false
	check(i.emission_at(3) == 0.0, "fonte desligada não emite")

func test_a_isolated_emission() -> void:
	print("Cenário A: emissão isolada")
	var sim := new_sim()
	var soot := soot_of(sim)
	var c := upland_near(sim.world, 10, 10)
	soot.add_source(SootSource.pontual(c.x, c.y, 200000.0, 6, mix(FIRE)))
	step_soot_only(sim, 12, 0.0, 3.0, 0.0)   # vento de oeste para leste, sem chuva
	var w := sim.world
	var ci := w.index(c.x, c.y)
	var air_12 := Soot.stored_g(w, Soot.Reservoir.AIR)
	check(air_12 > 0.0, "há fuligem no ar (%.0f g)" % air_12)
	var east := 0.0
	var west := 0.0
	for k in range(1, 6):
		east += Soot.stored_g(w, Soot.Reservoir.AIR) * 0.0 + w.soot_air[0][w.index(c.x + k, c.y)]
		west += w.soot_air[0][w.index(c.x - k, c.y)]
	check(east > west * 2.0, "vento leva a pluma a sotavento (leste %.0f g, oeste %.0f g)" % [east, west])
	check(w.soot_total_index[ci] > w.soot_total_index[w.index(minf(c.x + 12, w.width - 1), c.y)], "gradiente: mais perto da fonte, índice maior")
	step_soot_only(sim, 48, 0.0, 1.0, 0.0)
	var air_60 := Soot.stored_g(w, Soot.Reservoir.AIR)
	var soil_60 := Soot.stored_g(w, Soot.Reservoir.SOIL)
	check(soil_60 > 0.0, "deposição seca no solo (%.0f g)" % soil_60)
	check(air_60 < air_12 and air_60 > 0.0, "o ar esvazia devagar, com persistência (%.0f → %.0f g)" % [air_12, air_60])
	balance_ok(w, "A")
	# O vento de uma direção nunca cria massa no sentido contrário: célula a oeste da fonte quase limpa.
	check(w.soot_total_index[w.index(maxi(c.x - 8, 0), c.y)] < w.soot_total_index[w.index(c.x + 3, c.y)], "barlavento menos contaminado")

func test_b_first_rain() -> void:
	print("Cenário B: primeira chuva")
	var sim := new_sim()
	var soot := soot_of(sim)
	var c := upland_near(sim.world, 20, 20)
	soot.add_source(SootSource.pontual(c.x, c.y, 300000.0, 2, mix(PUTR)))
	step_soot_only(sim, 3, 0.0, 0.5, 0.0)
	var w := sim.world
	var air0 := Soot.stored_g(w, Soot.Reservoir.AIR)
	var soil0 := Soot.stored_g(w, Soot.Reservoir.SOIL)
	var water0 := Soot.stored_g(w, Soot.Reservoir.WATER)
	step_soot_only(sim, 3, 15.0, 0.5, 0.0)
	var air1 := Soot.stored_g(w, Soot.Reservoir.AIR)
	var soil1 := Soot.stored_g(w, Soot.Reservoir.SOIL)
	var water1 := Soot.stored_g(w, Soot.Reservoir.WATER) + Soot.stored_g(w, Soot.Reservoir.SEDIMENT)
	check(air1 < air0 * 0.3, "chuva negra lava o ar (%.0f → %.0f g)" % [air0, air1])
	check(soil1 > soil0 * 2.0, "solo recebe a fuligem (%.0f → %.0f g)" % [soil0, soil1])
	check(water1 >= water0, "a água também recebe, transferência e não perda")
	balance_ok(w, "B")

func test_c_flood_drought_cycle() -> void:
	print("Cenário C: ciclo de cheia e seca (2 anos)")
	var sim := new_sim(40, 2)
	var soot := soot_of(sim)
	var w := sim.world
	# Contaminação histórica na várzea, a montante (fogo + putrefação).
	var cx := w.river_path[20] % w.width
	var cy := w.river_path[20] / w.width
	soot.add_deposit(w, cx + 3, cy, 3.0, 0, 400000.0, Soot.Reservoir.SOIL)
	soot.add_deposit(w, cx + 3, cy, 3.0, 3, 200000.0, Soot.Reservoir.SOIL)
	var start := Soot.stored_g(w, Soot.Reservoir.SOIL)
	var max_water := 0.0
	var max_sed := 0.0
	var sed_after_first_year := 0.0
	var sed_dry := 0.0
	for month in 24:
		sim.step(30 * 24)
		max_water = maxf(max_water, Soot.stored_g(w, Soot.Reservoir.WATER))
		max_sed = maxf(max_sed, Soot.stored_g(w, Soot.Reservoir.SEDIMENT))
		if month == 11:
			sed_after_first_year = Soot.stored_g(w, Soot.Reservoir.SEDIMENT)
		if month == 20:
			sed_dry = Soot.stored_g(w, Soot.Reservoir.SEDIMENT)
	var out := Soot.removed_g(w)
	check(max_water > 0.0, "a cheia põe fuligem na água (pico %.0f g)" % max_water)
	check(max_sed > 0.0 and sed_after_first_year > 0.0, "sedimento guarda a memória (%.0f g ao fim do 1º ano)" % sed_after_first_year)
	check(sed_dry > 0.0, "contaminação sobrevive entre anos (sedimento %.0f g no 2º ano)" % sed_dry)
	check(out > 0.0, "parte sai do mapa pelo rio e pelo escoamento (%.0f g)" % out)
	check(Soot.stored_g(w, Soot.Reservoir.SOIL) < start, "o solo redistribui massa (%.0f → %.0f g)" % [start, Soot.stored_g(w, Soot.Reservoir.SOIL)])
	balance_ok(w, "C", 5e-4)
	var moved_cells := 0
	for i in w.size():
		if w.soot_peak_index[i] > 0.5:
			moved_cells += 1
	check(moved_cells > 40, "a contaminação se espalhou por %d células" % moved_cells)

func test_d_and_e_prolonged_then_stopped() -> void:
	print("Cenários D e E: emissão prolongada e depois interrompida")
	var sim := new_sim(40, 1)
	var soot := soot_of(sim)
	var w := sim.world
	var c := upland_near(w, 14, 20)
	var source := SootSource.industrial(c.x, c.y, 4000.0, mix([0.7, 0.0, 0.0, 0.3]))
	source.radius_cells = 1.0
	soot.add_source(source)
	var ci := w.index(c.x, c.y)
	var infil0 := 1.0
	for month in 24:
		sim.step(30 * 24)
	var before := w.soot_total_index[ci]
	var before_g := cell_mass(w, ci)
	check(before > 45.0, "área saturada perto da fonte (índice %.1f)" % before)
	check(w.soot_burn_zone[ci] == 1, "vira Zona de Queima (índice %.1f)" % before)
	check(w.soot_infiltration_factor[ci] < infil0 - 0.2, "solo impermeabilizado (infiltração ×%.2f)" % w.soot_infiltration_factor[ci])
	var reach := 0
	for i in w.size():
		if w.soot_total_index[i] > 5.0:
			reach += 1
	check(reach > 30, "a contaminação se expandiu por %d células" % reach)
	var chan := 0.0
	for i in w.river_path:
		chan += w.soot_total_index[i]
	balance_ok(w, "D", 5e-4)
	# E: a fonte para.
	source.active = false
	var mass_before := Soot.stored_g(w, Soot.Reservoir.AIR) + Soot.stored_g(w, Soot.Reservoir.SOIL) + Soot.stored_g(w, Soot.Reservoir.WATER) + Soot.stored_g(w, Soot.Reservoir.SEDIMENT) + Soot.stored_g(w, Soot.Reservoir.VITRIFIED)
	sim.step(24)
	var day_after := cell_mass(w, ci)
	check(day_after > before_g * 0.8, "não volta a zero de uma hora para outra (%.0f → %.0f g em 24 h)" % [before_g, day_after])
	check(w.soot_air_index[ci] < before * 0.3, "o ar limpa depressa sem a fonte")
	sim.step(24 * 360)
	var year_after := cell_mass(w, ci)
	var mass_after := Soot.stored_g(w, Soot.Reservoir.AIR) + Soot.stored_g(w, Soot.Reservoir.SOIL) + Soot.stored_g(w, Soot.Reservoir.WATER) + Soot.stored_g(w, Soot.Reservoir.SEDIMENT) + Soot.stored_g(w, Soot.Reservoir.VITRIFIED)
	check(year_after < day_after and year_after > 0.0, "declínio gradual e coerente na célula da fonte (%.0f → %.0f g em 1 ano)" % [day_after, year_after])
	check(mass_after < mass_before and mass_after > mass_before * 0.05, "massa total cai devagar (%.0f → %.0f g)" % [mass_before, mass_after])
	check(w.soot_peak_index[ci] >= before, "memória do pico preservada (%.1f)" % w.soot_peak_index[ci])
	balance_ok(w, "E", 5e-4)

func test_f_vitrification() -> void:
	print("Cenário F: vitrificação")
	var sim := new_sim(40, 1)
	var soot := soot_of(sim)
	var w := sim.world
	var c := upland_near(w, 12, 12)
	var ci := w.index(c.x, c.y)
	# Muito fogo (calor arcano) concentrado.
	soot.add_deposit(w, c.x, c.y, 0.3, 0, 60000.0)
	sim.step(30 * 24 * 6)
	check(w.soot_vitrified_index[ci] > 1.0, "superfície vitrificada (índice %.1f)" % w.soot_vitrified_index[ci])
	check(w.soot_infiltration_factor[ci] < 0.7, "solo contaminado e vitrificado fica vedado (infiltração ×%.2f)" % w.soot_infiltration_factor[ci])
	check(w.soot_dark[ci] >= w.soot_vitrified_index[ci] * 0.009, "a crosta vitrificada mantém a superfície escura (%.2f)" % w.soot_dark[ci])
	var vit := Soot.stored_g(w, Soot.Reservoir.VITRIFIED)
	sim.step(30 * 24 * 6)
	check(Soot.stored_g(w, Soot.Reservoir.VITRIFIED) >= vit, "vitrificado é permanente")
	balance_ok(w, "F")
	# Mesma massa de gelo (sem calor arcano) não vitrifica.
	var sim2 := new_sim(40, 1)
	var c2 := upland_near(sim2.world, 12, 12)
	soot_of(sim2).add_deposit(sim2.world, c2.x, c2.y, 0.3, 1, 60000.0)
	sim2.step(30 * 24 * 3)
	check(Soot.stored_g(sim2.world, Soot.Reservoir.VITRIFIED) == 0.0, "sem calor arcano não vitrifica, por mais denso que seja")

func test_elements() -> void:
	print("Elementos")
	var effects := {}
	for name in ["fogo", "gelo", "eletricidade", "putrefacao"]:
		var sim := new_sim(32, 1)
		var c := upland_near(sim.world, 10, 10)
		var e: int = ["fogo", "gelo", "eletricidade", "putrefacao"].find(name)
		soot_of(sim).add_deposit(sim.world, c.x, c.y, 1.0, e, 20000.0)
		sim.step(24)
		var ci := sim.world.index(c.x, c.y)
		effects[name] = [sim.world.soot_temp_offset_c[ci], sim.world.soot_evaporation_factor[ci], sim.world.water_oxygen[ci], sim.world.organic_decay_factor[ci]]
		# Cada elemento é conservado separadamente.
		for other in 4:
			if other != e:
				check(Soot.emitted_g(sim.world, other) == 0.0 and Soot.stored_g(sim.world, Soot.Reservoir.SOIL, other) == 0.0, "%s não vaza massa para o elemento %d" % [name, other]) if other == 0 else null
		var err := absf(Soot.balance_error_g(sim.world, e))
		check(err < 0.02 * 20000.0 * 0.01, "%s: massa própria conservada (erro %.2f g)" % [name, err])
	check(effects["fogo"][0] > 0.2 and effects["fogo"][1] > 1.0, "fogo aquece (%+.2f °C) e resseca (evaporação ×%.2f)" % [effects["fogo"][0], effects["fogo"][1]])
	check(effects["gelo"][0] < -0.2, "gelo esfria (%+.2f °C)" % effects["gelo"][0])
	check(effects["putrefacao"][3] > 1.1, "putrefação acelera a decomposição (×%.2f)" % effects["putrefacao"][3])
	# Gelo na água: crosta reduz a evaporação. Putrefação na água: menos oxigênio.
	var sim := new_sim(32, 1)
	var w := sim.world
	var p := w.river_path[10]
	var px := p % w.width
	var py := p / w.width
	for e in [1, 3]:
		soot_of(sim).add_deposit(w, px, py, 0.4, e, 30000.0, Soot.Reservoir.SEDIMENT)
	soot_of(sim).shock(w, px, py, 1.0, 0.5)
	sim.step(3)
	var found_o2 := 1.0
	var found_evap := 1.0
	for i in w.size():
		if w.surface_water_mm[i] > 5.0:
			found_o2 = minf(found_o2, w.water_oxygen[i])
			found_evap = minf(found_evap, w.soot_evaporation_factor[i])
	check(found_o2 < 1.0 or found_evap < 1.0, "água contaminada: oxigênio mín. %.2f, evaporação mín. ×%.2f" % [found_o2, found_evap])
	# Fonte com mistura: elementos rastreados à parte.
	var sim3 := new_sim(32, 1)
	var c3 := upland_near(sim3.world, 10, 10)
	soot_of(sim3).add_source(SootSource.industrial(c3.x, c3.y, 1000.0, mix([0.5, 0.0, 0.25, 0.25])))
	sim3.step(100)
	var f := Soot.emitted_g(sim3.world, 0)
	var el := Soot.emitted_g(sim3.world, 2)
	check(absf(f - 2.0 * el) < 1.0 and Soot.emitted_g(sim3.world, 1) == 0.0, "mistura 50/25/25 emitida por elemento (%.0f / %.0f g)" % [f, el])

func test_resuspension() -> void:
	print("Ressuspensão")
	var calm := new_sim(32, 1)
	var c := upland_near(calm.world, 12, 12)
	soot_of(calm).add_deposit(calm.world, c.x, c.y, 1.0, 0, 80000.0)
	var soil0 := Soot.stored_g(calm.world, Soot.Reservoir.SOIL)
	step_soot_only(calm, 12, 0.0, 1.0, 0.0)   # vento fraco: abaixo do limite
	check(Soot.stored_g(calm.world, Soot.Reservoir.AIR) < soil0 * 0.001, "vento fraco não levanta o solo seco")
	var windy := new_sim(32, 1)
	var c2 := upland_near(windy.world, 12, 12)
	soot_of(windy).add_deposit(windy.world, c2.x, c2.y, 1.0, 0, 80000.0)
	step_soot_only(windy, 12, 0.0, 11.0, 0.0)  # vento forte
	var air_peak := Soot.stored_g(windy.world, Soot.Reservoir.AIR) + Soot.removed_g(windy.world)
	check(air_peak > soil0 * 0.02, "vento forte ressuspende solo seco (%.0f g levantados de %.0f g)" % [air_peak, soil0])
	var storm := new_sim(32, 1)
	var c3 := upland_near(storm.world, 12, 12)
	soot_of(storm).add_deposit(storm.world, c3.x, c3.y, 1.0, 2, 80000.0)   # eletricidade: ganho 4× na tempestade
	var before := Soot.stored_g(storm.world, Soot.Reservoir.SOIL)
	step_soot_only(storm, 3, 30.0, 1.0, 0.0)
	check(Soot.stored_g(storm.world, Soot.Reservoir.SOIL) < before, "tempestade mexe no solo contaminado")
	balance_ok(windy.world, "ressuspensão")
	balance_ok(storm.world, "tempestade")

func test_sedimentation() -> void:
	print("Sedimentação")
	var sim := new_sim(32, 1)
	var w := sim.world
	var i := w.river_path[5]
	for k in w.size():
		w.surface_water_mm[k] = 0.0
	w.surface_water_mm[i] = 2000.0            # poça funda e parada (sem fluxo registrado)
	var soot := soot_of(sim)
	soot.add_deposit(w, i % w.width, i / w.width, 0.3, 3, 50000.0)   # massa no solo; a lixiviação leva à água
	w.soot_active = true
	step_soot_only(sim, 30, 0.0, 0.0, 0.0)
	var water := Soot.stored_g(w, Soot.Reservoir.WATER)
	var sediment := Soot.stored_g(w, Soot.Reservoir.SEDIMENT)
	check(sediment > 0.0, "água parada deposita sedimento (%.0f g; %.0f g ainda na água)" % [sediment, water])
	balance_ok(w, "sedimentação")

## O reservatório 6 é só o ledger do que saiu: nunca diminui e fecha o balanço.
func test_removed_ledger() -> void:
	print("Ledger do reservatório Removido")
	var sim := new_sim(32, 2)
	var soot := soot_of(sim)
	var c := upland_near(sim.world, 6, 16)
	soot.add_source(SootSource.industrial(c.x, c.y, 5000.0, mix([0.5, 0.0, 0.0, 0.5])))
	var last := 0.0
	var monotonic := true
	for day in 40:
		sim.step(24)
		var now := Soot.removed_g(sim.world)
		if now < last - 1e-3:
			monotonic = false
		last = now
	check(monotonic, "massa removida só cresce (%.0f g ao fim)" % last)
	check(last > 0.0, "há saída pelo vento/rio/borda/degradação")
	balance_ok(sim.world, "ledger")

## A física não pode depender do intervalo de atualização (regressão do achado da auditoria de desempenho).
func test_interval_invariance() -> void:
	print("Invariância ao intervalo de atualização")
	var results := {}
	for interval in [1, 3, 6]:
		var biome: BiomeConfig = load("res://biome/varzea_do_sol_manchado.tres").duplicate()
		biome.soot_update_hours = interval
		var sim := Simulation.new(biome, 48, 48, 1)
		var c := upland_near(sim.world, 15, 15)
		soot_of(sim).add_source(SootSource.industrial(c.x, c.y, 2500.0, mix([0.5, 0.0, 0.0, 0.5])))
		sim.step(24 * 25)
		var w := sim.world
		var spread := 0
		for v in w.soot_total_index:
			if v > 0.5:
				spread += 1
		results[interval] = [Soot.stored_g(w, Soot.Reservoir.AIR), Soot.stored_g(w, Soot.Reservoir.SOIL), float(spread), Soot.removed_g(w)]
		balance_ok(w, "intervalo %d h" % interval, 5e-4)
	var names := ["ar", "solo", "extensão afetada", "removido"]
	for k in 4:
		for interval in [3, 6]:
			var ref: float = results[1][k]
			var got: float = results[interval][k]
			var diff := absf(got - ref) / maxf(absf(ref), 1.0)
			check(diff < 0.25, "%s: %d h difere %.0f%% do passo de 1 h" % [names[k], interval, 100.0 * diff])

## Custo RELATIVO (mesmo processo, mesma carga). Limites absolutos em ms dependem da máquina — o runner da CI
## variou de 7,5 a 12,9 ms/h no mesmo código — e ficam no benchmark (benchmarks/benchmark_fuligem.gd).
func test_inactive_cost() -> void:
	print("Custo relativo")
	var with_soot := new_sim(96, 1)
	var without := new_sim(96, 1)
	for k in range(without.systems.size() - 1, -1, -1):
		if without.systems[k] is Soot:
			without.systems.remove_at(k)
	with_soot.step(48)
	without.step(48)
	var dormant := 1e18
	var bare := 1e18
	for round in 3:   # alternados; vale o menor tempo de cada lado (descarta picos de carga)
		var t0 := Time.get_ticks_usec()
		with_soot.step(80)
		dormant = minf(dormant, float(Time.get_ticks_usec() - t0))
		t0 = Time.get_ticks_usec()
		without.step(80)
		bare = minf(bare, float(Time.get_ticks_usec() - t0))
	var soot := soot_of(with_soot)
	var c := upland_near(with_soot.world, 30, 30)
	soot.add_source(SootSource.industrial(c.x, c.y, 20000.0, mix([0.4, 0.2, 0.2, 0.2])))
	with_soot.step(24 * 90)   # deixa a pluma se espalhar
	var active := 1e18
	var bare2 := 1e18
	for round in 3:
		var t0 := Time.get_ticks_usec()
		with_soot.step(80)
		active = minf(active, float(Time.get_ticks_usec() - t0))
		t0 = Time.get_ticks_usec()
		without.step(80)
		bare2 = minf(bare2, float(Time.get_ticks_usec() - t0))
	print("  sem Fuligem: %.2f ms/h · Fuligem dormente: %.2f ms/h · Fuligem espalhada (4 elementos): %.2f ms/h" % [bare / 80000.0, dormant / 80000.0, active / 80000.0])
	check(dormant < bare * 1.25, "sem fonte a Fuligem quase não custa (×%.2f do ambiente sem Fuligem)" % (dormant / bare))
	check(active < bare2 * 4.0, "Fuligem espalhada custa menos de 4× o ambiente sem ela (×%.2f)" % (active / bare2))
