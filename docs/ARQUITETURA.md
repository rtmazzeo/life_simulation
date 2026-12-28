# Evolution Simulator: arquitetura proposta (Godot 4.x, GDScript)

Fase 1: motor ambiental. Fase 2: Fuligem Mística (adendo). Sem organismos em nenhuma das duas.
**Nada será programado antes da aprovação.**

## 1. Princípios

- A simulação não depende da tela e roda sem janela (testes e anos acelerados).
- Passo de tempo fixo: a velocidade muda apenas quantos passos rodam por quadro, nunca o resultado.
- Água (e depois fuligem) têm balanço de massa: nada surge ou some sem registro.
- Mesma semente e mesmos parâmetros geram o mesmo resultado.
- Sistemas não se chamam entre si: todos leem e escrevem num estado comum do mundo, numa ordem fixa. Um sistema novo entra na lista sem alterar os outros.

## 2. Módulos

```
core/      clock.gd, simulation.gd (ordem dos passos), world_state.gd (arrays por célula),
           system.gd (classe base), rng.gd
biome/     biome_config.gd (Resource), test_biome.tres  <- VALORES DE TESTE
terrain/   generator.gd (relevo, inclinação, solo)
sun/       solar_cycle.gd (altura do sol, luz, exposição)
climate/   temperature.gd, humidity.gd, clouds.gd, rain.gd, wind.gd, evaporation.gd
water/     hydrology.gd (superfície, rios, lagos, alagados), groundwater.gd
soil/      soil_moisture.gd (infiltração, drenagem)
events/    event_manager.gd, drought.gd, heavy_rain.gd, heat_wave.gd
data/      recorder.gd (séries e CSV), save_load.gd, water_ledger.gd
api/       environment_query.gd (consulta para futuros organismos)
view/      map_renderer.gd, layers.gd, hud.gd, controls.gd
tests/     verificações e teste de longa duração
soot/      (fase 2) emissão, atmosfera, transporte, transformação, exposição
```

Para os organismos fica apenas a interface de consulta (`temperatura`, `umidade`, `água disponível`, `recursos`, `solo` em uma célula). Nenhum módulo biológico é criado agora. Recursos naturais, nesta fase, são água, luz e propriedades do solo.

## 3. Tempo

Passo base de **1 hora simulada**. Relógio próprio com horas, dias, meses e anos; duração do dia, dias por mês e meses por ano configuráveis. Controles: iniciar, pausar, um passo, reiniciar, velocidade.

## 4. Ordem de cada passo

Relógio → sol → eventos → vento → temperatura → evaporação → umidade e nuvens → chuva → solo → água superficial e subterrânea → registro e conferência.

## 5. Regras ambientais

| Tema | Regra |
|---|---|
| Sol | altura solar pela hora e estação; nuvens e sombra do relevo reduzem a luz |
| Temperatura | aproxima-se aos poucos de um alvo (bioma + estação + luz − altitude); água muda mais devagar que terra |
| Vento | direção e força variam gradualmente; relevo abriga ou expõe cada célula |
| Evaporação | cresce com temperatura, luz e vento; cai com ar úmido; limitada à água que existe |
| Umidade do ar | recebe a evaporação, é levada pelo vento e perde o que condensa |
| Nuvens e chuva | nuvens se formam com ar saturado (ar frio satura antes); acima de um limiar, chove |
| Solo | a chuva infiltra até a capacidade; o excesso escoa; parte drena para o subsolo |
| Água | flui para células mais baixas, forma lagos e alagados; rios têm nascente e saída pela borda; o subsolo devolve água lentamente |
| Microclima | altitude, inclinação, exposição, água próxima e tipo de solo diferenciam as regiões |

## 6. Parâmetros do bioma

Todos num arquivo `.tres` editável no inspetor, sem tocar no código:

nome; temperatura média, mínima e máxima; amplitude dia/noite; umidade média; precipitação anual; frequência e intensidade das chuvas; intensidade solar; disponibilidade de água (nascentes, nível inicial); tipos de solo (capacidade, infiltração, drenagem); altitude e rugosidade do relevo; variação sazonal; fator de evaporação; vento médio e variabilidade; frequência de eventos extremos.

## 7. Interface

Mapa 2D ao centro; painel com dia, ano, hora, temperatura atual e média, umidade do ar e do solo, precipitação, vento e água disponível; controles; camadas de terreno, temperatura, umidade, altitude, água e iluminação.

## 8. Desempenho

Grade inicial de 96×96, configurável. Um ano tem 8.760 passos por padrão, e GDScript pode ficar lento em simulações de muitos anos. Por isso os processos lentos (água subterrânea, e depois sedimento e crosta) rodam uma vez por dia. Vamos medir na primeira entrega. Se não bastar, o solver pode ir para C++ (GDExtension) sem mudar o restante.

## 9. Validação

Cada uma das suas 10 perguntas vira uma verificação. O teste de longa duração roda vários anos e falha se houver valor inválido, água negativa, temperatura fora dos limites ou balanço de massa que não fecha. Salvar e carregar precisa continuar com resultado idêntico, incluindo o estado do gerador aleatório.

## 10. Entregas

1. Grade, relógio, terreno, ciclo solar, temperatura e interface básica.
2. Vento, umidade, nuvens, chuva e evaporação.
3. Solo, água e balanço de massa.
4. Eventos, camadas, registro, salvar/carregar e testes longos.

## 11. Fase 2: Fuligem Mística

Entra como módulo novo, depois de validada a fase 1.

- **Massa por célula** em reservatórios separados: ar, solo, crosta, água, sedimento e vitrificada. A escala 0–100 é calculada a partir deles; o total soma massas, não concentrações.
- **Integração:** vento, chuva e água a transportam; ela reduz a infiltração, altera a absorção de calor, a erosão e a visibilidade.
- **Vitrificação** exige concentração alta **e** calor arcano. **Zona de Queima** persiste depois que a emissão para.
- **Exposição cumulativa** fica disponível para a futura biologia, sem gerar mutações.
- **Testes A a F** do adendo, automatizados.

**Várzea do Sol Manchado:** o projeto base pede que o bioma não seja definido ainda. Por isso o motor é genérico, e a Várzea entra na fase 2 como um arquivo de configuração. Os capões são uma propriedade fixa do terreno, não plantas.
