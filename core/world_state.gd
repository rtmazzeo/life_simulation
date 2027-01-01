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

## Fluxos de água da hora (mm acumulados desde a última leitura pela Fuligem), gravados pela
## Hidrologia quando `soot_active` é verdadeiro. Positivo = leste (`flow_east`, face entre a célula e
## a seguinte) ou sul (`flow_south`). `flow_river` = água que a célula do canal repassa rio abaixo;
## `flow_edge` = água que sai pela borda sul.
var flow_east_mm := PackedFloat32Array()
var flow_south_mm := PackedFloat32Array()
var flow_river_mm := PackedFloat32Array()
var flow_edge_mm := PackedFloat32Array()

## Fuligem Mística (ver docs/FULIGEM.md). Massa em gramas por célula, um vetor por elemento.
var soot_active := false
var soot_elements: PackedStringArray = []
var soot_air: Array = []        # reservatório 1: ar
var soot_soil: Array = []       # reservatório 2: solo e superfície (deposição seca, lama, crosta)
var soot_water: Array = []      # reservatório 3: coluna d'água
var soot_sediment: Array = []   # reservatório 4: sedimento (memória ambiental)
var soot_vitrified: Array = []  # reservatório 5: vitrificado (permanente)
## Reservatório 6 (removido): totais acumulados por elemento, em g.
var soot_emitted_g := PackedFloat64Array()
var soot_out_wind_g := PackedFloat64Array()
var soot_out_river_g := PackedFloat64Array()
var soot_out_runoff_g := PackedFloat64Array()
var soot_degraded_g := PackedFloat64Array()
## Índices 0–100 por célula (soma dos elementos; referência em BiomeConfig.soot_reference_g_m2).
var soot_air_index := PackedFloat32Array()
var soot_soil_index := PackedFloat32Array()
var soot_water_index := PackedFloat32Array()
var soot_sediment_index := PackedFloat32Array()
var soot_total_index := PackedFloat32Array()
var soot_vitrified_index := PackedFloat32Array()
var soot_exposure := PackedFloat32Array()      # exposição acumulada (índice·hora)
var soot_peak_index := PackedFloat32Array()    # maior índice total já atingido (memória)
var soot_burn_hours := PackedFloat32Array()    # horas em Zona de Queima
var soot_burn_zone := PackedByteArray()        # 1 = Zona de Queima (persistente)
## Efeitos sobre os outros sistemas (neutros = 1,0 / 0,0). Lidos por Hidrologia, Temperatura e Sol.
var soot_infiltration_factor := PackedFloat32Array()
var soot_evaporation_factor := PackedFloat32Array()
var soot_dark := PackedFloat32Array()          # escurecimento da superfície (0–1)
var soot_temp_offset_c := PackedFloat32Array() # efeito térmico dos elementos (°C)
var soot_haze := PackedFloat32Array()          # opacidade do ar (0–1)
var water_oxygen := PackedFloat32Array()       # oxigênio relativo da água (1 = normal)
var organic_decay_factor := PackedFloat32Array()  # 1 = decomposição normal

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
	for array in [flow_east_mm, flow_south_mm, flow_river_mm, flow_edge_mm,
		soot_air_index, soot_soil_index, soot_water_index, soot_sediment_index, soot_total_index,
		soot_vitrified_index, soot_exposure, soot_peak_index, soot_burn_hours, soot_temp_offset_c,
		soot_dark, soot_haze]:
		array.resize(n)
	for array in [soot_infiltration_factor, soot_evaporation_factor, water_oxygen, organic_decay_factor]:
		array.resize(n)
		array.fill(1.0)
	soot_burn_zone.resize(n)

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
