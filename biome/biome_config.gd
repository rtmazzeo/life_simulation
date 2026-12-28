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
