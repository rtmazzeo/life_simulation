class_name Simulation
extends RefCounted
## Lógica da simulação. Não depende de nenhum nó visual e roda sem janela.

var biome: BiomeConfig
var clock := SimClock.new()
var world: WorldState
var systems: Array[SimSystem] = []
var world_seed: int
var _width: int
var _height: int

func _init(config: BiomeConfig, width := 96, height := 96, seed_value := 1) -> void:
	biome = config
	_width = width
	_height = height
	world_seed = seed_value
	reset()

func reset() -> void:
	clock.reset()
	clock.days_per_month = biome.days_per_month
	clock.months_per_year = biome.months_per_year
	world = WorldState.new(_width, _height)
	TerrainGenerator.generate(world, biome, world_seed)
	# A ordem importa: o sol define a luz usada pela temperatura.
	systems = [SolarCycle.new(), Temperature.new()]
	for system in systems:
		system.setup(world, biome, clock)

func step(hours := 1) -> void:
	for i in hours:
		clock.advance()
		for system in systems:
			system.step(world, biome, clock)
