extends SceneTree
func _init():
	var sim := Simulation.new(load("res://biome/varzea_do_sol_manchado.tres").duplicate(), 96, 96, 1)
	var soot: Soot
	for s in sim.systems:
		if s is Soot: soot = s
	soot.add_source(SootSource.industrial(30, 30, 3000.0, PackedFloat32Array([0.4,0.2,0.2,0.2])))
	soot.add_source(SootSource.recorrente(60, 40, 2000.0, 24 * 15, 48, PackedFloat32Array([0.4,0.2,0.2,0.2])))
	sim.step(24*60)
	for k in soot.profile_us: soot.profile_us[k] = 0
	sim.step(720)
	var out := ""
	for k in ["fracoes","ar","local","agua","efeitos"]:
		out += " %s %.2f" % [k, soot.profile_us[k] / 720000.0]
	print("PROF", out)
	quit()
