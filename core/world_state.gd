class_name WorldState
extends RefCounted
## Estado comum do mundo. Os sistemas leem e escrevem aqui e não se chamam entre si.

enum Soil { SAND, LOAM, CLAY, ROCK }
const SOIL_NAMES := ["Arenoso", "Franco", "Argiloso", "Rochoso"]

var width: int
var height: int

# Por célula (índice = y * width + x)
var altitude := PackedFloat32Array()     # metros
var grad_x := PackedFloat32Array()       # metros por célula, leste positivo
var grad_y := PackedFloat32Array()       # metros por célula, sul positivo
var slope := PackedFloat32Array()        # módulo do gradiente
var soil := PackedByteArray()
var light := PackedFloat32Array()        # exposição solar atual, 0 a 1
var temperature := PackedFloat32Array()  # graus Celsius

# Globais
var sun_intensity := 0.0  # 0 (noite) a 1
var mean_altitude := 0.0

func _init(w: int, h: int) -> void:
	width = w
	height = h
	var n := w * h
	for array in [altitude, grad_x, grad_y, slope, light, temperature]:
		array.resize(n)
	soil.resize(n)

func size() -> int:
	return width * height

func index(x: int, y: int) -> int:
	return y * width + x

static func average(values: PackedFloat32Array) -> float:
	var total := 0.0
	for v in values:
		total += v
	return total / maxi(values.size(), 1)
