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

## v3 — Fuligem Mística: auditoria e otimização (prioridade 2)

**Ambiente de execução:** Godot 4.7.2 headless (`--headless`), Linux, Intel Xeon 2,3 GHz com 2 núcleos, GDScript, grade 96×96, Várzea do Sol Manchado, semente 1. Reproduza com `godot --headless -s benchmarks/benchmark_fuligem.gd` (opcional: `-- --falhar-acima=<ms>` sai com código 1 se o cenário padrão passar do limite) e compare a física com `benchmarks/impressao_fuligem.gd`.

**Metodologia.** 60 dias simulados de aquecimento (a pluma já se espalhou) e 30 dias medidos; o tempo é o de parede por hora simulada, somando todos os sistemas (`total`) e, à parte, as fases da Fuligem (`Soot.profile_us`: frações da água, ar, local, água, efeitos). Duas fontes (industrial em 30,30 e recorrente em 60,40) com a mistura de elementos do cenário. Nenhum outro processo rodando; mesmo assim **esta máquina varia ~10–15% entre execuções** (o ambiente sem fonte mediu 7,4 a 8,5 ms/h em momentos diferentes), por isso a comparação justa é a razão com o "sem fonte" da mesma execução.

### Achado da auditoria: o resultado dependia do intervalo de atualização

O benchmark do PR #13 (18,2 ms/h a 3 h) **comparava físicas diferentes**: o passo maior mudava o resultado. Medido com a mesma fonte, 30 dias: células afetadas 776 / 481 / 306 e saída pelo vento 18,1 / 1,8 / 0,8 kg para 1 / 3 / 6 h. Causas corrigidas (ver `docs/FULIGEM.md`): teto de advecção por passo; sedimentação em célula seca com `min(dt, 1)`; fluxos d'água acumulados aplicados de uma vez; turbulência contada duas vezes. Depois da correção, relativo ao passo de 1 h (2 fontes, 60 dias):

| Intervalo | ar | solo | água | sedimento | removido | células > 0,5 |
|---|---|---|---|---|---|---|
| 3 h, antes da correção | −2% | +8% | **−63%** | **−47%** | −11% | −3% |
| 3 h, depois | −2% | −1% | +5% | +14% | −10% | +5% |
| 6 h, antes | −4% | +11% | **−77%** | **−64%** | −14% | −3% |
| 6 h, depois | −4% | −1% | +10% | +17% | −12% | +6% |
| 12 h, depois | −9% | −2% | +24% | +30% | −13% | +9% |

Um teste de regressão (`test_interval_invariance` em `tests/soot_tests.gd`) falha com o código antigo (3 falhas) e passa com o corrigido.

### Custo (ms por hora simulada; "Fuligem" = soma das fases)

| Cenário | Antes da correção (PR #13) | Corrigido, antes de otimizar | **Otimizado (atual)** |
|---|---|---|---|
| Sem fonte (fuligem dormente) | 7,36 | 7,46 | **8,51** (máquina mais lenta nesta execução) |
| 1 fonte, 1 elemento, 3 h | – | – | **12,52** (Fuligem 3,62) |
| 4 elementos, 1 h | 36,12 (26,9) | 31,77 (23,6) | **30,79 (22,3)** |
| **4 elementos, 3 h (padrão)** | 15,61 (7,7) | 20,15 (11,3) | **18,65 (10,3)** |
| 4 elementos, 6 h | 11,04 (3,2) | 15,57 (7,1) | **14,84 (6,9)** |
| 1 elemento, 3 h | 11,82 (3,9) | 12,60 (4,5) | **12,34 (4,3)** |
| 4 elementos, 3 h, com resumos anuais | 18,04 (8,7) | 18,90 (10,3) | **18,74 (10,2)** |

A correção da física **aumentou** o custo (o ar passou a fazer subpassos de 1 h e a água também); a otimização recuperou ~8% em valor absoluto e ~20% em relação ao ambiente da mesma execução (Fuligem/ambiente: 1,51× → 1,21×).

Custo por fase do cenário padrão (4 elementos, 3 h), ms/h — antes de otimizar → atual: frações da água 1,12 → 1,02; ar 4,15 → 2,84; local (deposição, ressuspensão, lixiviação, sedimentação, degradação) 4,10 → 3,87; transporte na água 0,52 → 1,51 (agora em subpassos); efeitos 1,38 → 1,10.

### Otimizações feitas (GDScript, sem mudar o resultado)

Miolo do transporte do ar sem testes de borda (bordas tratadas à parte); constantes e arrays locais no laço de efeitos (ler propriedade de `Resource` por célula era o item mais caro ali); acumuladores condicionais por papel do elemento; pré-passo da água sem testes de borda. Verificação: a impressão digital determinística (`results/benchmark/fuligem_impressao_referencia.txt`, 5 marcos até 240 dias, 4 elementos, 6 reservatórios, ledger, índices, efeitos) sai igual, exceto diferenças de ~1e-2 g em massas de 10⁵ g (ordem de soma em float32). Testes antes e depois: 0 falhas em `tests/soot_tests.gd`.

### Gargalos remanescentes e por que a meta de 8 ms/h não é atingida

1. **A meta já está consumida pelo ambiente sozinho** (7,4 a 8,5 ms/h sem fonte): com a Fuligem dormente ela é atendida no limite, mas qualquer fonte espalhada soma 3,6 ms/h (1 elemento, 1 fonte) a 10 ms/h (4 elementos). Para caber em 8 ms/h totais a Fuligem teria de custar ≲ 0,5 ms/h, cerca de 20× menos.
2. O custo é de operações por célula em GDScript (~15 ns por operação de array): cada elemento faz passes completos de ar (3 subpassos), local, água e efeitos, e o pré-passo da água varre o mapa inteiro. Otimizações restantes possíveis em GDScript dão ganhos menores: fundir os elementos num laço só (exige mudar o layout de `soot_*` em `WorldState`, com impacto em testes, resumos e camadas), lista de células ativas (poupa ~40 ns por célula vazia, ≈ 1,5 ms/h) e subpassos adaptativos do ar em vento fraco (mudam o esquema numérico).
3. **Não foi migrado nada para C++/GDExtension** (fora do escopo). É o caminho previsto em `docs/DECISOES.md` se a meta for mandatória: `_local`, `_transport_air`, `_transport_water` e `_effects` concentram ~85% do custo.
4. **Decisão do autor (não tomada aqui):** o intervalo padrão de 3 h custa +14% de sedimento/+5% de água em relação ao passo de 1 h; 6 h custa −4 ms/h a mais de economia com +10%/+17%. Também é preciso decidir se a meta de 8 ms/h vale para o ambiente com fuligem ativa ou só para o ambiente base.

### Limitações deste benchmark

Uma máquina de 2 núcleos com ruído de 10–15% entre execuções; uma semente; 30 dias medidos na estação chuvosa (o custo da fuligem varia com a extensão da pluma e com a área alagada); cenário com 2 fontes fixas; os ms/h incluem ~0,5 ms/h de sobrecarga na Hidrologia (gravação de fluxos) e no acúmulo de chuva; o benchmark apenas imprime (o limite só é aplicado com `--falhar-acima`), não roda na CI. Tempos absolutos não transferem para outra máquina; compare razões.

Dados brutos: `results/benchmark/fuligem_v1b_antes_da_correcao.txt`, `fuligem_v2_base_corrigida.txt`, `fuligem_v3_otimizada.txt`; impressões digitais em `fuligem_impressao_*.txt`.
