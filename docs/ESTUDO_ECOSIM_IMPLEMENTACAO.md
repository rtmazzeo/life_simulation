# Estudo EcoSim — diagnóstico e plano de aplicação

**Projeto estudado:** [wrgdevs/EcoSim](https://github.com/wrgdevs/EcoSim)  
**Revisão analisada:** `0f934fcb750a85ab0ba6dd42d5c90a5de6b7faec` (branch `main`, commit de 2026-06-03).  
**Linguagem/tecnologia:** C++17, SDL2, SDL2_ttf, ECS simplificado e thread pool.  
**Escopo:** README, licença, estrutura completa do repositório, componentes, sistemas e loop principal.  
**Regra deste estudo:** nenhuma alteração no código do Evolution Simulator.

> **Identificação importante:** este estudo corresponde ao repositório `wrgdevs/EcoSim` da lista original de sete projetos. Existem outros repositórios chamados EcoSim; eles não foram usados como substitutos.

---

## 1. Resumo executivo

O EcoSim é uma simulação 2D em tempo real de três categorias ecológicas: plantas, presas e predadores. Possui terreno estático dividido em planícies, florestas, água e montanhas; ciclo sazonal; energia, metabolismo, idade e reprodução; quatro características herdáveis; comportamento simples de caça e fuga; agrupamento de presas; estatísticas populacionais; hash espacial e processamento paralelo.

O projeto é útil para estudar a integração de sistemas ecológicos, especialmente o encadeamento de alimentação, energia, reprodução e mortalidade. Porém, é um simulador pequeno e orientado à visualização em tempo real, não um modelo ecológico de longa duração. Não possui hidrologia física, clima atmosférico, sucessão ecológica, decomposição detalhada ou experimentos de 200.000 anos.

A inspeção do código também revelou riscos importantes de concorrência e reprodutibilidade. Em especial, alimentação e flocking são executados em paralelo com leituras e escritas compartilhadas. Esses riscos precisam ser tratados como lições negativas: não copiar essa estratégia de paralelização.

### Veredito

| Mecanismo | Decisão para o Evolution Simulator |
|---|---|
| Separação entre sistemas ecológicos | Aproveitar como princípio arquitetural |
| Balanço energético e custos metabólicos | Adaptar ao modelo populacional |
| Recurso alimentar finito e regrowth | Adaptar com conservação de massa |
| Custos e benefícios dos traços | Adaptar depois de definir orçamento ecológico |
| Herança e mutação gaussiana | Aproveitar conceitos já vistos em ALIEN/AVIDA, não copiar parâmetros |
| Geração e análise de estatísticas | Adaptar com média, variância e dados regionais |
| Hash espacial para agentes | Não necessário no motor agregado atual |
| Redes de agentes e flocking | Não importar para o motor principal |
| Thread pool do EcoSim | Não copiar; há riscos de data race |
| Recuperação artificial de populações | Não usar na simulação científica base |
| Limites populacionais por remoção | Não usar como substituto da capacidade de suporte ecológica |

---

## 2. Fontes e arquivos examinados

### Repositório e documentação

- [EcoSim — GitHub](https://github.com/wrgdevs/EcoSim)
- [README](https://github.com/wrgdevs/EcoSim/blob/main/README.md)
- [Licença MIT](https://github.com/wrgdevs/EcoSim/blob/main/LICENSE)
- Revisão de código: commit `0f934fcb750a85ab0ba6dd42d5c90a5de6b7faec`.

### Arquivos examinados

**Estrutura e componentes**
- `include/Components.h`
- `include/ECS.h`
- `include/Entity.h`
- `include/Map.h`
- `include/SpatialHash.h`
- `include/ThreadPool.h`

**Sistemas**
- `include/Systems/AISystem.h`, `src/AISystem.cpp`
- `include/Systems/EnergySystem.h`, `src/EnergySystem.cpp`
- `include/Systems/EvolutionSystem.h`, `src/EvolutionSystem.cpp`
- `include/Systems/FlockingSystem.h`, `src/FlockingSystem.cpp`
- `include/Systems/InteractionSystem.h`, `src/InteractionSystem.cpp`
- `include/Systems/MovementSystem.h`, `src/MovementSystem.cpp`
- `include/Systems/ReproductionSystem.h`, `src/ReproductionSystem.cpp`
- `src/RenderingSystem.cpp`
- `src/ThreadPool.cpp`

**Orquestração**
- `EcoSim.cpp`: inicialização, população, estações, paralelização, sequência dos sistemas, limites populacionais, salvamento e visualização.

O repositório consultado contém um projeto Visual Studio e não apresenta uma suíte de testes automatizados no inventário examinado.

---

## 3. Arquitetura

### 3.1 ECS simplificado

O EcoSim utiliza uma arquitetura inspirada em Entity Component System:

- cada organismo possui um identificador numérico;
- os componentes ficam em vetores paralelos indexados pelo ID;
- um conjunto `unordered_set` registra entidades vivas;
- os sistemas percorrem os IDs vivos e acessam os componentes.

Componentes principais:

- posição e velocidade;
- energia;
- estado de comportamento;
- idade e expectativa de vida;
- tipo de espécie;
- alimento/nutrição;
- traços genéticos;
- cooldown reprodutivo.

É um armazenamento SoA-like (Structure of Arrays), embora use vetores de estruturas por componente. O padrão evita objetos C++ complexos e facilita percorrer os componentes de uma entidade.

**Aplicação:** a ideia de separar estado e sistemas é válida, mas nosso projeto já tem uma arquitetura mais apropriada para a grade ambiental e as populações agregadas. Não há razão para substituir `WorldState` por um ECS individual.

### 3.2 Sistemas independentes

O loop principal organiza a execução aproximadamente nesta ordem:

1. construir hash espacial;
2. preparar lista de entidades vivas;
3. AI;
4. flocking;
5. movimento;
6. metabolismo/energia e mortalidade;
7. interações alimentares e predação;
8. remoção de entidades;
9. reprodução;
10. gestão ecológica (regrowth, limites e recuperação);
11. amostragem estatística;
12. renderização.

Essa separação torna os sistemas compreensíveis e permite testar cada um isoladamente — desde que os sistemas não tenham efeitos colaterais não controlados.

**Aplicação:** manter a separação conceitual entre ambiente, produtividade, recursos, competição, população e evolução. Para o motor de longo prazo, definir explicitamente a ordem anual e quais estados cada sistema pode ler ou escrever.

### 3.3 Estado e ordem de execução

A sequência é parte do modelo. No EcoSim, a hash espacial é construída antes de AI, flocking e movimento. Como as posições mudam depois, a hash fica desatualizada durante o restante do passo. Consultas posteriores usam células construídas com posições antigas.

Isso pode ser aceitável como aproximação em certos jogos, mas é uma escolha que precisa ser explícita e testada. No nosso modelo agregado, as transferências entre regiões devem usar snapshots ou buffers quando uma atualização puder influenciar a outra dentro do mesmo passo.

---

## 4. Ecologia e recursos

### 4.1 Cadeia alimentar

O modelo contém três tipos:

- **Plantas:** recursos renováveis que acumulam nutrição ao longo do tempo.
- **Presas:** consomem plantas, fogem de predadores e podem reproduzir.
- **Predadores:** perseguem e consomem presas.

As interações são baseadas em proximidade. A presa encontra uma planta próxima e remove uma quantidade de sua nutrição; o predador encontra uma presa próxima e a remove, recebendo uma fração limitada da energia da presa.

Isso cria uma cadeia alimentar funcional e fácil de visualizar.

### 4.2 Crescimento vegetal

Cada planta possui:

- nutrição atual;
- nutrição máxima;
- taxa de crescimento.

O sistema de energia aumenta a nutrição até o limite máximo. Quando a nutrição cai para um nível baixo, a planta pode ser removida.

A criação inicial de plantas também considera o tipo de terreno por meio de multiplicadores de crescimento. A gestão ecológica tenta repor plantas para manter uma população-alvo.

**Ponto positivo:** o alimento não é apenas um número abstrato na dieta. Existe um estoque que pode ser consumido e regenerado.

**Limitação:** o regrowth é simplificado. A reposição de plantas pelo gerenciador ecológico é uma fonte externa de biomassa; não é resultado de fotossíntese, água, nutrientes e luz calculados em balanço físico.

### 4.3 Energia animal

O gasto energético dos animais combina:

- custo basal por espécie;
- custo proporcional à velocidade;
- custo proporcional à visão;
- multiplicador metabólico herdável.

A energia é limitada por um teto. A entidade morre quando a energia fica abaixo de zero ou quando ultrapassa sua expectativa de vida.

Essa estrutura demonstra como um traço pode ter um benefício e um custo. Velocidade e visão ajudam a sobreviver, mas também aumentam a manutenção.

**Aplicação:** o Evolution Simulator deve explicitar trade-offs para tamanho e os outros traços. O custo precisa ser calibrado e coerente com o ambiente, em vez de ser um número arbitrário escolhido apenas para estabilizar a população.

### 4.4 Conservação incompleta

O sistema do EcoSim não fecha um balanço de energia/massa completo:

- plantas são criadas pelo gerenciador ecológico para repor uma meta;
- o consumo remove nutrição, mas pode descartar o resíduo restante quando a planta é removida;
- o predador recebe energia limitada baseada na energia da presa, não uma transferência física integral;
- a reprodução cria uma reserva fixa de energia no filhote enquanto desconta um custo diferente do progenitor;
- não existe um reservatório geral de nutrientes que conecte detritos, solo e produtividade.

Essas aproximações são razoáveis para manter uma demonstração jogável, mas não para uma simulação científica de longa duração.

**Lição:** registrar entradas, saídas, consumo, perdas, transformação e estoque final. O orçamento deve ser verificável por testes de conservação.

---

## 5. Terreno e sazonalidade

### 5.1 Tipos de terreno

O mapa contém quatro classes:

- planície;
- floresta;
- água;
- montanha.

Cada classe altera:
- velocidade de movimento;
- crescimento vegetal;
- alcance de visão.

A floresta, por exemplo, reduz movimento e visão, mas favorece o crescimento vegetal. A água é tratada como terreno difícil e os animais tentam sair dela.

### 5.2 Geração do mapa

O mapa é gerado com funções geométricas e trigonométricas que formam áreas aproximadas de floresta, água e montanha. Não há um modelo de elevação contínuo, drenagem, fluxo de água ou formação dinâmica do relevo.

**Comparação com nosso projeto:** o Evolution Simulator já possui altitude, gradientes, inclinação e classes de solo por célula. A representação física atual é mais adequada ao objetivo de construir uma várzea e uma hidrologia realista.

### 5.3 Estações

O EcoSim usa quatro estações com duração fixa em frames. A estação modifica o multiplicador de reposição vegetal. É um ciclo determinístico simples, não um modelo atmosférico.

**Aplicação:** ciclos sazonais são relevantes, mas no Evolution Simulator devem atuar sobre processos ambientais reais (chuva, temperatura, evaporação, inundação e produtividade), em vez de alterar diretamente o número de plantas criadas.

---

## 6. Evolução e genética

### 6.1 Traços

Os animais possuem quatro traços principais no código:

- velocidade;
- visão;
- metabolismo;
- limiar energético para reprodução.

Cada traço tem uma função direta no comportamento ou no custo de energia.

### 6.2 Herança

O descendente recebe uma cópia dos traços do progenitor. O código não implementa cruzamento entre dois pais: a reprodução é **assexuada** e clonal, seguida por mutações.

A geração do descendente é incrementada. Para cada característica, há uma probabilidade independente de mutação. Quando ocorre, é aplicada uma perturbação gaussiana. Os valores são limitados a intervalos permitidos.

O sistema atual usa probabilidade de mutação de 0,2 por característica e desvio-padrão configurável de 0,03, com escalas adicionais para visão e limiar reprodutivo. Esses valores são parâmetros de demonstração e não devem ser copiados.

### 6.3 Custos reprodutivos

A reprodução exige idade mínima, energia acima do limiar e cooldown. O progenitor paga um custo energético fixo e o descendente começa com uma reserva também fixa.

A reprodução ocorre sem um parceiro e o filho nasce perto do progenitor, em posição deslocada aleatoriamente.

**Aplicação:** o modelo demonstra um ciclo claro de reprodução, herança e mutação. Nosso motor já planeja quatro traços contínuos e populações agregadas; podemos usar os conceitos de herança e mutação sem criar indivíduos.

### 6.4 Lacunas genéticas

- não há recombinação entre progenitores;
- não há variância populacional completa no CSV;
- não há histórico genealógico detalhado;
- o número de geração não substitui uma árvore de linhagens;
- a mutação tem escala dependente do traço e precisa de limites bem justificados;
- não há protocolo de replicação com seeds.

---

## 7. Comportamento e predação

### 7.1 AI baseada em regras

A AI é um conjunto de regras condicionais, não uma rede neural:

- presas fogem quando detectam predadores;
- presas procuram plantas quando estão com pouca energia;
- predadores procuram presas quando precisam de energia;
- organismos podem vagar aleatoriamente;
- organismos com energia suficiente reduzem o movimento e descansam;
- animais tentam sair de regiões classificadas como água.

É um sistema útil para uma simulação em tempo real, mas os comportamentos são prescritos e não emergem da evolução dos traços de forma aberta.

### 7.2 Flocking

O sistema de agrupamento de presas usa três regras clássicas:

1. **Separação:** evitar colisões e excesso de proximidade.
2. **Alinhamento:** aproximar a direção/velocidade das vizinhas.
3. **Coesão:** aproximar-se do centro do grupo.

Os vetores são ponderados, somados e limitados pela velocidade máxima do organismo.

É uma implementação do padrão Boids. Ela gera movimento coletivo visualmente interessante, mas não representa necessariamente comportamento social biologicamente calibrado.

**Aplicação:** não adicionar flocking ao motor agregado atual. Se no futuro houver um módulo de agentes individuais, esse padrão pode servir como referência visual ou comportamental, mas deve permanecer desacoplado da evolução populacional.

---

## 8. Hash espacial e desempenho

### 8.1 Spatial hash

O EcoSim divide o mapa em células espaciais. Cada célula armazena IDs de entidades. Para procurar alimento, presas ou predadores próximos, o sistema consulta somente as células que intersectam o raio de busca e depois calcula a distância exata.

Isso reduz a necessidade de comparar cada organismo com todos os outros.

### 8.2 Limitações

- a estrutura é reconstruída a cada frame;
- fica desatualizada depois do movimento;
- consultas retornam candidatos que ainda precisam ser filtrados por distância;
- a estratégia é voltada a agentes individuais;
- o projeto não apresenta benchmark comparável ao nosso alvo de 200.000 anos.

**Aplicação:** não é prioridade para o modelo atual. O motor principal trabalha com arrays por célula/região e não precisa de consultas de vizinhança entre centenas de agentes individuais.

### 8.3 Thread pool

O loop principal cria uma lista de entidades vivas e distribui blocos de IDs para os workers. Os futures são aguardados antes de avançar para a etapa seguinte. Remoções e criação de novas entidades são consolidadas na thread principal em algumas etapas.

A ideia de paralelizar trabalho independente é válida. A implementação, porém, não garante independência em todos os sistemas.

---

## 9. Problemas técnicos encontrados

Esta seção é especialmente importante: o estudo não deve transformar bugs do projeto de referência em recomendações para o nosso simulador.

### 9.1 Data race em alimentação/interação

O sistema de interação é processado em paralelo por entidade. Duas presas podem selecionar a mesma planta e modificar simultaneamente seu estoque de nutrição. Dois predadores podem selecionar a mesma presa e ambos receber energia antes que a remoção duplicada seja consolidada.

A deduplicação da lista de remoção impede destruir a mesma entidade duas vezes, mas não desfaz as recompensas duplicadas ou as escritas concorrentes.

**Consequência:** comportamento não determinístico e data races no estado compartilhado.

### 9.2 Data race no flocking

O flocking atualiza a velocidade de cada presa enquanto consulta as velocidades das outras presas. Como todas as entidades são processadas em paralelo, uma thread pode ler a velocidade de uma vizinha enquanto outra thread a modifica.

**Consequência:** leitura/escrita concorrente de memória sem sincronização.

**Solução conceitual:** calcular steering a partir de um snapshot imutável das posições e velocidades; gravar os novos valores em buffers separados; aplicar os resultados ao final da etapa.

### 9.3 Hash espacial desatualizada

A hash é construída antes de AI, flocking e movimento. Após o movimento, consultas de interação ainda usam a hash inicial. Organismos podem ter mudado de célula, mas continuam registrados na célula antiga.

**Consequência:** interações podem perder alvos próximos ou considerar candidatos que já se afastaram. A distância exata filtra falsos positivos, mas não recupera entidades que se moveram para outra célula não consultada.

### 9.4 Aleatoriedade não reproduzível

O código usa `std::random_device` e geradores locais associados à thread. Isso impede reproduzir com precisão uma execução usando apenas um seed global. O resultado pode variar com a distribuição de tarefas entre threads.

**Consequência:** comparações experimentais e depuração tornam-se mais difíceis.

### 9.5 Recuperação de extinção incompleta e artificial

O gerenciador de população injeta presas quando a população está abaixo de um piso, mas a condição exige que ainda exista pelo menos uma presa. A reintrodução de predadores também exige que já exista pelo menos um predador. Portanto, a extinção completa não é revertida por essas condições.

Além disso, a reposição artificial altera o resultado ecológico e esconde extinções que deveriam ser observadas em um experimento natural.

O README anuncia mecanismos anti-extinção, mas eles são condicionais e não equivalem a um modelo de recolonização ou migração.

**Consequência:** não tratar os mecanismos como uma validação de estabilidade ecológica.

### 9.6 Reprodução e balanço energético

O progenitor paga um custo fixo e o filho recebe uma reserva fixa diferente. Isso é uma abstração, não uma transferência de energia conservada. O sistema é assexuado apesar da descrição genérica de reprodução/evolução.

### 9.7 Estatísticas limitadas

O CSV registra frame, espécie, contagem e médias de energia e traços. Não registra variância, distribuição, quantis, linhagens, extinções por causa, consumo total ou balanço energético. O cálculo é feito por entidades individuais, sem agregação espacial.

### 9.8 Idade e timestep

A idade é incrementada por uma unidade por atualização, independentemente do `dt` usado para movimento e metabolismo. A escala de vida, portanto, está associada a frames, e não a uma unidade temporal física consistente.

### 9.9 Limites populacionais

O código impõe máximos de plantas, presas e predadores, removendo entidades com menor energia quando o limite é ultrapassado. Isso controla desempenho e estabilidade visual, mas não representa capacidade de suporte emergente do ambiente.

**Conclusão desta seção:** não copiar a estratégia de paralelização, os mecanismos de resgate, os limites populacionais artificiais ou a estatística de médias simples sem corrigir suas limitações.

---

## 10. Comparação com o Evolution Simulator

| Dimensão | EcoSim | Evolution Simulator |
|---|---|---|
| Objetivo | Ecossistema visual em tempo real | Ecologia/evolução de longa duração |
| Motor | C++17, SDL2 | Godot 4.7.2, GDScript |
| Unidade | Organismos individuais | Populações por espécie/região |
| Espécies | Planta, presa, predador | Dez espécies planejadas |
| Ambiente | Mapa categórico estático | Grade ambiental com altitude, solo e variáveis físicas |
| Hidrologia | Não possui balanço hidrológico real | Reservatórios de água e processos básicos; rede lateral pendente |
| Clima | Quatro estações fixas por frames | Ciclo solar, temperatura e precipitação parametrizada; clima atmosférico ainda pendente |
| Energia | Por organismo | Dinâmica populacional agregada a aprofundar |
| Evolução | Velocidade, visão, metabolismo e limiar reprodutivo | Temperatura ideal, tolerância à seca, resistência à Fuligem e tamanho |
| Reprodução | Assexuada, clonal com mutação | Evolução agregada em motor de longo prazo |
| Predação | Encontro espacial individual | Relações tróficas por população/região |
| Estatísticas | CSV de médias globais | Dados por região e linhagens no protótipo |
| Tempo longo | Não projetado para 200 mil anos | Objetivo de 200.000 anos, ainda dependente de integração e validação |

### O que nosso projeto já faz melhor para o objetivo pretendido

O Evolution Simulator possui uma base ambiental mais apropriada para estudar ecologia espacial e temporal:

- grade com altitude e solo;
- variáveis ambientais por célula;
- ciclo solar e temperatura;
- água no solo, subterrânea e superficial;
- motor horário separado da interface;
- motor populacional de longo prazo;
- dez espécies planejadas;
- quatro traços evolutivos definidos.

A principal lacuna que o EcoSim ajuda a enxergar é a necessidade de fechar o ciclo de recursos e tornar explícita a contabilidade de crescimento, consumo, mortalidade e reprodução.

---

## 11. Recomendações para o Evolution Simulator

### Prioridade A — antes de aprofundar evolução

1. **Contabilidade de recursos:** definir estoques, produção, consumo, perdas, transferência e balanço final.
2. **Produtividade vegetal:** ligar crescimento à água disponível, temperatura, luz, solo e inundação, depois da integração ambiental.
3. **Consumo por população:** calcular demanda e disponibilidade por espécie/região, sem consumo duplicado.
4. **Mortalidade e detritos:** contabilizar biomassa morta e sua decomposição futura.
5. **Reprodução e crescimento populacional:** deixar explícita a origem do incremento de biomassa/energia e o custo correspondente.
6. **Estatísticas:** registrar média, variância, quantis e séries temporais por espécie/região.

### Prioridade B — após hidrologia e clima

1. Produtividade sazonal baseada no ambiente real.
2. Especialização alimentar e eficiência de assimilação por espécie.
3. Trade-offs entre tamanho, manutenção e sobrevivência.
4. Competição por recursos limitados com atualização independente da ordem de iteração.
5. Conexão de detritos e carcaças com solo e nutrientes.

### Não implementar no momento

- ECS de organismos individuais;
- AI de perseguição/fuga;
- flocking;
- spatial hash para agentes;
- renderização por agente;
- reposição automática de espécies extintas na simulação científica;
- remoção de populações por limites fixos para forçar estabilidade;
- paralelização de interações com escritas compartilhadas.

---

## 12. Plano de implementação sugerido

Este plano é recomendação documental, não autorização para alterar o código agora.

### Etapa 1 — auditoria do orçamento ecológico

- Mapear as entradas e saídas de biomassa/energia de cada espécie.
- Definir unidades e escalas temporais.
- Separar estoque ambiental, produtividade, consumo, assimilação e perdas.
- Criar testes de conservação e não negatividade.

### Etapa 2 — produtividade primária

Após concluir a hidrologia e o clima:

- usar água real no solo e duração/profundidade de inundação;
- incorporar temperatura, luz e qualidade do solo;
- definir crescimento e mortalidade vegetal;
- remover reposições artificiais de plantas do modelo científico;
- validar respostas a seca, cheia e sazonalidade.

### Etapa 3 — consumo e competição

- definir relações tróficas por espécie;
- calcular oferta e demanda em cada região;
- limitar consumo ao recurso disponível;
- distribuir consumo de forma independente da ordem de iteração;
- registrar eficiência de assimilação e perdas.

### Etapa 4 — energia, mortalidade e reprodução

- explicitar manutenção por espécie;
- conectar tamanho e demais traços aos custos e benefícios;
- calibrar reprodução por disponibilidade de recursos;
- contabilizar biomassa dos organismos mortos;
- conectar detritos ao ciclo de nutrientes.

### Etapa 5 — evolução

- manter quatro traços planejados;
- medir média e variância por espécie/região;
- separar mutação, seleção, deriva e migração;
- usar limites biologicamente justificados;
- validar cada mecanismo com experimentos controlados.

### Etapa 6 — experimentos de longa duração

- comparar cenário base e cenários de alteração;
- fixar seed e parâmetros;
- executar várias replicações;
- registrar extinções e diversidade;
- avaliar estabilidade e desempenho;
- somente depois executar a simulação de 200.000 anos.

---

## 13. Testes necessários

### Conservação de recursos

- Estoque inicial + produção = estoque final + consumo + perdas.
- Nenhuma espécie consome mais que a oferta disponível.
- Recurso nunca fica negativo.
- Biomassa morta é contabilizada uma única vez.
- Reprodução não cria energia/biomassa sem uma fonte definida.

### Ecologia

- Produtividade responde coerentemente a água, temperatura, luz e solo.
- A seca reduz produtividade quando a água é limitante.
- A inundação pode favorecer espécies adaptadas e prejudicar outras.
- Remover uma espécie não deve gerar reintrodução oculta.
- Capacidade de suporte deve emergir de recursos e interações, não de culling arbitrário.

### Evolução

- Mesmo ambiente e seed permitem comparação reproduzível.
- Mutação sem seleção não deve ser confundida com adaptação.
- Custos metabólicos podem penalizar traços caros.
- Variância e distribuição dos traços são registradas.
- Resultados são repetidos em múltiplas seeds.

### Concorrência e ordem de atualização

Se o projeto vier a paralelizar sistemas no futuro:

- leituras devem usar snapshots imutáveis;
- cada worker deve escrever em buffers próprios;
- reduções devem ser consolidadas em uma fase determinística;
- nenhuma entidade ou estoque compartilhado pode receber escritas concorrentes sem mecanismo explícito;
- resultados devem ser independentes da ordem de iteração.

---

## 14. Licença e reutilização

O repositório contém licença **MIT**. Ela permite reutilização, modificação e distribuição, inclusive comercial, desde que o aviso de copyright e a licença sejam incluídos nas cópias ou partes substanciais do software.

Mesmo com licença permissiva, a recomendação para este estudo é implementar independentemente as ideias gerais e evitar copiar código sem necessidade. Se algum trecho for reutilizado no futuro, preservar a atribuição e incluir o aviso MIT correspondente.

---

## 15. Conclusão

EcoSim é uma referência prática para organizar um ecossistema visual com alimentação, energia, reprodução, genética e comportamento. Seu valor principal para nosso projeto é reforçar que a evolução só faz sentido quando está conectada a recursos limitados e a custos ecológicos.

O projeto também mostra o perigo de estabilizar artificialmente populações e de paralelizar interações que compartilham estado. Para o Evolution Simulator, devemos preservar o modelo agregado e a arquitetura ambiental já escolhida, fortalecer a contabilidade de recursos e testar os processos antes de executar simulações de centenas de milhares de anos.

**Nenhum arquivo de código do Evolution Simulator foi alterado durante este estudo.**
