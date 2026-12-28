extends SceneTree
## godot --headless -s tests/long_tests.gd

func _init() -> void:
	var biome: BiomeConfig = load("res://biome/test_biome.tres")
	var a := LongSim.new(biome, 7, true)
	var b := LongSim.new(biome, 7, true)
	for y in 2000:
		a.step()
		b.step()
	var valid := true
	for v in a.pop:
		valid = valid and not is_nan(v) and v >= 0.0 and v < 1000.0
	for v in a.trait_value:
		valid = valid and not is_nan(v)
	var same := a.pop == b.pop and a.trait_value == b.trait_value
	print("populações válidas: ", valid, " · determinístico: ", same)
	quit(0 if valid and same else 1)
