# Evolution Simulator — arquitetura e estado atual

**Engine:** Godot 4.7.2  
**Linguagem:** GDScript  
**Ambiente de referência:** Várzea do Sol Manchado  
**Estado:** motor ambiental horário com hidrologia, clima, Fuligem Mística e resumos anuais implementados; integração com o motor de tempo longo pendente.

Este documento descreve o que está implementado hoje, distingue protótipos de sistemas integrados e registra a arquitetura-alvo. Ele substitui a descrição antiga que dizia que nada havia sido programado.

> **Regra de leitura:** “implementado” significa que há código no repositório; não significa, por si só, que o sistema esteja cientificamente validado ou integrado a todos os demais. Funcionalidades planejadas não devem ser tratadas como existentes.

## 1. Objetivos e princípios

O simulador está sendo construído para estudar ecossistemas e evolução em escalas longas, com um ambiente físico explícito e resultados reproduzíveis.

Princípios técnicos:

- **Separação da interface:** o motor ambiental pode ser executado sem depender da tela.
- **Passo fixo:** a simulação avança por passos horários; acelerar significa executar mais passos, não alterar a duração física do passo.
- **Estado compartilhado:** os sistemas ambientais leem e atualizam os arrays do mesmo `WorldState`, numa ordem definida pelo motor.
- **Reprodutibilidade:** sementes e parâmetros devem permitir repetir experimentos.
- **Conservação:** água e Fuligem Mística têm balanços de massa explícitos e testáveis; isso não substitui calibração física.
- **Validação antes de expansão:** novas camadas só devem ser consideradas confiáveis depois de testes funcionais, testes de longa duração e benchmarks.
- **Distinção entre protótipo e integração:** resultados do motor de tempo longo não são resultados do ambiente horário enquanto os dois não compartilharem dados ambientais reais.

## 2. Arquitetura implementada atualmente

### 2.1 Núcleo (`core/`)

O núcleo ambiental confirmado contém:

- `core/simulation.gd`: classe `Simulation`, responsável por criar o mundo, gerar o terreno, inicializar os sistemas e executar os passos.
- `core/world_state.gd`: classe `WorldState`, estado compartilhado em arrays por célula.
- `core/clock.gd`: relógio da simulação, com avanço em horas e calendário configurável.
- `core/system.gd`: classe-base dos sistemas ambientais.

A classe `Simulation` recebe uma configuração de bioma, largura, altura e semente. O tamanho padrão é 96 × 96 células.

Na inicialização, o motor:
1. reinicia o relógio e aplica os parâmetros de calendário do bioma;
2. cria o `WorldState`;
3. gera o terreno a partir da configuração e da semente;
4. instancia e prepara os sistemas ambientais.

A ordem de execução inclui relógio, ciclo solar, clima/temperatura, hidrologia e Fuligem Mística, com a agregação anual coletando os estados produzidos pelo motor. A ordem exata e dependências devem ser conferidas em `core/simulation.gd` sempre que os sistemas forem alterados.

### 2.2 Estado espacial (`core/world_state.gd`)

O mundo é uma grade 2D. Os dados são armazenados por célula em arrays compactos, incluindo:

- dimensões da grade;
- altitude, gradientes, inclinação e tipo de solo;
- iluminação e temperatura;
- água no solo (`soil_water_mm`);
- água subterrânea (`groundwater_mm`);
- água superficial (`surface_water_mm`);
- chuva, evaporação e escoamento por hora;
- diagnósticos acumulados de precipitação, evaporação e saída de água.

As quantidades de água são representadas como lâminas equivalentes em milímetros por célula. O método `total_stored_water_mm()` soma os três reservatórios armazenados.

### 2.3 Terreno e configuração de bioma (`terrain/`, `biome/`)

O terreno é gerado por `TerrainGenerator` com base na configuração do bioma e na semente. A configuração é um recurso editável do Godot.

O recurso `biome/varzea_do_sol_manchado.tres` define, entre outros parâmetros:

- latitude de −19°;
- altitude entre 80 e 150 m;
- temperatura média de referência de 26 °C, com limites configurados;
- precipitação anual de referência de 1.400 mm e pesos mensais;
- umidade relativa média usada pelo modelo atual;
- capacidade de armazenamento do solo e do aquífero;
- taxas de infiltração por classe de solo;
- drenagem do solo e liberação subterrânea.

Esses valores são parâmetros de configuração do modelo, não uma afirmação de que o ambiente já reproduz integralmente o clima ou a hidrologia de uma várzea real.

### 2.4 Sistemas ambientais integrados

O motor horário integra os sistemas abaixo. Os nomes dos módulos e a ordem exata devem permanecer sincronizados com `core/simulation.gd`.

| Sistema | Estado | Responsabilidade |
|---|---|---|
| Ciclo solar | Integrado | Insolação e iluminação por célula. |
| Clima/temperatura | Integrado | Chuva por eventos, vento, umidade, frentes, ondas de calor, veranicos e temperatura. |
| Hidrologia | Integrado | Canal principal, cheia sazonal, escoamento lateral, corixos, lagoas e balanço hídrico. |
| Fuligem Mística (`Soot`) | Integrado | Emissão, seis reservatórios, transporte, transformações, efeitos e conservação de massa por elemento. |
| Resumos anuais (`EnvironmentSummary`) | Implementado | Agrega variáveis por região e ano e exporta CSV; ainda não alimenta o LongSim. |

### 2.5 Hidrologia atual

A hidrologia conectada da Várzea implementa canal principal com entrada e saída, pulso sazonal de cheia, escoamento lateral, corixos, lagoas e capões, inundação/retração e balanço de massa. Os testes e os resultados de referência estão descritos em `docs/HIDROLOGIA.md` e `docs/BENCHMARK.md`.

**Limites de validação:** a implementação passou pelos testes automatizados e por conferência visual relatada durante o desenvolvimento. Ainda é necessário comparar vazões, duração/área inundada, chuva e evaporação com dados observacionais adequados. Portanto, trata-se de um modelo implementado e internamente testado, não de uma hidrologia cientificamente calibrada.

## 3. Motor de tempo longo: protótipo separado

O código em `longtime/` contém um modelo anual independente do motor horário.

### 3.1 Ambiente simplificado

`longtime/long_sim.gd` cria sua própria grade regional (8 × 8 regiões) agregando blocos do terreno gerado. Em seguida, calcula variáveis ambientais simplificadas, incluindo temperatura e disponibilidade de água, com ciclos longos, anomalias e eventos extremos.

Esse ambiente **não consome séries ou resumos anuais produzidos pelo motor horário da Várzea**. Portanto, não representa ainda uma execução integrada do ambiente hidrológico atual.

### 3.2 Populações e evolução experimental

O protótipo contém populações regionais para as espécies definidas em `Species`, quatro características médias herdáveis e mecanismos experimentais de crescimento, mortalidade, competição, predação, migração, mutação/seleção e linhagens.

A implementação deve ser tratada como modelo experimental. As regras, parâmetros e resultados precisam ser validados antes de serem interpretados como previsões ecológicas.

### 3.3 Patógenos experimentais

`longtime/pathogens.gd` implementa três patógenos fictícios — Sufoco Cinzento, Rigor Vítreo e Febre Muda — com transmissão, imunidade, resistência e efeitos sobre populações.

A calibração registrada em `docs/CALIBRACAO_PATOGENOS.md` avalia o módulo no ambiente simplificado do motor de tempo longo. Ela não demonstra ainda o comportamento dos patógenos no ambiente horário integrado da Várzea. Uma nova calibração será necessária após a integração ambiental.

### 3.4 Fuligem Mística no protótipo

O motor de tempo longo ainda contém uma representação experimental simplificada de Fuligem Mística. Ela não consome o estado do sistema físico horário. Na integração, deverá ser removida/substituída por exposição e condições ambientais derivadas dos resumos oficiais, evitando manter dois modelos concorrentes.

## 4. Arquitetura-alvo e integração futura

A arquitetura desejada é um ambiente físico comum, consumido pelos modelos biológicos sem dependência da interface gráfica.

O principal passo arquitetural pendente é conectar os dois horizontes de tempo:

1. o motor horário executa o ambiente físico em passos de uma hora;
2. um agregador produz resumos ambientais por região e por ano;
3. o motor de tempo longo consome esses resumos, em vez de gerar clima e água independentes;
4. os experimentos biológicos usam os mesmos dados ambientais e sementes documentadas;
5. os resultados registram parâmetros, versão do código e sementes utilizadas.

A ideia de uma biblioteca de anos-modelo ou de resumos climáticos pode ser avaliada para acelerar a simulação, mas não deve substituir a validação de que esses resumos preservam a variabilidade e os extremos relevantes.

### 4.1 Interface ambiental para organismos

A arquitetura futura deve oferecer uma API de consulta por célula/região, por exemplo:

- temperatura;
- umidade e disponibilidade de água;
- condição de inundação;
- propriedades do solo;
- luz;
- recursos ambientais que tenham sido efetivamente modelados.

Os sistemas biológicos devem consultar essa interface, sem alterar diretamente os módulos físicos.

### 4.2 Fuligem Mística — sistema implementado

O módulo `Soot` mantém massa por célula e por elemento em seis reservatórios oficiais: **ar, solo, água, sedimento, vitrificado e removido**. O reservatório removido contabiliza as saídas/degradação; vitrificado representa a fração transformada em crosta permanente. Transporte por vento e água, deposição, ressuspensão, sedimentação, vitrificação, efeitos ambientais e exposição cumulativa são processos explícitos. O balanço de massa é testado por elemento. Consulte `docs/FULIGEM.md`.

Os parâmetros ainda não foram calibrados com observações reais. O benchmark com quatro elementos espalhados excede a meta de 8 ms/h; consulte `docs/BENCHMARK.md`.

### 4.3 Limites e trabalho ambiental pendente

Os sistemas ambientais listados acima estão implementados em nível de protótipo funcional, mas ainda há trabalho importante:

- calibração observacional de chuva, evaporação, vazão e inundação;
- calibração dos parâmetros e magnitudes dos efeitos da Fuligem;
- otimização do custo da Fuligem (benchmark atual acima da meta de 8 ms/h);
- testes de integração entre os sistemas e verificação contínua da ordem de atualização;
- validação dos resumos anuais quanto a extremos, duração dos eventos e dependências temporais;
- integração dos resumos com o motor de tempo longo;
- salvamento/carregamento completo do estado, incluindo o estado do gerador aleatório, se necessário aos experimentos.

## 5. Tempo e determinismo

O passo ambiental base é de uma hora. O relógio usa os parâmetros de calendário do bioma (dias por mês e meses por ano) e mantém a contagem de horas.

A velocidade de execução deve alterar apenas a quantidade de passos processados por quadro. Não deve alterar as equações nem o resultado de uma mesma sequência de passos.

Para experimentos reproduzíveis, registrar:

- semente global;
- configuração do bioma;
- dimensões e resolução espacial;
- versão do Godot;
- revisão/commit do código;
- parâmetros específicos do experimento.

O determinismo precisa ser testado explicitamente; o uso de uma semente, isoladamente, não prova que todos os sistemas sejam reproduzíveis.

## 6. Escala e desempenho

A grade ambiental padrão é 96 × 96 e as dimensões são configuráveis na construção de `Simulation`.

O custo deve ser medido por sistema e por tamanho de grade. A meta de desempenho registrada nas decisões do projeto deve ser tratada como critério de benchmark, não como desempenho já atingido.

Antes de migrar partes do motor para C++/GDExtension:

1. medir o custo de cada sistema;
2. identificar cálculos repetidos e alocações desnecessárias;
3. otimizar loops e armazenamento;
4. comparar resultados numéricos antes e depois da otimização;
5. só então avaliar a necessidade de código nativo.

## 7. Testes e critérios de validação

A infraestrutura atual inclui scripts de teste e workflow de integração contínua. Os comandos e a cobertura efetiva devem ser conferidos no próprio repositório, pois nem todo experimento de longa duração precisa rodar em cada alteração.

Critérios necessários para a evolução do motor:

- nenhuma temperatura, umidade ou quantidade de água inválida;
- reservatórios de água nunca negativos;
- balanço hídrico fechando dentro de tolerância definida;
- conservação de massa em transferências entre células e fronteiras;
- reprodutibilidade para a mesma configuração e semente;
- resultados estáveis em diferentes resoluções espaciais;
- testes de longa duração com múltiplas sementes;
- benchmarks separados dos testes funcionais.

A validação do motor de tempo longo deve incluir controles (por exemplo, sem patógenos ou sem Fuligem Mística), análise de sensibilidade e documentação das condições iniciais.

## 8. Estrutura de referência

Os caminhos abaixo são os módulos identificados no código atual ou os diretórios previstos na arquitetura. A presença de um diretório ou de um nome neste mapa não significa que toda a funcionalidade planejada esteja implementada.

```text
core/
  simulation.gd       # orquestra o motor ambiental horário
  world_state.gd      # estado espacial compartilhado
  clock.gd            # relógio e calendário
  system.gd           # classe-base dos sistemas

biome/
  biome_config.gd     # parâmetros editáveis do bioma
  varzea_do_sol_manchado.tres

terrain/
  generator.gd        # geração de relevo e propriedades do terreno

hydrology/
  hydrology.gd        # balanço hídrico local inicial

longtime/
  long_sim.gd         # protótipo anual de populações e ambiente simplificado
  pathogens.gd        # módulo experimental de patógenos

tests/
  run_tests.gd
  long_tests.gd
  pathogen_tests.gd

docs/
  ARQUITETURA.md
  DECISOES.md
  IDEIAS.md
  CALIBRACAO_PATOGENOS.md
```

## 9. Sequência de desenvolvimento

A sequência de trabalho deve permanecer alinhada com `docs/DECISOES.md`:

1. fechar baseline pós-PR #13: CI, importação e regressão completa;
2. auditar e otimizar desempenho da Fuligem sem alterar a semântica física;
3. validar a interface e a fidelidade dos resumos anuais, incluindo extremos e dependências;
4. integrar os resumos ambientais ao motor de tempo longo e remover o ambiente sintético duplicado;
5. recalibrar recursos, ecologia, evolução e patógenos;
6. executar experimentos de 200.000 anos com múltiplas sementes, controles e relatórios reprodutíveis.

A ordem pode ser alterada somente mediante decisão documentada em `docs/DECISOES.md`.

## 10. Documentos relacionados

- [README](../README.md) — visão geral, estado atual e instruções de execução.
- [Decisões de projeto](DECISOES.md) — escopo aprovado e prioridades.
- [Hidrologia](HIDROLOGIA.md) — rede hídrica e balanço.
- [Clima](CLIMA.md) — processos atmosféricos integrados.
- [Fuligem Mística](FULIGEM.md) — reservatórios, elementos, transporte e efeitos.
- [Resumos anuais](RESUMOS_ANUAIS.md) — contrato atual de agregação regional.
- [Benchmark](BENCHMARK.md) — desempenho medido.
- [Ideias em avaliação](IDEIAS.md) — propostas ainda não aprovadas.
- [Calibração dos patógenos](CALIBRACAO_PATOGENOS.md) — método, resultados e limitações experimentais.
