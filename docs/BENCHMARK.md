# Benchmark de referência do motor ambiental

Referência para comparar versões futuras. Atualizado após o PR #13 (Fuligem Mística e resumos anuais). Reproduza com:

```bash
godot --headless --path . -s benchmarks/benchmark_ambiente.gd -- 2 1 2 3   # 2 anos, sementes 1, 2 e 3
```

Saída completa (por mês, por semente) em `results/benchmark/`. Grade 96×96 (cada célula 30 m),
Várzea do Sol Manchado, passo de 1 hora, Godot 4.7.2, CPU Xeon 2,1 GHz (2 núcleos).

| Arquivo | Versão | Código |
|---|---|---|
| `ambiente_v1_hidrologia.txt` | **v1**: hidrologia com rio e cheia (PR #10 e #11) | `main` antes do clima |
| `ambiente_v2_clima.txt` | **v2**: clima integrado (PR #12) | `feature/clima` |

## Desempenho

Meta (DECISOES.md): **8 ms por hora simulada** em 96×96.

| | Clima | Luz | Temperatura | Hidrologia | **Total** | por ano simulado |
|---|---|---|---|---|---|---|
| v1, semente 1, máquina livre, 1 ano | – | 0,35 | 0,62 | 6,49 | **7,47 ms/h** | ≈ 65 s |
| v2, sementes 1–3, máquina livre, 2 anos | 0,22–0,27 | 0,37–0,38 | 0,95–0,96 | 6,18–6,28 | **7,73–7,90 ms/h** | ≈ 67–68 s |

- O clima custa ~0,26 ms/h a mais (+3,5%) e o motor completo fica **dentro da meta**.
- 50 anos de ano-modelo no motor horário: ≈ 50 × 8640 h × 7,8 ms ≈ **56 min** (a meta era ~1 h).
- O custo é estável ao longo do ano (cheia ou seca); o escoamento lateral é o maior item (~3 ms/h de varredura).
- Criação do mundo (terreno + preparo dos sistemas): ~77 ms.
- A v1 foi medida também em paralelo com a v2 (8,6–9,4 ms/h, com duas execuções disputando a memória);
  esses valores estão no arquivo e **não** servem de comparação. O número para comparar é o da linha acima.
- Esses tempos valem para esta máquina; em CI ou em outro computador, compare sempre as razões entre versões.

## Resultados físicos (96×96, 2 anos)

| | v1 (hidrologia) | v2 (clima) |
|---|---|---|
| Área com mais de 50 mm de água, mínimo (seca) | 4,8–4,9% | 5,7–7,6% |
| Área com mais de 50 mm de água, máximo (cheia) | 56,6–57,8% | 63,4–65,2% |
| Chuva em 2 anos (meta 2800 mm) | 2548–2563 mm (igual nas 3 sementes) | 2604 / 3621 / 3570 mm (varia por semente) |
| Evaporação em 2 anos | ≈ 1116 mm | 703–732 mm |
| Vazão do rio | curva fixa, pico de ~57 m³/s em abril | 8 a ~75 m³/s, responde à chuva |
| Erro de balanço de massa ao fim de 2 anos | −0,26 mm | −0,18 mm (sobre ~10⁵ mm de fluxo, só arredondamento float32) |

Leituras:

- **v1:** o ano é igual todos os anos (a chuva era determinística): cheia em março–maio, mesma altura.
- **v2:** os anos diferem. Na semente 1 o primeiro ano é seco (fevereiro e julho sem chuva por veranico; vazão de 8 a 41 m³/s e no máximo 27% do mapa alagado, em janeiro) e o segundo é úmido (pico de 74 m³/s, 65% alagado, de fevereiro a junho).
- A cheia da v2 é mais larga: começa mais cedo e dura 4–5 meses, por seguir a chuva da bacia com atraso de 40 dias.
- **Evaporação caiu ~35%** em relação à v1, porque agora depende do déficit de vapor do ar (mais úmido que a
  curva anterior). `evaporation_reference_vpd_kpa` permite recalibrar, mas ainda **não há dado real** para decidir qual valor é o certo.
- Temperatura média anual simulada ≈ 26 °C (meta 26); extremos mensais de ~22,8 a ~27,7 °C na amostragem de fim de mês, com quedas por frente fria (18,5 °C no dia amostrado de um friagem).

## Como interpretar

- Os números **não são resultados científicos**: o clima e a hidrologia usam valores de partida (ver `docs/CLIMA.md`
  e `docs/HIDROLOGIA.md`). O benchmark mede custo e coerência, não realismo.
- Use-o antes e depois de mudar um sistema (fuligem elementar, resumos anuais): o custo por hora e o erro de balanço devem ficar estáveis.

## v3 — Fuligem Mística e resumos anuais (PR #13)

`benchmarks/benchmark_fuligem.gd`, 96×96, Várzea, semente 1, fuligem já espalhada (60 dias de aquecimento, 30 dias medidos). Dados brutos em `results/benchmark/fuligem_v1.txt`.

| Cenário | ms/h total | ms/h da Fuligem |
|---|---|---|
| Sem fonte (fuligem dormente) | 9,0 | 0 |
| 4 elementos, atualização a cada 1 h | 37,6 | 28,0 |
| **4 elementos, a cada 3 h (padrão)** | **18,2** | **9,0** |
| 4 elementos, a cada 6 h | 13,3 | 3,8 |
| 1 elemento (fogo), a cada 3 h | 14,0 | 4,6 |
| 4 elementos, 3 h, com resumos anuais | 19,2 | 9,2 (resumos ≈ +0,9) |

Balanço de massa: erro ≤ 1,3 g em ~10⁷ g emitidos (10⁻⁵ %).

**A meta de 8 ms/h não é atingida com Fuligem espalhada** (18,2 ms/h ≈ 2,3×). Sem fonte ativa, o custo adicional é zero; com atualização a cada 6 h, o total cai para 13,3 ms/h, ainda acima da meta. O custo dos resumos anuais também deve ser contabilizado. Otimizações já feitas: poda de massa < 0,05 g, plumas esparsas, laços sem chamadas de função e atualização a cada 3 h com acúmulo de chuva/vento/fluxos. Antes de portar `_local`, `_transport_air` e `_effects` para C++/GDExtension, medir perfis atualizados e tentar otimizações seguras em GDScript. O benchmark ainda apenas imprime resultados (não falha acima do limite), portanto a meta não é aplicada automaticamente.
