extends SceneTree
## Testes rápidos dos patógenos (cerca de 1 minuto):
##   godot --headless -s tests/pathogen_tests.gd
## A verificação completa (50.500 anos, 3 sementes) é longtime/calibrate.gd.

var failures := 0

func check(ok: bool, message: String) -> void:
	print(("  ok    " if ok else "  FALHA ") + message)
	if not ok:
		failures += 1

func _init() -> void:
	var biome: BiomeConfig = load("res://biome/test_biome.tres")

	print("Persistência e prevalência (6.000 anos, semente 1)")
	var sim := LongSim.new(biome, 1, true, true)
	var in_range := [0, 0, 0]
	var samples := 0
	var values_ok := true
	for y in 6000:
		sim.step()
		if sim.year >= 1500 and sim.year % 100 == 0:
			samples += 1
			for p in PathogenModel.COUNT:
				var h := sim.path.host_prevalence(p)
				if h >= 0.02 and h <= 0.30:
					in_range[p] += 1
		if sim.year % 500 == 0:
			for v in sim.path.inf:
				values_ok = values_ok and v >= 0.0 and v <= 1.0 and not is_nan(v)
			for v in sim.pop:
				values_ok = values_ok and v >= 0.0 and not is_nan(v)
	for p in PathogenModel.COUNT:
		check(sim.path._total_burden(p) > 0.0, "%s continua presente no ano 6.000" % PathogenModel.NAMES[p])
		check(float(in_range[p]) / samples >= 0.8, "%s: prevalência em 2%%–30%% em %d%% das amostras" % [PathogenModel.NAMES[p], 100 * in_range[p] / samples])
	check(values_ok, "infecção entre 0 e 1 e populações válidas")

	print("Patógenos só afetam criaturas")
	check(not sim.path.summary(0).has("human"), "nenhum índice de ameaça a humano")
	var plants_free := true
	for p in PathogenModel.COUNT:
		for s in [Species.TREE, Species.NEPENTHES]:
			for r in LongSim.REGIONS:
				plants_free = plants_free and sim.path.inf[sim.path._k(p, s, r)] == 0.0
	check(plants_free, "plantas não são infectadas")

	print("Determinismo (1.500 anos)")
	var a := LongSim.new(biome, 5, true, true)
	var b := LongSim.new(biome, 5, true, true)
	for y in 1500:
		a.step()
		b.step()
	check(a.path.inf == b.path.inf and a.pop == b.pop, "mesma semente, mesmo resultado")

	print("\n%d falha(s)" % failures)
	quit(1 if failures > 0 else 0)
