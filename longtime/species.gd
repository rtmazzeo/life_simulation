class_name Species
extends RefCounted
## Espécies iniciais e teia alimentar. Todos os números são parâmetros de jogo,
## não medidas biológicas.

enum { TREE, NEPENTHES, MOSQUITO, DRAGONFLY, FISH, BEETLE, ROACH, RODENT, CENTIPEDE, NEUTRAL, COUNT }
## Recursos do ambiente (não evoluem).
enum { ALGAE = COUNT, DETRITUS, SEEDS, ALL }

const NAMES := ["Árvore alagadiça", "Nepentes", "Mosquito", "Libélula", "Peixe",
	"Besouro", "Barata", "Roedor", "Lacraia gigante",
	"Criatura neutra (4 patas)"]
const PRODUCERS := [TREE, NEPENTHES]

# growth: ganho máximo por ano; death: perda basal; crowd: competição interna
const GROWTH := [0.25, 0.7, 3.0, 1.8, 1.4, 1.6, 1.8, 1.3, 0.9, 1.5]
const DEATH := [0.04, 0.15, 0.6, 0.35, 0.25, 0.3, 0.3, 0.25, 0.15, 0.3]
const CROWD := [0.02, 0.25, 0.08, 0.3, 0.12, 0.12, 0.12, 0.25, 0.5, 0.15]
const GENERATIONS := [0.05, 0.3, 12.0, 1.0, 0.7, 1.0, 2.5, 2.0, 0.3, 1.0]  # por ano
## Quanto depende de água: > 0 precisa de água, < 0 sofre com alagamento.
const WATER_NEED := [0.4, 0.3, 0.9, 0.7, 1.0, -0.2, -0.1, -0.4, -0.25, 0.0]
const THERMAL_WIDTH := [9.0, 8.0, 7.0, 7.0, 7.0, 9.0, 11.0, 10.0, 8.0, 8.5]
const MIGRATION := [0.001, 0.001, 0.08, 0.1, 0.03, 0.04, 0.04, 0.04, 0.02, 0.04]

## Limite de tamanho (log2 do fator): insetos não passam de ~2-3x.
const SIZE_MAX := [3.0, 3.0, 1.0, 1.5, 2.5, 2.0, 1.5, 2.5, 2.5, 2.5]

## predador -> [[presa, preferência]]
const DIET := {
	# A neutra não tem atributo além das 4 patas (que não mudam nada nas regras).
	NEUTRAL: [[DETRITUS, 1.0]],
	NEPENTHES: [[MOSQUITO, 1.0], [BEETLE, 0.3], [ROACH, 0.3], [CENTIPEDE, 0.03]],
	MOSQUITO: [[ALGAE, 1.0], [DETRITUS, 0.5], [RODENT, 0.15], [CENTIPEDE, 0.1]],
	DRAGONFLY: [[MOSQUITO, 1.0]],
	FISH: [[ALGAE, 0.6], [MOSQUITO, 1.0], [DRAGONFLY, 0.4]],
	BEETLE: [[DETRITUS, 0.8], [SEEDS, 0.6]],
	ROACH: [[DETRITUS, 1.0]],
	RODENT: [[SEEDS, 1.0], [BEETLE, 0.4], [ROACH, 0.3]],
	CENTIPEDE: [[BEETLE, 0.7], [ROACH, 0.8], [RODENT, 0.6], [FISH, 0.15], [DETRITUS, 0.2], [NEUTRAL, 0.5]],
}
## Sugar sangue não mata o hospedeiro.
const BLOOD_HOSTS := [RODENT, CENTIPEDE]
