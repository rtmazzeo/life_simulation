# Calibração dos patógenos (protótipo)

> **Protótipo.** Os patógenos vivem no motor de tempo longo (`longtime/`), que ainda usa regiões inventadas e clima de teste. Só o **módulo** vale. Os números abaixo servem para provar que ele funciona e devem ser recalibrados quando o motor passar a usar a Várzea.

## Os três patógenos

São fictícios, transmitidos inicialmente por mosquito, e afetam **só criaturas** (as plantas não são infectadas).

| Patógeno | Sistema | Efeito nos hospedeiros infectados |
|---|---|---|
| Sufoco Cinzento | respiratório | menos crescimento da população e mortalidade |
| Rigor Vítreo | locomotor | mais predação sobre os infectados, menos crescimento e alguma mortalidade |
| Febre Muda | nervoso | menos crescimento e a maior mortalidade |

O mosquito tolera o patógeno (efeito de 10%). O índice de ameaça a humano foi **removido** dos patógenos, conforme a decisão de que só as criaturas ameaçam humanos.

## Como o módulo funciona

- Cada patógeno tem uma linhagem global com características que mutam: virulência, eficiência pelo vetor, transmissão direta e afinidade por cada espécie.
- Por região e espécie há a fração de infectados, a de imunes e a resistência herdada dos hospedeiros.
- A mutação é mais frequente com mais infecção e com mais fuligem nas regiões infectadas.
- Uma mutação só é aceita se melhorar em pelo menos 0,3% uma medida de persistência do patógeno (aptidão) calculada sobre as populações do momento.
- Pode haver reemergência rara (1 chance em 5.000 por ano) depois de uma erradicação, e ela é registrada.

## O que a calibração encontrou

No teste inicial, os três patógenos eram erradicados antes do ano 2.500. Corrigi quatro defeitos de modelagem, e não apenas ajustei números:

1. **Transmissão inicial baixa demais.** O patógeno não decolava (R abaixo de 1 na maior parte do mapa).
2. **Aptidão e dinâmica divergentes.** A evolução favorecia virulência cada vez maior, mas a infecção simulada não dava ganho de transmissão por virulência, só penalidade. Agora a carga no hospedeiro aumenta a transmissão para o mosquito nos dois cálculos. Com isso a virulência converge para o ótimo previsto pela teoria (igual à taxa de recuperação).
3. **Falta de custo.** A eficiência pelo vetor e a transmissão direta subiam sem parar até os limites do modelo. Entraram um custo para o mosquito infectado (ele sobrevive menos com mais carga), uma troca entre contato direto e competência no vetor e uma aptidão que satura. Exige-se também melhora mínima para aceitar uma mutação, o que acabou com a deriva.
4. **Patógenos idênticos.** Todos convergiam para os mesmos valores. Cada um ganhou um tempo de recuperação próprio (respiratório 1,2 por ano, locomotor 0,6 e nervoso 0,8), o que dá a cada um uma virulência ótima diferente.

Depois disso, a prevalência estava acima de 30% e a imunidade passou a durar mais (perda de 0,15 por ano, antes 0,3).

## Critério e resultado

**Critério** (`docs/DECISOES.md`): o patógeno se mantém endêmico numa semente se não for erradicado antes do ano 50.500 e se, em pelo menos 80% das amostras (a cada 100 anos, de 1.500 a 50.500), a prevalência média nos hospedeiros competentes (afinidade de 0,3 ou mais, sem o mosquito) ficar entre 2% e 30%. Deve valer em 2 de 3 sementes.

**Resultado:** passou em **3 de 3 sementes, nos 3 patógenos**, sem nenhuma erradicação e com 100% das amostras na faixa.

Valores no ano 50.000 (prevalência nos hospedeiros, prevalência no mosquito, virulência, eficiência pelo vetor e transmissão direta):

| Semente | Patógeno | Hospedeiros | Mosquito | Virulência | Eficiência | Direta |
|---|---|---|---|---|---|---|
| 1 | Sufoco Cinzento | 12% | 41% | 0,91 | 2,72 | 0,19 |
| 1 | Rigor Vítreo | 22% | 54% | 0,41 | 2,79 | 0,22 |
| 1 | Febre Muda | 19% | 75% | 0,64 | 2,28 | 0,00 |
| 2 | Sufoco Cinzento | 10% | 32% | 0,86 | 3,66 | 0,80 |
| 2 | Rigor Vítreo | 19% | 43% | 0,43 | 3,23 | 0,57 |
| 2 | Febre Muda | 17% | 53% | 0,55 | 3,79 | 0,79 |
| 3 | Sufoco Cinzento | 10% | 26% | 0,94 | 2,78 | 0,18 |
| 3 | Rigor Vítreo | 20% | 55% | 0,42 | 2,56 | 0,18 |
| 3 | Febre Muda | 15% | 42% | 0,73 | 2,31 | 0,09 |

Os registros completos estão em `results/patogenos/`.

## Limites

- Todos os parâmetros foram inventados para o modelo. Não são medidas biológicas.
- Na semente 2 a eficiência pelo vetor chegou perto do limite do modelo (4,0), junto com mais transmissão direta. Mostra que a evolução varia entre sementes e que essa região do espaço de parâmetros é plana.
- Os patógenos passaram a infectar sobretudo a criatura de 4 patas, o roedor e a lacraia, que são os hospedeiros mais abundantes ou mais expostos ao mosquito.
- Nenhum patógeno foi erradicado. Isso mostra persistência, mas ainda não mostra como eles se comportam em secas e cheias reais da Várzea.
- A calibração precisa ser refeita quando o motor passar a usar o ambiente da Várzea.

## Como repetir

```
godot --headless -s tests/pathogen_tests.gd                              # rápido, cerca de 1 min
godot --headless -s longtime/calibrate.gd -- --years=50500 --seed=1      # critério completo, cerca de 11 min
```
