extends SceneTree
## Calibração e verificação dos patógenos no protótipo.
## godot --headless -s longtime/calibrate.gd -- --years=50500 --seed=1 [--e0=1.5 --bites=8 ...]
##
## Critério (docs/DECISOES.md): o patógeno "se mantém endêmico" numa semente se
## (1) não é erradicado antes do ano 50.500 e
## (2) em pelo menos 80% das amostras de 100 em 100 anos, entre 1.500 e 50.500,
##     a prevalência média nos hospedeiros competentes fica entre 2% e 30%.

const WINDOW_START := 1500
const LOW := 0.02
const HIGH := 0.30
const SHARE := 0.8

func _init() -> void:
	var args := {"years": 50500, "seed": 1, "every": 2500, "quiet": 0}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1]
	var years := int(args.years)
	var sim := LongSim.new(load("res://biome/test_biome.tres"), int(args.seed), true, true)
	var path := sim.path
	for key in ["gamma_h", "gamma_m", "omega", "bites", "direct_rate", "res_gain", "res_decay", "min_inf", "seed_amount", "vec_cost_ref", "accept_tol", "dir_ref"]:
		if args.has(key):
			path.set(key, float(args[key]))
	for p in PathogenModel.COUNT:
		if args.has("e0"):
			path.eff[p] = float(args.e0)
		if args.has("v0"):
			path.vir[p] = float(args.v0)
		if args.has("d0"):
			path.direct[p] = float(args.d0)
	var in_range := [0, 0, 0]
	var samples := [0, 0, 0]
	var eradicated := [-1, -1, -1]
	var start := Time.get_ticks_msec()
	for y in years:
		sim.step()
		for p in PathogenModel.COUNT:
			if eradicated[p] < 0 and sim.year > PathogenModel.SEED_YEAR and path._total_burden(p) < 1e-9:
				eradicated[p] = sim.year
		if sim.year >= WINDOW_START and sim.year % 100 == 0:
			for p in PathogenModel.COUNT:
				samples[p] += 1
				var h := path.host_prevalence(p)
				if h >= LOW and h <= HIGH:
					in_range[p] += 1
		if int(args.quiet) == 0 and sim.year % int(args.every) == 0:
			var line := "ano %6d |" % sim.year
			for p in PathogenModel.COUNT:
				var sm := path.summary(p)
				line += " %s hosp %.3f mosq %.3f reg %2d v %.2f e %.2f d %.2f |" % [PathogenModel.NAMES[p].left(4),
					sm.host_prevalence, sm.prevalence[Species.MOSQUITO], sm.regions, sm.virulence, sm.vector_eff, sm.direct]
			print(line)
	for p in PathogenModel.COUNT:
		var aff_line := ""
		for sp in range(2, Species.COUNT):
			aff_line += " %s %.2f" % [Species.NAMES[sp].left(4), path.aff[p][sp]]
		print("AFINIDADES %s:%s" % [PathogenModel.NAMES[p], aff_line])
	var passed := 0
	for p in PathogenModel.COUNT:
		var share := float(in_range[p]) / maxf(samples[p], 1)
		var persisted: bool = eradicated[p] < 0 or eradicated[p] > years
		var ok: bool = persisted and share >= SHARE
		passed += 1 if ok else 0
		print("RESULTADO semente %s | %s | erradicado no ano %d | na faixa %.0f%% | %s" % [args.seed, PathogenModel.NAMES[p],
			eradicated[p], share * 100.0, "PASSA" if ok else "FALHA"])
	print("TEMPO %d s | %d de 3 passam" % [(Time.get_ticks_msec() - start) / 1000, passed])
	quit()
