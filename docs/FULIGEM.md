# Fuligem Mística no motor horário

Sistema `Soot` (`soot/soot.gd`), fontes em `soot/soot_source.gd`, parâmetros em `BiomeConfig` (grupos "Fuligem: …").
Testes: `tests/soot_tests.gd` (cenários A–F do adendo). Benchmark: `benchmarks/benchmark_fuligem.gd`.

## Os seis reservatórios oficiais

Por decisão explícita do autor após o merge do PR #13, a decomposição abaixo fica oficializada como arquitetura do projeto. O adendo original não enumerava formalmente os seis compartimentos; esta interpretação foi aprovada e deixa de ser uma questão em aberto:

| # | Reservatório | O que guarda |
|---|---|---|
| 1 | **Ar** | fuligem suspensa; transportada pelo vento |
| 2 | **Solo** | deposição seca, lama, crosta (superfície) |
| 3 | **Água** | fuligem em suspensão/dissolvida na lâmina d'água; viaja com o escoamento e o rio |
| 4 | **Sedimento** | leito de rios, corixos e lagoas; **memória ambiental** |
| 5 | **Vitrificado** | crosta permanente; sumidouro irreversível |
| 6 | **Removido** | ledger cumulativo do que saiu do sistema: vento na borda, rio, escoamento da borda sul e degradação natural |

Cada reservatório guarda **massa em gramas por célula e por elemento** (`fogo`, `gelo`, `eletricidade`,
`putrefacao`; lista configurável em `soot_elements`). Densidade = massa / área da célula.

## Balanço de massa

`emitida = ar + solo + água + sedimento + vitrificado + removida`, por elemento e no total.
`Soot.balance_error_g(world)` devolve o resíduo; os testes exigem erro relativo < 0,05% (medido ≈ 1e-5%,
só arredondamento float32). O ledger do reservatório 6 fica em `WorldState` (`soot_out_wind_g`,
`soot_out_river_g`, `soot_out_runoff_g`, `soot_degraded_g`). Massa abaixo de 0,05 g por célula é
contada como degradada (mantém a pluma esparsa e o custo baixo; ≈ 1e-4 do índice).
Fontes com pureza < 1 emitem só `pureza × taxa` (o resto é inerte e não entra no balanço).

## Índice 0–100 e estágios

Índice = 100 × (massa da célula / área) / `soot_reference_g_m2` (50 g/m²), limitado a 100, por reservatório e total.
Estágios (limites configuráveis): Traço ≤ 15, Acumulado ≤ 45, Saturado ≤ 80, Zona de Queima > 80.
A **Zona de Queima é persistente** (`soot_burn_zone`): entra acima de 80 e só sai abaixo de `soot_burn_zone_exit_index` (50).
Memória por célula: exposição acumulada (índice·hora), pico, horas em Zona de Queima.

## Processos (ordem do passo)

1. **Emissão** (pontual, recorrente, industrial; liga/desliga; início/fim; limite total; raio gaussiano; mistura de elementos) → ar.
2. **Ar:** advecção pelo vento (fração por m/s, com barreira do relevo `exp(-k·subida)`), difusão aos 4 vizinhos, saída pela borda. Roda em **subpassos de no máximo 1 h** (o teto por passo freava a pluma quando o intervalo era maior).
3. **Deposição seca** (maior em capões e baixadas, menor com vento forte) e **chuva negra** (`1 − exp(−k·mm)`): o ar cai no solo ou, se a célula está alagada, na água.
4. **Ressuspensão:** vento acima de 5 m/s em solo seco; tempestade (chuva local > limite); a eletricidade levanta mais (ganho por elemento); `Soot.shock()` para tremores/eventos mágicos.
5. **Lixiviação** solo → água (célula alagada) e arraste da chuva.
6. **Água:** transporte com os **fluxos reais da Hidrologia** (leste, sul, rio, borda; fração por hora = fluxo médio por hora / (lâmina + saídas)), em subpassos horários; no rio, cascata como a água. Cheia redistribui; o escoamento leva à baixada.
7. **Sedimentação** (mais forte quando a água seca), **ressuspensão do sedimento** pela correnteza, **exposição** do sedimento em célula seca (vira solo/crosta).
8. **Vitrificação:** índice do solo ≥ 80 **e** densidade de fogo no solo ≥ 30 g/m² (calor arcano) — densidade sozinha não basta (teste F). Taxa lenta; irreversível.
9. **Degradação** natural muito lenta (1e-6/h; putrefação 5e-6/h).

Os fluxos d'água, a chuva e o vento são acumulados entre atualizações (`soot_update_hours`, padrão 3 h); ar e água são transportados em subpassos de 1 h e as taxas locais escalam com o intervalo. **O resultado deve ser quase independente do intervalo** (teste `test_interval_invariance`; medido em `docs/BENCHMARK.md`): a 3 h o desvio em relação ao passo de 1 h é de até ~14% no sedimento e ≤ 5% no ar, solo e extensão. A versão do PR #13 não tinha essa propriedade (o passo de 3 h espalhava 40% menos).

## Efeitos nos outros sistemas (todos configuráveis)

- **Hidrologia:** infiltração × `soot_infiltration_factor` (impermeabiliza até 60%; vitrificado veda 95%); evaporação × `soot_evaporation_factor` (fogo resseca, gelo forma crosta).
- **Temperatura:** superfície escura aquece de dia (até 2,5 °C × luz) e retém calor à noite; fogo aquece, gelo esfria (`soot_temp_offset_c`).
- **Sol:** neblina de fuligem no ar reduz a luz (`soot_haze`, até 60%).
- **Água (dados para organismos futuros):** `water_oxygen` (putrefação remove oxigênio) e `organic_decay_factor`.
- Nenhum organismo é afetado nesta fase; a exposição regional é só dado (`EnvironmentSummary`).

## Visualização

Camadas: ar, solo, água, total (Zona de Queima clareada), exposição acumulada, vitrificado — escala única
limpo → traço → acumulado → saturado → queima. O botão "Fonte de fuligem (teste)" liga uma fonte na tela principal.

## Limites e pontos em aberto

- **Parâmetros são valores de partida, sem calibração** (não há dados reais). Testes verificam direção e conservação, não quantidade.
- A escolha e o significado dos seis reservatórios estão oficialmente aprovados: ar, solo, água, sedimento, vitrificado e removido. O reservatório removido é contabilidade de saída, não um compartimento físico ativo no mapa.
- A advecção é um transporte efetivo (fração por m/s por hora), não uma integração física do vento a 30 m/célula.
- A água leva fuligem proporcionalmente aos fluxos da hora; não há concentração explícita nem diluição pelo rio (simplificação).
- **Desempenho:** ver `docs/BENCHMARK.md`. Com a Fuligem espalhada o custo total fica em ~15–19 ms/h (4 elementos) e 12 ms/h (1 fonte, 1 elemento), acima da meta de 8 ms/h; sem fonte ativa o custo adicional é zero.
