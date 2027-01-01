class_name Simulation
extends RefCounted
## Motor ambiental sem dependência de interface gráfica.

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
	# A ordem é intencional: tempo -> insolação -> temperatura -> balanço hídrico -> fuligem
	# (a fuligem usa os fluxos d'água da hora e devolve seus efeitos para a hora seguinte).
	systems = [Climate.new(world_seed), SolarCycle.new(), Temperature.new(), Hydrology.new(world_seed), Soot.new()]
	for system in systems:
		system.setup(world, biome, clock)

func step(hours := 1) -> void:
	for i in hours:
		clock.advance()
		for system in systems:
			system.step(world, biome, clock)
