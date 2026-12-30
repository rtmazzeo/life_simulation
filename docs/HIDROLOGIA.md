# Hidrologia da Várzea: rio, cheia e escoamento lateral

Etapa 1 do roteiro (desempenho + rios e cheia). Segue as recomendações de
`ESTUDO_MAYASIM_IMPLEMENTACAO.md`: balanço de massa explícito, depressões que armazenam
(não são preenchidas), rio com entrada, armazenamento e saída, e testes por cenário.

## O que mudou

**Terreno** (`terrain/generator.gd`, com `river_enabled = true`): em vez de ruído fractal,
a Várzea tem um vale coerente. Um **canal principal** de 1 célula entra pela borda norte e sai
pela sul, 4-conectado e com leito sempre descendo. Em volta: **várzea** (planície inundável
com diques naturais), **terra firme** nos terraços, **corixos** (canais laterais que saem do rio e
voltam a ele, com leito acima do canal), **lagoas** (depressões fechadas) e **capões**
(elevações que não alagam). Cada célula tem uma `Landform`, e o solo segue a forma
(canal arenoso, lagoas e corixos argilosos, capões francos/arenosos).
Biomas sem `river_enabled` continuam com o relevo fractal anterior.

**Hidrologia** (`hydrology/hydrology.gd`), a cada hora, nesta ordem:
1. **Vertical:** chuva + água superficial infiltram (agora a água parada também recarrega o solo),
   evaporam, percolam e recarregam o lençol.
2. **Rio:** a vazão (estiagem + pulso gaussiano de cheia, pico em ~abril) entra na célula 0 do
   canal. O canal retém um nível dado pela curva-chave (profundidade ∝ vazão^0,7) e passa o
   excedente rio abaixo; o que passa da última célula sai do mapa.
3. **Lateral:** vizinhos trocam água pela diferença de nível (fundo + lâmina). É assim que o rio
   transborda, enche corixos e lagoas e depois recebe a água de volta quando o nível cai. A água
   que chega à borda sul fora do canal sai por `edge_drainage_fraction_hour`.

**Por que não D8 estático:** uma rede de drenagem de uma direção por célula não consegue
representar o transbordamento do rio nem o retorno da água (fluxo bidirecional). O estudo
permite um sistema próprio e conservativo; D8 continua uma opção para o motor de tempo longo.

## Balanço de massa

`WorldState` registra, em mm médios por célula: `total_rainfall_mm`, `total_river_in_mm`
(entradas) e `total_evaporation_mm`, `total_river_out_mm`, `total_runoff_out_mm` (saídas).
Identidade testada: `armazenado_final = inicial + chuva + rio_entrada − evaporação − rio_saída − borda`.
Erro medido: ~0,005 mm em 690.000 mm de fluxo (arredondamento float32), tolerância do teste 0,01%.

A varredura lateral é em loco (não aplica os fluxos depois de calculá-los) e alterna a direção
a cada hora para não privilegiar um sentido. Conserva massa exatamente, mas o resultado
depende da ordem de varredura; é determinístico.

## Resultados (Várzea 96×96, semente 1)

- Área com mais de 50 mm de água: ~5–7% na seca (canal + lagoas + corixos), 55–58% no pico da cheia
  (março–maio), voltando a ~7% em julho. O pulso se repete entre anos (57% e 58%).
- Capões ficam como ilhas durante a cheia.
- **Desempenho:** custo total estável em **~8,5 ms/h** o ano todo (antes: 38 ms/h). Por sistema:
  luz 0,45, temperatura 0,8, hidrologia ~7,2 (vertical ~4 + lateral ~3,6). A meta era 8 ms/h;
  falta ~6%. Opções: pular linhas secas na varredura lateral ou, se necessário, GDExtension.

## Parâmetros novos (`BiomeConfig`)

Grupo "Rio e várzea": vazão de estiagem (8 m³/s) e de pico (60 m³/s), momento e largura do pulso,
profundidade do canal na estiagem, expoente da curva-chave, profundidade do leito, largura da
várzea, queda da várzea, quantidades de corixos/lagoas/capões. Grupo "Escoamento superficial":
coeficiente de troca (≤ 0,25) e drenagem pela borda sul. Os valores são **numéricos de partida,
não calibrados**: a cheia hoje cobre quase toda a várzea e deve ser calibrada com o clima.

## Limites conhecidos

- A vazão do rio é uma curva fixa; não responde à chuva da região (virá com o clima).
- Sem fluxo lateral subterrâneo; infiltração da água parada usa as taxas por solo existentes.
- Leito do canal com 1 célula (30 m); velocidade do rio não é modelada, o canal passa o
  excedente na mesma hora.
- Mapas com `river_enabled = false` também ganham escoamento lateral e drenagem pela borda sul.

## Testes

`tests/hydrology_tests.gd` cobre: conversão mm↔m³, declive simples, convergência, depressão
fechada, extravasamento, canal e borda de saída, conservação na Várzea, pulso de cheia
(resposta, duração, repetibilidade, recuo), estabilidade, determinismo, estrutura do terreno.
