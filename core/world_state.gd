class_name WorldState
extends RefCounted
## Estado compartilhado do mundo. Quantidades de água são lâminas equivalentes em mm por célula.

enum Soil { SAND, LOAM, CLAY, ROCK }
const SOIL_NAMES := ["Arenoso", "Franco", "Argiloso", "Rochoso"]
## Forma do relevo: define o papel hidrológico da célula.
enum Landform { UPLAND, FLOODPLAIN, CHANNEL, CORIXO, LAGOA, CAPAO }
const LANDFORM_NAMES := ["Terra firme", "Várzea", "Canal do rio", "Corixo", "Lagoa", "Capão"]

var width: int
var height: int

# Geografia por célula
var altitude := PackedFloat32Array()
var grad_x := PackedFloat32Array()
var grad_y := PackedFloat32Array()
var slope := PackedFloat32Array()
var soil := PackedByteArray()
var landform := PackedByteArray()
## Células do canal principal, da entrada (borda norte) à saída (borda sul).
var river_path := PackedInt32Array()
var light := PackedFloat32Array()
var temperature := PackedFloat32Array()

# Estado hidrológico por célula (mm)
var soil_water_mm := PackedFloat32Array()
var groundwater_mm := PackedFloat32Array()
var surface_water_mm := PackedFloat32Array()
var rainfall_mm_hour := PackedFloat32Array()
var evaporation_mm_hour := PackedFloat32Array()
var runoff_mm_hour := PackedFloat32Array()

# Diagnóstico global
var sun_intensity := 0.0
var mean_altitude := 0.0
var total_rainfall_mm := 0.0
var total_evaporation_mm := 0.0
## Balanço hídrico (mm médios por célula): entradas e saídas explícitas.
var total_runoff_out_mm := 0.0     # saída superficial pela borda de jusante (fora do rio)
var total_river_in_mm := 0.0       # água que o rio traz pela borda de entrada
var total_river_out_mm := 0.0      # água que o rio leva pela borda de saída
var river_discharge_m3s := 0.0

## Estado do tempo (regional) escrito pelo sistema Climate.
var climate_active := false          # quando verdadeiro, a vazão do rio vem do clima
var cloud_cover := 0.0               # 0 = céu limpo, 1 = encoberto
var vapor_pressure_kpa := 2.0        # pressão de vapor do ar (regional)
var wind_x := 0.0                    # m/s, positivo para leste
var wind_y := 0.0                    # m/s, positivo para sul (eixo y do mapa)
var temp_anomaly_c := 0.0            # desvio regional por frentes, ondas de calor etc.
var mean_temperature_c := 26.0       # média do mapa na última hora (escrita por Temperature)
var regional_rain_mm_hour := 0.0     # chuva média no mapa na hora atual
var weather_text := "Estável"

func _init(w: int, h: int) -> void:
	width = w
	height = h
	var n := w * h
	for array in [altitude, grad_x, grad_y, slope, light, temperature,
		soil_water_mm, groundwater_mm, surface_water_mm,
		rainfall_mm_hour, evaporation_mm_hour, runoff_mm_hour]:
		array.resize(n)
	soil.resize(n)
	landform.resize(n)

func size() -> int:
	return width * height

func index(x: int, y: int) -> int:
	return y * width + x

func total_stored_water_mm() -> float:
	var total := 0.0
	for i in size():
		total += soil_water_mm[i] + groundwater_mm[i] + surface_water_mm[i]
	return total

static func average(values: PackedFloat32Array) -> float:
	var total := 0.0
	for v in values:
		total += v
	return total / maxi(values.size(), 1)
