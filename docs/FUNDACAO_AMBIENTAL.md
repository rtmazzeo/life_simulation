# Fundação ambiental — Várzea do Sol Manchado

Esta branch introduz a primeira etapa do motor ambiental. O motor evolutivo `longtime/long_sim.gd` permanece intacto e independente.

## Incluído
- Altitude absoluta configurável por bioma; Várzea usa 80–150 m.
- Latitude e declinação solar sazonal para duração do dia e incidência solar.
- Configuração de clima e pesos mensais de precipitação.
- Reservatórios hídricos por célula: água no solo, água subterrânea e água superficial, em mm equivalentes.
- Infiltração dependente do tipo de solo, percolação, descarga subterrânea e evaporação.
- Camadas visuais para água superficial e umidade do solo.
- Painel com médias de armazenamento e acumulados de chuva/evaporação.
- Testes de altitude, determinismo, limites dos reservatórios e ciclo solar.

## Limitações deliberadas desta etapa
- Ainda não há drenagem lateral, rios, corixos, lagoas conectadas, planícies de inundação ou roteamento de enxurrada.
- A chuva é uma forçante espacial/temporal determinística simplificada, não um modelo meteorológico.
- O relevo continua sendo ruído fractal; depressões e canais hidrologicamente coerentes são etapa posterior.
- O solo ainda tem quatro classes e não modela matéria orgânica, porosidade dinâmica ou saturação detalhada.
- A água superficial não escoa para células vizinhas nesta etapa.
- Não há Fuligem Mística, vegetação viva, fauna ou evolução neste incremento.

## Unidades e balanço
As variáveis hídricas representam lâminas equivalentes em milímetros por célula. A transferência entre solo, aquífero e superfície é interna; evaporação é a saída explícita. Chuva é a entrada explícita. A próxima etapa deve acrescentar roteamento lateral e limites de saída do domínio, mantendo um balanço auditável.

## Teste
Execute com Godot 4.7.2:
```bash
godot --headless --path . -s tests/run_tests.gd
```

Os testes foram adicionados, mas precisam ser executados localmente no Godot 4.7.2 antes de considerar esta etapa validada. A integração não foi executada em runtime por este processo remoto.


> **Atualização:** drenagem lateral, rio, corixos, lagoas e cheia foram implementados na etapa de hidrologia; ver `docs/HIDROLOGIA.md`. Os limites acima sobre esses itens não valem mais.
