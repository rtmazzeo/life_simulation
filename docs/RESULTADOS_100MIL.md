# 100.000 anos: resultados do modo de tempo longo

> **Protótipo: não usar como base de conclusões sobre a Várzea.** Estes resultados vieram de regiões inventadas, parâmetros de teste e um defeito de tamanho no mosquito, e não usam o ambiente da Várzea do Sol Manchado. Ficam aqui só como registro histórico do protótipo.

3 sementes, cada uma com e sem Fuligem Mística (6 execuções). Grade de 8×8 regiões, passo de 1 ano.

## Biomassa média (unidades do modelo, média das 3 sementes)

| Espécie | Sem fuligem | Com fuligem | Diferença |
|---|---|---|---|
| Árvore alagadiça | 290 | 278 | -4% |
| Nepentes | 60 | 57 | -5% |
| Mosquito | 278 | 265 | -5% |
| Libélula | 113 | 106 | -7% |
| Peixe | 532 | 509 | -4% |
| Besouro | 514 | 496 | -4% |
| Barata | 748 | 723 | -3% |
| Roedor | 328 | 321 | -2% |
| Lacraia gigante | 89 | 87 | -3% |
| Criatura neutra (4 patas) | 636 | 619 | -3% |

## Linhagens

| Semente | Novas sem | Novas com | Vivas no fim sem | Vivas no fim com |
|---|---|---|---|---|
| 1 | 0 | 23 | 10 | 12 |
| 2 | 1 | 31 | 11 | 16 |
| 3 | 0 | 20 | 10 | 12 |

Nenhuma espécie foi extinta em nenhuma execução.

![Populações](../results/populacoes_semente2.png)

## Limites destes resultados

- Todos os parâmetros foram inventados para o modelo; não são medidas biológicas.
- A ausência de extinções indica um modelo estável demais.
- O tamanho do mosquito bateu no limite (8× o inicial). É um defeito da regra de tamanho, não um resultado confiável.
- O clima vem de um modelo anual próprio (relevo, ciclos e extremos), não do motor horário, que ainda não tem água, chuva nem vento.
- A fuligem aqui é simplificada: não tem os seis reservatórios nem o balanço de massa do adendo.
- Cada espécie tem 4 características: temperatura ideal, tolerância à seca, resistência à fuligem e tamanho.
- A criatura neutra começa sem tolerância nem resistência; as 4 patas não têm efeito nas regras.

## Repetir

```
godot --headless --import
godot --headless -s longtime/run.gd -- --years=100000 --seed=1 --soot=1
```
