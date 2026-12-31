# Clima da Várzea: tempo, eventos e integração com a hidrologia

Etapa 2 do roteiro. O clima é um sistema (`climate/climate.gd`) que roda **antes** de luz,
temperatura e hidrologia, e escreve o estado do tempo em `WorldState`. Os outros sistemas só
leem esses campos. Ordem de cada hora: **Clima → Luz → Temperatura → Hidrologia**.

## O que o clima produz

| Campo (`WorldState`) | Quem usa |
|---|---|
| `rainfall_mm_hour` (por célula) | Hidrologia (infiltração, escoamento, balanço) |
| `river_discharge_m3s` | Hidrologia (entrada do rio) |
| `cloud_cover` | Luz (reduz até 65% da insolação) |
| `temp_anomaly_c` | Temperatura (frentes, ondas de calor) |
| `vapor_pressure_kpa`, `wind_x/y` | Hidrologia (déficit de vapor e vento na evaporação); vento ficará disponível para a fuligem |
| `weather_text`, `regional_rain_mm_hour` | Interface e relatórios |

## Chuva por eventos, calibrada

A chuva mensal vem dos pesos de `monthly_rainfall_weights` e de `annual_rainfall_mm`. Ela é entregue por
eventos sorteados (semente fixa → mesmo clima), e a taxa de eventos é **calibrada** para a média
anual bater com a meta: chuva média de 30 anos em 1337 mm (meta 1400 ±10%).

- **Pancada convectiva:** 1–6 h, forte (mediana 10 mm/h), irregular no mapa, mais à tarde.
- **Chuva frontal:** 10–40 h, fraca e quase uniforme. Na estação seca a fração maior da chuva é frontal.
- **Anomalia anual:** cada ano sorteia um fator de chuva (variação relativa de 18%, `rain_interannual_variability`).
  O resultado são anos de 850 a 1900 mm.

## Eventos climáticos

| Evento | Frequência (30 anos) | Efeito |
|---|---|---|
| **Friagem** (frente fria, mai–set) | ~4/ano | −5 a −10 °C por 2–4 dias, vento vira para o sul, chuva frontal |
| **Frente na estação chuvosa** | ~25/ano | −2,5 °C por ~1–2 dias |
| **Onda de calor** (ago–nov) | ~1,3/ano | +4 °C por 3–6 dias, ar seco, céu limpo |
| **Veranico** (nov–mar) | ~0,8/ano | 7–20 dias com 12% da chuva, céu limpo, +1,5 °C |

## Variação espacial

- **Temperatura:** altitude (gradiente), luz por declive e orientação, **ar frio acumulado na baixada à noite**
  (até 1,5 °C), **resfriamento de células alagadas de dia** (até 1,2 °C). O alagamento da hidrologia
  realimenta a temperatura.
- **Chuva:** padrão espacial periódico por evento (pancadas cobrem o mapa de forma irregular, CV ≈ 0,4; frentes, CV ≈ 0,1),
  mais **efeito orográfico** (± 25% conforme o vento sopra morro acima ou abaixo).
- **Umidade relativa por célula:** pressão de vapor regional dividida pela saturação da temperatura da célula
  (camada "Umidade relativa").

## Rio acoplado à chuva da bacia

A vazão não é mais uma curva fixa. O rio integra a chuva da bacia (muito maior que o mapa) com uma média
móvel exponencial de `river_basin_response_days` (40 dias), escalada para que um ano médio dê vazão entre
`river_base_discharge_m3s` (8) e `river_flood_peak_m3s` (60). Consequências:

- a cheia **atrasa** em relação à chuva e dura vários meses (alagamento de dezembro a junho num ano médio);
- **anos secos têm cheias menores** (correlação chuva anual × pico = 0,94 em 30 anos);
- sem chuva, o rio fica na vazão de estiagem.

`river_flood_peak_year_fraction` e `river_flood_width_year_fraction` só valem quando não há `Climate`
(testes isolados da hidrologia).

## Calibração e números de partida

Valores de partida, **não validados com dados reais**: a calibração é interna (médias de chuva e
temperatura, frequência de eventos). Medidos em 3 anos, 24×24, semente 3:

- temperatura média anual 25,9 °C (meta 26) graças a `temperature_weather_offset_c = 1,5`, que
  compensa o resfriamento médio de nuvens, frentes, ar frio e água; mês mais quente 28,8 °C, mais frio 23,3 °C;
- umidade relativa regional: 65% na seca, 91% na estação chuvosa;
- evaporação maior no ar seco (34 contra 21 mm/mês).

A evaporação agora segue o **déficit de pressão de vapor** (temperatura da célula e umidade do ar)
e o vento, em vez de só a temperatura. `evaporation_temperature_factor` foi removido do bioma.

## Limites conhecidos

- Chuva, nuvens, vento e umidade são **regionais**; só a chuva varia no espaço. O mapa tem 2,9 km, menor que uma célula de tempestade típica.
- Pancadas não se deslocam durante o evento (na escala horária o movimento seria só ruído).
- Veranicos podem ocorrer em sequência em algumas sementes (acontece na semente 1).
- O vento ainda não tem efeito sobre a temperatura; servirá ao transporte da fuligem.
- A cheia começa antes e dura mais que no modelo anterior (pulso mais largo); a calibração fina contra dados reais fica para depois.

## Testes

`tests/climate_tests.gd`: calibração de chuva (30 anos), sazonalidade, frequência de eventos, correlação
chuva × cheia, determinismo, padrão espacial, chuva zero, nuvens × luz, ano integrado (temperatura,
friagem, umidade, vento, evaporação, balanço de massa com a chuva do clima), ar frio na baixada,
resfriamento por água, custo.
