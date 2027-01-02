extends SceneTree
## Benchmark da Fuligem Mística e dos resumos anuais (não roda no CI).
##   godot --headless -s benchmarks/benchmark_fuligem.gd
## Custo em ms por hora simulada, em 96×96, com a fuligem já espalhada pelo mapa.

const SIZE := 96
const WARMUP_HOURS := 24 * 60
const MEASURE_HOURS := 24 * 30

var limit_ms := -1.0
var worst_default := 0.0

func _init() -> void:
	# Opcional: `-- --falhar-acima=8` sai com código 1 se o cenário padrão (4 elementos, 3 h) passar do limite (ms/h).
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--falhar-acima="):
			limit_ms = float(arg.substr(15))
	print("# Benchmark da Fuligem — %s" % Time.get_datetime_string_from_system())
	print("# Godot %s · CPU: %s · núcleos: %d · grade %d×%d" % [Engine.get_version_info().string, OS.get_processor_name(), OS.get_processor_count(), SIZE, SIZE])
	print("cenário | ms/h total | Fuligem ms/h (frações / ar / local / água / efeitos) | erro de balanço g (relativo)")
	run("sem fonte", 0, 3, false)
	run("1 fonte (fogo), atualização a cada 3 h", 1, 3, false, 1)
	run("4 elementos, atualização a cada 1 h", 4, 1, false)
	run("4 elementos, atualização a cada 3 h (padrão)", 4, 3, false)
	run("4 elementos, atualização a cada 6 h", 4, 6, false)
	run("1 elemento (fogo), atualização a cada 3 h", 1, 3, false)
	run("4 elementos, 3 h, com resumos anuais", 4, 3, true)
	if limit_ms > 0.0 and worst_default > limit_ms:
		print("FALHA: cenário padrão %.2f ms/h acima do limite %.2f ms/h" % [worst_default, limit_ms])
		quit(1)
		return
	quit()

func run(label: String, elements: int, interval: int, with_summary: bool, sources := 2) -> void:
	var biome: BiomeConfig = load("res://biome/varzea_do_sol_manchado.tres").duplicate()
	biome.soot_update_hours = interval
	var sim := Simulation.new(biome, SIZE, SIZE, 1)
	var soot: Soot
	for s in sim.systems:
		if s is Soot:
			soot = s
	if elements > 0:
		var mix := PackedFloat32Array([1.0, 0.0, 0.0, 0.0]) if elements == 1 else PackedFloat32Array([0.4, 0.2, 0.2, 0.2])
		soot.add_source(SootSource.industrial(30, 30, 3000.0, mix))
		if sources > 1:
			soot.add_source(SootSource.recorrente(60, 40, 2000.0, 24 * 15, 48, mix))
	var summary: EnvironmentSummary = EnvironmentSummary.new(sim.world, biome) if with_summary else null
	sim.step(WARMUP_HOURS)
	for k in soot.profile_us:
		soot.profile_us[k] = 0
	var t0 := Time.get_ticks_usec()
	for h in MEASURE_HOURS:
		sim.step(1)
		if summary != null:
			summary.record(sim.world, sim.biome, sim.clock)
	var total := (Time.get_ticks_usec() - t0) / 1000.0 / MEASURE_HOURS
	var p := soot.profile_us
	var soot_ms := 0.0
	for k in ["fracoes", "ar", "local", "agua", "efeitos"]:
		soot_ms += p[k] / 1000.0 / MEASURE_HOURS
	var parts := "%.2f / %.2f / %.2f / %.2f / %.2f" % [p["fracoes"] / 1000.0 / MEASURE_HOURS, p["ar"] / 1000.0 / MEASURE_HOURS, p["local"] / 1000.0 / MEASURE_HOURS, p["agua"] / 1000.0 / MEASURE_HOURS, p["efeitos"] / 1000.0 / MEASURE_HOURS]
	if label.begins_with("4 elementos, atualização a cada 3 h"):
		worst_default = total
	var err := Soot.balance_error_g(sim.world)
	print("%s | %.2f | %.2f (%s) | %+.1f g (%.5f%%)" % [label, total, soot_ms, parts, err, 100.0 * absf(err) / maxf(Soot.emitted_g(sim.world), 1.0)])
