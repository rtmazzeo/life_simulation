class_name BiomeConfig
extends Resource
## Parâmetros físicos e climáticos do bioma.

@export var biome_name := "Sem nome"

@export_group("Calendário")
@export_range(1, 60) var days_per_month := 30
@export_range(1, 24) var months_per_year := 12

@export_group("Temperatura (°C)")
@export var temperature_mean := 22.0
@export var temperature_min := -5.0
@export var temperature_max := 45.0
@export var day_night_range := 14.0
@export var seasonal_range := 8.0
@export var lapse_per_100m := 0.65
@export var thermal_inertia_hours := 4.0

@export_group("Sol")
@export_range(0.0, 1.0) var solar_intensity := 1.0
@export var daylight_hours := 12.0
@export var daylight_seasonal_hours := 2.0
@export_range(-90.0, 90.0) var latitude_degrees := -19.0

@export_group("Geografia")
@export var min_altitude_m := 0.0
@export var max_altitude_m := 150.0
@export var relief_scale := 60.0
@export var cell_size := 30.0

@export_group("Chuva e umidade")
@export var annual_rainfall_mm := 1000.0
## Pesos mensais de janeiro a dezembro; são normalizados pelo sistema.
@export var monthly_rainfall_weights := PackedFloat32Array([0.12, 0.13, 0.14, 0.13, 0.11, 0.07, 0.04, 0.03, 0.03, 0.04, 0.06, 0.10])
@export_range(0.0, 1.0) var mean_relative_humidity := 0.65
@export var dry_season_evaporation_mm_day := 5.5

@export_group("Hidrologia e solo")
@export var soil_storage_capacity_mm := 180.0
@export var groundwater_capacity_mm := 600.0
@export var infiltration_sand_mm_hour := 18.0
@export var infiltration_loam_mm_hour := 10.0
@export var infiltration_clay_mm_hour := 3.0
@export var infiltration_rock_mm_hour := 0.2
@export var soil_drainage_fraction_hour := 0.0015
@export var groundwater_release_fraction_hour := 0.00015
@export var evaporation_temperature_factor := 0.035

@export_group("Rio e várzea")
## Quando falso, o terreno é um relevo fractal simples e não há rio.
@export var river_enabled := false
## Vazão de estiagem do rio principal que entra pela borda norte (m³/s).
@export var river_base_discharge_m3s := 8.0
## Vazão no pico da cheia (m³/s).
@export var river_flood_peak_m3s := 60.0
## Momento do pico da cheia, como fração do ano (0 = 1º de janeiro). Atrasa em relação à chuva.
@export_range(0.0, 1.0) var river_flood_peak_year_fraction := 0.30
## Largura (desvio-padrão) do pulso de cheia, em fração do ano.
@export_range(0.01, 0.5) var river_flood_width_year_fraction := 0.09
## Profundidade do canal principal na vazão de estiagem (mm).
@export var river_low_depth_mm := 800.0
## Expoente da curva-chave: profundidade ∝ vazão^expoente.
@export var river_rating_exponent := 0.7
## Profundidade do leito abaixo da superfície da várzea (m).
@export var river_bank_depth_m := 2.0
## Metade da largura da planície inundável, em fração da largura do mapa.
@export_range(0.05, 0.45) var floodplain_half_width_fraction := 0.30
## Queda da superfície da várzea entre a entrada e a saída do rio (m).
@export var floodplain_drop_m := 10.0
## Quantidades para um mapa de 96×96; escalam com a área do mapa (mínimo 1).
@export var corixo_count := 3
@export var lagoa_count := 5
@export var capao_count := 7

@export_group("Escoamento superficial")
## Fração da diferença de nível entre células vizinhas que passa por hora (máx. 0,25).
@export_range(0.0, 0.25) var surface_exchange_coefficient := 0.25
## Fração da água superficial que sai por hora pela borda sul (jusante).
@export_range(0.0, 1.0) var edge_drainage_fraction_hour := 0.10
