extends SceneTree
## Carregamento: todo script, recurso e cena do projeto precisa carregar; as classes dos sistemas
## ambientais precisam resolver e uma simulação mínima precisa montar e avançar.
##   godot --headless -s tests/carregamento_tests.gd

var failures := 0
var loaded := 0

func check(ok: bool, message: String) -> void:
	print(("  ok    " if ok else "  FALHA ") + message)
	if not ok:
		failures += 1

func _init() -> void:
	print("Carregamento de arquivos")
	scan("res://")
	check(failures == 0, "%d arquivos (.gd, .tres, .tscn) carregados" % loaded)
	print("Classes e sistemas ambientais")
	var biome = load("res://biome/varzea_do_sol_manchado.tres")
	check(biome is BiomeConfig, "bioma da Várzea carrega como BiomeConfig")
	var sim := Simulation.new(biome.duplicate(), 24, 24, 1)
	var names: Array[String] = []
	for system in sim.systems:
		names.append(system.get_script().get_global_name())
	for expected in ["Climate", "SolarCycle", "Temperature", "Hydrology", "Soot"]:
		check(expected in names, "sistema %s registrado no motor" % expected)
	sim.step(48)
	check(sim.clock.total_hours == 48, "simulação mínima avança 48 h")
	check(EnvironmentSummary.new(sim.world, sim.biome).regions == 64, "EnvironmentSummary instancia (64 regiões)")
	check(SootSource.industrial(1, 1, 1.0, PackedFloat32Array([1.0])) != null, "SootSource instancia")
	print("\n%d falha(s)" % failures)
	quit(1 if failures > 0 else 0)

func scan(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		check(false, "não abriu o diretório " + path)
		return
	for sub in dir.get_directories():
		if sub.begins_with(".") or sub == "addons":
			continue
		scan(path.path_join(sub))
	for file in dir.get_files():
		var ext := file.get_extension()
		if ext != "gd" and ext != "tres" and ext != "tscn":
			continue
		var full := path.path_join(file)
		if full == get_script().resource_path:
			loaded += 1   # este script já está carregado (recarregá-lo derruba o Godot)
			continue
		var res := ResourceLoader.load(full, "", ResourceLoader.CACHE_MODE_IGNORE)
		if res == null:
			check(false, "falha ao carregar " + full)
			continue
		if res is GDScript and not res.can_instantiate() and not (full.begins_with("res://tests/") or full.begins_with("res://benchmarks/") or res.is_abstract()):
			check(false, "script não instanciável: " + full)
			continue
		loaded += 1
