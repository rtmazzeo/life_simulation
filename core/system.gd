class_name SimSystem
extends RefCounted
## Base de todo sistema ambiental. Um sistema novo só precisa ser adicionado
## à lista em simulation.gd, sem alterar os outros.

## Chamado uma vez ao criar ou reiniciar o mundo.
func setup(_world: WorldState, _biome: BiomeConfig, _clock: SimClock) -> void:
	pass

## Chamado a cada hora simulada.
func step(_world: WorldState, _biome: BiomeConfig, _clock: SimClock) -> void:
	pass
