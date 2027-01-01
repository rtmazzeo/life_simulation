# Resumos ambientais anuais por região

`EnvironmentSummary` (`summary/environment_summary.gd`) observa o motor horário e, a cada ano, devolve uma
linha por região (grade `summary_grid`², padrão 8×8 = 64). Não altera a simulação. Testes: `tests/summary_tests.gd`.

```gdscript
var summary := EnvironmentSummary.new(sim.world, sim.biome)
var years: Array = summary.run_years(sim, 50)      # ou record() a cada hora + close_year()
print(EnvironmentSummary.to_csv(years))
```

| Campo | Significado |
|---|---|
| `temp_mean_c`, `temp_min_c`, `temp_max_c` | média e extremos das amostras (a cada 6 h) |
| `rain_mm` | chuva do ano na região (somada hora a hora; fecha com a Hidrologia) |
| `flood_days` | dias com ≥ 25% das células não-canal acima de 100 mm de lâmina |
| `flooded_area_fraction` | fração média alagada |
| `flood_depth_mean_mm`, `flood_depth_max_mm` | profundidade nas células alagadas |
| `drought_days` | dias com solo < 25% da capacidade e sem lâmina d'água (média da região) |
| `soil_moisture_mean`, `soil_moisture_min` | fração da capacidade |
| `soot_air/soil/water/total_mean` | índices médios (0–100) |
| `soot_vitrified_mean` | índice vitrificado médio |
| `soot_exposure` | exposição média do ano (índice médio de ar + solo + água, por hora) |
| `soot_peak_index`, `burn_zone_fraction` | pior célula e fração em Zona de Queima ao fim do ano |

Limitações: extremos de temperatura e durações de cheia/seca têm resolução de `summary_sample_hours` (6 h); o limiar de cheia (100 mm) e de seca (25%) são parâmetros de partida. O resumo atual não registra todas as estatísticas necessárias para reconstruir sequências horárias; por isso, antes da integração, é preciso auditar se os agregados preservam os extremos e as dependências relevantes para sobrevivência, reprodução e patógenos. **A biblioteca de cerca de 50 anos-modelo ainda não foi construída nem validada, e o acoplamento ao motor de tempo longo ainda não existe.**
Custo medido neste benchmark: cerca de +0,9 ms/h quando combinado com a Fuligem (ver `docs/BENCHMARK.md`).
