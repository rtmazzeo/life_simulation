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

@export_group("Clima")
## Variação de ano para ano da chuva (desvio-padrão relativo).
@export_range(0.0, 0.6) var rain_interannual_variability := 0.18
## Fração da chuva que vem de frentes (a restante é convectiva) na estação mais úmida; cresce na seca.
@export_range(0.0, 1.0) var frontal_share_wet := 0.35
@export_range(0.0, 1.0) var frontal_share_dry := 0.80
## Veranicos (pausas de 7–20 dias na estação chuvosa) por ano, em média.
@export var veranicos_per_year := 1.0
## Ondas de calor por ano (agosto–novembro), em média, e aquecimento (°C).
@export var heat_waves_per_year := 1.5
@export var heat_wave_warming_c := 4.0
## Resfriamento por frente fria na seca (friagem) e por frente na estação chuvosa (°C).
@export var friagem_cooling_c := 8.0
@export var front_cooling_wet_c := 2.5
## Redução máxima da luz com céu totalmente encoberto.
@export_range(0.0, 1.0) var cloud_light_reduction := 0.65
## Efeito do relevo na chuva (± fração), conforme o vento sopra morro acima ou abaixo.
@export_range(0.0, 0.8) var orographic_gain := 0.25
## Irregularidade espacial das tempestades convectivas (0 = chuva uniforme).
@export_range(0.0, 2.0) var storm_patchiness := 1.1
## Vento: velocidade média (m/s) e direção de onde sopra (graus, 0 = norte, 90 = leste).
@export var wind_mean_speed_ms := 2.5
@export_range(0.0, 360.0) var wind_prevailing_from_deg := 60.0
## Acréscimo de evaporação por m/s de vento.
@export var wind_evaporation_gain := 0.05
## Resfriamento de células alagadas de dia e do ar frio acumulado nas baixadas à noite (°C).
@export var water_cooling_c := 1.2
@export var cold_pool_cooling_c := 1.5
## Amplitude sazonal da umidade relativa e tempo de resposta do rio à chuva da bacia (dias).
@export_range(0.0, 0.4) var humidity_seasonal_amplitude := 0.14
@export var river_basin_response_days := 40.0
## Déficit de pressão de vapor (kPa) em que a evaporação potencial vale `dry_season_evaporation_mm_day`.
@export var evaporation_reference_vpd_kpa := 1.5
## Soma à temperatura de referência para que a média do ano simulado (com nuvens, frentes,
## bolsão de ar frio e água) coincida com `temperature_mean`. Medida com o relatório de clima.
@export var temperature_weather_offset_c := 0.0

@export_group("Fuligem: elementos e escala")
## Elementos rastreados separadamente (massa própria). Nomes reconhecidos: fogo, gelo, eletricidade, putrefacao.
@export var soot_elements := PackedStringArray(["fogo", "gelo", "eletricidade", "putrefacao"])
## Densidade (g/m²) em que o índice 0–100 chega a 100 (soma de ar, solo, água, sedimento e vitrificado).
@export var soot_reference_g_m2 := 50.0
## Limites de estágio (índice): Traço até o 1º, Acumulado até o 2º, Saturado até o 3º, depois Zona de Queima.
@export var soot_stage_limits := PackedFloat32Array([15.0, 45.0, 80.0])
## A Zona de Queima persiste até o índice cair abaixo deste valor.
@export var soot_burn_zone_exit_index := 50.0
## Intervalo de atualização do transporte (horas). Fluxos e chuva são acumulados no intervalo.
@export_range(1, 12) var soot_update_hours := 3
@export_group("Fuligem: ar")
## Fração do ar que se desloca por m/s de vento por hora (transporte efetivo, com mistura), e limite por passo.
@export var soot_advection_per_ms := 0.10
@export_range(0.0, 0.3) var soot_advection_max := 0.3
## Fração do ar que se difunde aos 4 vizinhos por hora.
@export_range(0.0, 0.3) var soot_diffusion_hour := 0.04
## Barreira do relevo: a passagem cai por exp(-k·subida em m).
@export var soot_barrier_per_m := 0.35
## Deposição seca por hora (ar → solo ou água), multiplicada por vegetação/baixada e reduzida pelo vento.
@export var soot_dry_deposition_hour := 0.012
@export var soot_wind_deposition_damping := 0.25
@export var soot_depression_deposition_gain := 1.0
@export var soot_capao_deposition_gain := 1.5
## Lavagem pela chuva (chuva negra): fração do ar removida = 1 − exp(−k·mm).
@export var soot_washout_per_mm := 0.12
@export_group("Fuligem: solo, água e sedimento")
## Ressuspensão pelo vento (fração/h por (m/s acima do limite)²) em solo seco.
@export var soot_wind_threshold_ms := 5.0
@export var soot_wind_resuspension := 0.0012
## Tempestade (chuva local acima do limite, mm/h) ressuspende esta fração por hora do solo.
@export var soot_storm_threshold_mm_hour := 6.0
@export var soot_storm_resuspension := 0.02
## Lixiviação do solo para a água (fração/h em célula alagada) e arraste da chuva sobre solo encharcado.
@export var soot_leaching_hour := 0.05
@export var soot_rain_wash_soil_per_mm := 0.01
## Lâmina (mm) a partir da qual a célula conta como alagada para a fuligem.
@export var soot_wet_threshold_mm := 5.0
## Sedimentação na água parada (fração/h) e na água que seca (fração/h máxima).
@export var soot_settling_hour := 0.08
@export var soot_dry_settling_hour := 0.6
## Ressuspensão do sedimento pela correnteza (fração/h por fração da água que se move na hora).
@export var soot_sediment_resuspension := 0.05
## Sedimento exposto (célula seca) vira solo/crosta nesta fração/h.
@export var soot_sediment_exposure_hour := 0.03
## Degradação natural (fração/h) por elemento, na ordem de `soot_elements`; muito lenta.
@export var soot_decay_hour := PackedFloat32Array([0.000001, 0.000001, 0.000001, 0.000005])
## Multiplicador da ressuspensão por tempestade, por elemento (eletricidade descarrega e levanta).
@export var soot_storm_gain := PackedFloat32Array([1.0, 1.0, 4.0, 1.0])
@export_group("Fuligem: vitrificação")
## Vitrifica se o índice do solo ≥ este valor E a densidade de fogo no solo ≥ o limite abaixo (calor arcano).
@export var soot_vitrify_index_min := 80.0
@export var soot_vitrify_fire_g_m2 := 30.0
@export var soot_vitrify_hour := 0.0004
@export_group("Fuligem: efeitos no ambiente")
## Impermeabilização: redução máxima da infiltração pelo índice do solo (e quase total se vitrificado).
@export_range(0.0, 1.0) var soot_impermeabilization := 0.6
@export_range(0.0, 1.0) var soot_vitrified_sealing := 0.95
## Escurecimento: aquecimento diurno máximo (°C, ×luz) e retenção noturna (°C) com superfície 100% escura.
@export var soot_dark_day_heating_c := 2.5
@export var soot_dark_night_warming_c := 0.8
## Turbidez: redução máxima da luz pela neblina de fuligem no ar.
@export_range(0.0, 1.0) var soot_haze_light_reduction := 0.6
## Elementos: fogo aquece (°C) e resseca (evaporação +); gelo esfria (°C) e forma crosta que reduz a evaporação;
## putrefação remove oxigênio da água e acelera a decomposição.
@export var soot_fire_heating_c := 3.0
@export var soot_fire_evaporation_gain := 0.5
@export var soot_ice_cooling_c := 3.0
@export var soot_ice_evaporation_reduction := 0.7
@export var soot_putrefaction_oxygen_loss := 0.8
@export var soot_putrefaction_decay_gain := 2.0
@export_group("Resumos anuais")
## Lado da grade de regiões (8 → 64 regiões) e intervalo de amostragem (horas).
@export_range(1, 32) var summary_grid := 8
@export_range(1, 24) var summary_sample_hours := 6
## Lâmina (mm) que define célula alagada; fração mínima de células alagadas para a região contar como em cheia.
@export var summary_flood_depth_mm := 100.0
@export_range(0.0, 1.0) var summary_flood_region_fraction := 0.25
## Seca: umidade do solo abaixo desta fração da capacidade, sem lâmina d'água (< 1 mm), na média da região.
@export_range(0.0, 1.0) var summary_drought_soil_fraction := 0.25
