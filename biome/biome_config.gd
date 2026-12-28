class_name BiomeConfig
extends Resource
## Parâmetros do bioma, editáveis no inspetor. Novos parâmetros entram junto
## com o sistema que os usa (chuva e água nas próximas entregas).

@export var biome_name := "Sem nome"

@export_group("Calendário")
@export_range(1, 60) var days_per_month := 30
@export_range(1, 24) var months_per_year := 12

@export_group("Temperatura (°C)")
@export var temperature_mean := 22.0
@export var temperature_min := -5.0
@export var temperature_max := 45.0
@export var day_night_range := 14.0   ## diferença entre o alvo da noite e do meio-dia
@export var seasonal_range := 8.0     ## diferença entre verão e inverno
@export var lapse_per_100m := 0.65    ## esfriamento com a altitude
@export var thermal_inertia_hours := 4.0

@export_group("Sol")
@export_range(0.0, 1.0) var solar_intensity := 1.0
@export var daylight_hours := 12.0            ## média anual, em dia de 24 h
@export var daylight_seasonal_hours := 2.0    ## variação entre estações

@export_group("Relevo")
@export var relief_height := 150.0    ## metros
@export var relief_scale := 60.0      ## tamanho das feições, em células
@export var cell_size := 30.0         ## metros por célula
