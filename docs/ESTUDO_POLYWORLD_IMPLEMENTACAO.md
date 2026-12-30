# Estudo Polyworld — diagnóstico e plano de aplicação

**Projeto estudado:** [polyworld/polyworld](https://github.com/polyworld/polyworld)  
**Revisão analisada:** árvore Git `99debe8c40fd9f8e58eaae49bb86a68fd1af3703` (branch master consultada durante o estudo).  
**Escopo:** leitura de documentação, código C++, configurações de mundo e artigos associados.  
**Regra deste estudo:** nenhuma alteração no código do Evolution Simulator.

---

## 1. Resumo executivo

Polyworld é um ecossistema artificial de organismos individuais. Cada organismo possui genoma, metabolismo, energia, idade, corpo, sensores e cérebro neural. A visão do ambiente é convertida em sinais para uma rede neural; as saídas dessa rede controlam comportamentos primitivos. Alimentação, combate, reprodução, movimento e aprendizagem interagem com os custos energéticos e com os recursos disponíveis.

A contribuição mais importante para o Evolution Simulator não é importar organismos individuais ou redes neurais. É compreender como **custos, recursos limitados, diferenças metabólicas, reprodução, herança e pressão ambiental podem produzir seleção sem uma função externa de fitness**.

### Veredito

| Mecanismo | Decisão |
|---|---|
| Balanço energético e custos de atividade | Adaptar conceitualmente |
| Recursos com diferentes qualidades nutricionais | Estudar para etapa ecológica futura |
| Especialização metabólica e dietas | Adaptar com cautela |
| Reprodução com herança e mutação | Aproveitar princípios já estudados em ALIEN/AVIDA |
| Linhagens e estatísticas genéticas | Adaptar ao modelo agregado |
| Compatibilidade reprodutiva por distância genética | Experimento futuro, não implementar agora |
| Redes neurais individuais | Não importar |
| Visão por renderização para cada organismo | Não importar |
| Comportamentos individuais emergentes | Fora do escopo do motor populacional atual |
| Predação individual e combate | Não importar a implementação |
| Ferramentas de análise de população e genoma | Estudar/adaptar os indicadores |

---

## 2. Fontes e arquivos examinados

### Repositório

- [Polyworld — GitHub](https://github.com/polyworld/polyworld)
- [README](https://github.com/polyworld/polyworld/blob/master/README.md)
- [Documentação Wiki](https://github.com/polyworld/polyworld/wiki)

### Código consultado

- `src/library/agent/agent.cc`: ciclo de vida, criação do sistema nervoso, visão, atualização corporal, alimentação, reprodução e custos energéticos.
- `src/library/agent/Metabolism.cc`: definições de metabolismo e seleção metabólica.
- `src/library/agent/Retina.cc`: conversão da imagem visual em canais de entrada.
- `src/library/brain/groups/GroupsBrain.cc`: construção de redes neurais em grupos.
- `src/library/genome/Genome.cc`: mutação, recombinação, distância genética e probabilidade de acasalamento.
- `src/library/genome/groups/GroupsGenome.cc`: parâmetros genéticos de grupos neurais e conexões.
- `src/library/environment/FoodPatch.cc` e `food.cc`: geração de alimento, energia disponível e consumo.
- `src/library/environment/Energy.cc`: energia multicomponente, polaridade, multiplicadores e limites.
- `src/library/sim/Simulation.cc`: atualização de agentes, interação, reprodução e controles populacionais.
- `src/library/sim/GeneStats.cc`: média e desvio-padrão de genes na população.
- `src/library/utils/RandomNumberGenerator.cc`: geradores aleatórios globais e locais.

### Documentação interna consultada

- `docs/brain_anatomy.txt`
- `docs/brain_function.txt`
- `docs/genes.txt`
- `docs/NOTES.txt`
- `docs/51.wf` (configuração histórica de mundo; seus números não são parâmetros recomendados).

### Literatura complementar

- Yaeger, *Computational Genetics, Physiology, Metabolism, Neural Systems, Learning, Vision, and Behavior or PolyWorld: Life in a New Context* — [texto em PDF](https://shinyverse.org/al4ai/papers/Yaeger.Polyworld.pdf).
- *How evolution guides complexity* — [PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC2801533/).
- Williams & Yaeger, *Evolution of Neural Dynamics in an Ecological Model* (2017) — [DOI](https://doi.org/10.3390/geosciences7030049).
- *Digital Evolution for Ecology Research: A Review* (2021), seção Polyworld — [Frontiers](https://www.frontiersin.org/journals/ecology-and-evolution/articles/10.3389/fevo.2021.750779/full).

---

## 3. Arquitetura do Polyworld

O sistema é centrado em agentes individuais. O mundo contém alimento, barreiras e organismos. Cada organismo executa um ciclo de percepção, processamento neural e ação.

### 3.1 Ciclo de um organismo

Em termos conceituais:

1. Atualizar a percepção visual do organismo.
2. Renderizar o ambiente a partir da perspectiva do organismo.
3. Converter pixels em sinais de entrada (canais vermelho, verde e azul).
4. Atualizar a rede neural.
5. Interpretar as saídas como comportamentos.
6. Mover o corpo e executar interações.
7. Calcular o gasto energético das ações.
8. Consumir alimento, receber energia ou sofrer dano.
9. Verificar sobrevivência, idade e possibilidade de reprodução.

O código de `TSimulation::UpdateAgents()` percorre os agentes, atualizando visão, cérebro e corpo. Há também uma variante que paraleliza o processamento neural quando a geometria do passo permite, mas o próprio código comenta que a atualização sequencial altera o mundo enquanto os agentes são processados.

### 3.2 Sensores e saídas

Entradas possíveis incluem:

- visão por canais de cor;
- energia interna;
- sinal aleatório;
- velocidade;
- tempo desde o último acasalamento;
- estado de transporte/carga, em configurações que habilitam esses recursos.

Saídas possíveis incluem:

- comer;
- acasalar;
- lutar;
- velocidade/movimento;
- direção/giro;
- foco visual;
- iluminação/sinalização;
- dar energia;
- carregar ou soltar objetos, em configurações específicas.

A arquitetura pode variar conforme os parâmetros do mundo. Não é uma lista fixa de comportamentos complexos: são controles básicos dos quais estratégias podem emergir.

### 3.3 Redes neurais

O Polyworld moderno inclui arquiteturas neurais configuráveis por grupos. O genoma pode determinar, entre outras propriedades:

- quantidade de grupos internos;
- quantidades de neurônios excitatórios e inibitórios;
- densidade de conexões;
- distorção topológica;
- taxas de aprendizagem;
- parâmetros de neurônios, dependendo do modelo selecionado.

A literatura descreve neurônios de taxa de disparo, aprendizagem Hebbiana e também experimentos com modelos de neurônios pulsados. A arquitetura neural pode evoluir, enquanto pesos sinápticos podem ser modificados durante a vida.

**Limitação para nosso projeto:** cada organismo exige estado neural e processamento sensorial. Isso é incompatível com a escolha atual de populações agregadas por espécie/região e com a meta de simular 200.000 anos em tempo limitado.

---

## 4. Energia, metabolismo e seleção natural

### 4.1 Energia não é apenas uma barra

O Polyworld possui uma estrutura de energia multicomponente. A classe `Energy` suporta:

- vários tipos de energia/nutrientes;
- polaridade positiva ou negativa;
- multiplicadores de consumo;
- limites mínimos e máximos;
- cálculo de excedentes e perdas.

A combinação da polaridade do organismo com a polaridade do alimento define se determinado componente pode ser aproveitado ou se representa um custo. Os multiplicadores permitem que diferentes organismos obtenham retornos distintos do mesmo alimento.

A classe `Metabolism` organiza definições metabólicas, incluindo polaridade, multiplicadores de alimentação, variação energética e idade mínima para comer.

### 4.2 Custo das ações

Em `agent::UpdateBody()`, o gasto energético considera, conforme a configuração:

- alimentação;
- reprodução;
- luta;
- movimento;
- giro;
- atividade neural;
- drenagem fixa;
- iluminação;
- transferência de energia;
- transporte de objetos ou organismos;
- força e idade do agente.

O sistema também inclui custos ligados a tamanho, velocidade e parâmetros fisiológicos.

Isso cria trade-offs: uma característica que melhora uma capacidade pode aumentar o gasto energético ou reduzir outra vantagem.

### 4.3 Seleção sem fitness explícito

O mecanismo ecológico fundamental é o acesso à energia. Um organismo que gasta mais do que consegue obter perde energia e pode morrer. Um organismo que encontra alimento, evita danos e consegue reproduzir transmite suas características.

O Polyworld também contém uma métrica heurística de fitness e mecanismos de controle de população usados em certos experimentos. As notas internas do projeto mostram que esses mecanismos podem contaminar experimentos que pretendem medir seleção natural. Portanto, não se deve confundir toda funcionalidade do simulador com seleção puramente emergente.

**Lição:** no Evolution Simulator, a aptidão deve emergir primariamente do desempenho ecológico e reprodutivo. Qualquer mecanismo artificial de resgate populacional precisa ser explícito, isolado e desativável em experimentos.

---

## 5. Alimentação, especialização e predação

### 5.1 Alimento como recurso finito

Cada objeto alimentar possui energia. Ao comer, o organismo solicita uma quantidade, limitada pela energia restante no alimento e pela capacidade de armazenamento do organismo. O alimento perde a energia consumida.

Os pontos de alimento são criados por patches, com limites de quantidade, distribuição espacial, taxa de crescimento e possibilidade de ativação/desativação dinâmica.

### 5.2 Especialização metabólica

Os experimentos descritos pelo projeto mostram organismos com metabolismos diferentes, nos quais um tipo de alimento pode ser nutritivo para uma linhagem e prejudicial para outra. O autor relata agrupamento de organismos por metabolismo e padrões de acasalamento associados a esses grupos.

Isso é especialmente interessante para o nosso simulador porque pode gerar coexistência e nichos ecológicos sem exigir que cada espécie tenha uma estratégia programada à mão.

### 5.3 Predação e carcaças

O combate pode causar dano e permitir que organismos obtenham energia de outros organismos. Quando um organismo morre, seu corpo pode ser convertido em alimento, fechando parte do ciclo de nutrientes.

**O que adaptar:** no futuro, testar recursos alimentares com composição nutricional, toxicidade e compatibilidade por espécie. A decomposição e reciclagem de biomassa podem conectar mortalidade, detritos, solo e produtividade.

**O que não adaptar:** o sistema de combate e consumo individual de agentes. Nosso modelo deve continuar representando relações tróficas por taxas populacionais e disponibilidade de recursos.

---

## 6. Reprodução, genética e especiação

### 6.1 Reprodução sexual

No caminho de reprodução examinado em `Simulation.cc`, dois progenitores são selecionados. O descendente recebe um genoma produzido por `Genome::crossover()`, passa pela inicialização de metabolismo e corpo, e recebe energia transferida pelos progenitores.

O custo de reprodução é descontado dos pais. O sistema também considera limiar de energia, intervalo entre reproduções e condições de interação.

### 6.2 Recombinação e mutação

O código de `Genome::crossover()`:

1. escolhe a quantidade de pontos de recombinação a partir de um dos progenitores;
2. determina pontos de crossover;
3. copia segmentos alternados dos dois genomas;
4. aplica mutação ao descendente quando habilitada.

A mutação pode operar em bits ou bytes, conforme a configuração genética. Na modalidade por bits, cada bit tem uma chance de inversão. Na modalidade por bytes, o valor sofre perturbação gaussiana e é limitado ao intervalo de byte.

A taxa de mutação é herdável e consultada no genoma. Esses detalhes são específicos da codificação do Polyworld; não devem ser transplantados diretamente para nossos traços contínuos.

### 6.3 Compatibilidade genética

A função `Genome::mateProbability()` usa a distância genética entre os genomas e parâmetros de inclinação para determinar a probabilidade de acasalamento. Em princípio, isso pode reduzir cruzamentos entre linhagens muito divergentes.

É uma inspiração para especiação, mas não há justificativa para ativá-la antes de existir uma representação genética populacional validada.

### 6.4 Estatísticas de genes

`GeneStats` cria um snapshot dos agentes vivos e calcula soma, soma dos quadrados, média e desvio-padrão de cada gene. O snapshot evita que nascimentos e mortes durante o cálculo paralelo alterem o conjunto analisado.

**Aplicação direta de conceito:** o Evolution Simulator já trabalha com média e variância regional. O princípio de medir a distribuição dos traços é valioso. Precisamos manter estatísticas estáveis, reproduzíveis e bem definidas para cada espécie/região.

---

## 7. Experimentos e resultados emergentes

As notas `docs/NOTES.txt` são particularmente úteis porque registram tentativas que não deram certo, não apenas resultados positivos.

### 7.1 Recursos dinâmicos

O projeto experimentou patches alimentares que mudavam de localização em ciclos. Alguns organismos evoluíram a migração até os patches; outros encontraram uma estratégia de esperar o alimento retornar à sua região.

O resultado é uma lição importante: uma mudança ambiental não garante a evolução do comportamento desejado. O organismo pode encontrar uma solução alternativa mais barata.

### 7.2 Barreiras e gargalos populacionais

Experimentos com barreiras foram usados para tornar o acesso ao alimento mais difícil e estimular estratégias mais complexas. Algumas configurações produziram quedas populacionais severas e soluções indesejadas, incluindo populações que sobreviviam graças a vantagens artificiais de baixa população.

### 7.3 Suavização da dificuldade

O projeto também descreve parâmetros condicionais que aumentam a dificuldade somente quando a população permanece estável ou cresce. Isso é uma forma de tornar a paisagem de seleção menos abrupta.

**Recomendação:** não usar dificuldade adaptativa como parte do ecossistema base. Se um dia for estudada, deve ser um protocolo experimental separado, registrado e desligável. Caso contrário, o ambiente deixa de representar uma pressão ecológica fixa e passa a responder ao sucesso dos organismos.

### 7.4 Controles experimentais

Para testar uma hipótese, o Polyworld oferece exemplos de:

- sementes aleatórias;
- arquivos de configuração de mundo;
- população inicial e limites populacionais;
- frequências de registro;
- estatísticas de genes;
- séries temporais de população e alimentação;
- ferramentas para analisar genomas, redes neurais e complexidade.

A lição mais útil é comparar experimentos com condições iniciais equivalentes, variando um fator por vez e repetindo com várias seeds.

---

## 8. Comparação com o Evolution Simulator

### 8.1 Diferenças fundamentais

| Dimensão | Polyworld | Evolution Simulator |
|---|---|---|
| Unidade biológica | Organismo individual | População agregada por espécie/região |
| Ambiente | Mundo 2D com alimento e barreiras | Grade ambiental com terreno, clima e hidrologia |
| Percepção | Visão individual por renderização | Variáveis ambientais agregadas |
| Comportamento | Rede neural individual | Dinâmica populacional e ecológica |
| Genética | Genoma detalhado, incluindo arquitetura neural | Quatro traços contínuos planejados |
| Reprodução | Sexual, com crossover e mutação | Evolução populacional agregada |
| Energia | Metabolismo individual | Dinâmica populacional simplificada a aprofundar |
| Seleção | Sobrevivência e reprodução de agentes | Crescimento, mortalidade, competição e migração |
| Tempo | Passos de simulação por agente | Motor ambiental horário e motor de longo prazo anual |
| Objetivo | Evolução aberta de comportamentos e cognição | Ecologia e evolução de espécies em ambiente regional |

### 8.2 O que já temos

O estado consultado do Evolution Simulator confirma:

- motor ambiental horário independente da interface;
- relógio, ciclo solar, temperatura e hidrologia básica;
- grade espacial e variáveis de água em milímetros por célula;
- motor de longo prazo separado, com 64 regiões;
- dez espécies planejadas/representadas no protótipo populacional;
- quatro características: temperatura ideal, tolerância à seca, resistência à Fuligem Mística e tamanho;
- patógenos fictícios no protótipo de longo prazo;
- integração entre motor horário e motor de longo prazo ainda pendente.

### 8.3 Lacuna principal revelada pelo Polyworld

O Polyworld evidencia a importância de uma contabilidade coerente entre:

- recursos disponíveis;
- consumo;
- custos metabólicos;
- crescimento;
- mortalidade;
- reprodução;
- transferência e reciclagem de biomassa.

No nosso projeto, essa contabilidade deve ser construída primeiro sobre as populações agregadas e sobre os recursos ambientais reais. Não devemos adicionar uma camada de indivíduos antes de provar que a dinâmica agregada é estável e coerente.

---

## 9. Recomendações para o Evolution Simulator

### Prioridade A — conceitos a incorporar no planejamento

1. **Trade-offs explícitos:** cada traço evolutivo deve ter benefícios e custos. Tamanho, por exemplo, não deve ser vantagem gratuita.
2. **Orçamento energético/ecológico:** separar recurso produzido, recurso consumido, recurso perdido e biomassa reciclada.
3. **Especialização alimentar:** permitir, futuramente, que espécies aproveitem recursos com eficiências diferentes.
4. **Estatísticas de distribuição:** manter média, variância e, quando necessário, limites ou quantis dos traços por espécie/região.
5. **Experimentos controlados:** seeds registradas, controles, replicações e parâmetros fixados por experimento.
6. **Linhagens rastreáveis:** registrar origem, divergência, persistência e extinção sem introduzir populações artificiais de resgate.

### Prioridade B — avaliar após integração ambiental

1. Nutrientes ou recursos com múltiplos componentes.
2. Toxicidade e resistência específicas por espécie.
3. Detritos e carcaças como fontes de nutrientes.
4. Especialização de nicho e competição por recursos.
5. Compatibilidade reprodutiva baseada em distância entre distribuições de traços, somente após validar a evolução básica.

### Não implementar no momento

- redes neurais individuais;
- visão por renderização para cada criatura;
- genomas estruturais complexos;
- agentes individuais para as dez espécies;
- combate individual;
- comportamento de grupo emergente;
- aprendizagem Hebbiana;
- algoritmo de resgate populacional ou fitness heurístico do Polyworld.

---

## 10. Plano de implementação sugerido

Este plano é uma recomendação para o roadmap, não uma autorização para alterar o código agora.

### Etapa 1 — consolidar métricas populacionais

- Registrar média e variância dos quatro traços por espécie/região.
- Registrar nascimentos, mortes, migração e extinções.
- Registrar disponibilidade e consumo de recursos por espécie.
- Validar conservação dos recursos no modelo agregado.

### Etapa 2 — explicitar custos e benefícios

- Definir custos de manutenção por espécie.
- Relacionar tamanho e demais traços a custos e benefícios justificáveis.
- Evitar que um traço aumente crescimento sem uma pressão ou custo correspondente.
- Criar testes de regressão para cenários controlados.

### Etapa 3 — melhorar competição por recursos

- Medir recurso disponível antes do consumo.
- Calcular demanda por espécie.
- Aplicar consumo de forma determinística e independente da ordem de iteração.
- Impedir consumo duplicado do mesmo estoque.
- Registrar excedente, déficit e perdas.

### Etapa 4 — testar especialização metabólica

Somente após as etapas anteriores:

- definir tipos de recurso;
- definir eficiência de aproveitamento por espécie;
- definir custos de recursos incompatíveis ou tóxicos;
- testar coexistência e exclusão competitiva;
- repetir experimentos com várias seeds.

### Etapa 5 — reciclagem de biomassa

- Converter parte da biomassa morta em detritos;
- definir decomposição e disponibilidade temporal;
- conectar detritos à produtividade e às cadeias alimentares;
- validar balanço de massa.

### Etapa 6 — experimentos de longo prazo

- Comparar cenário base com cenários de especialização;
- manter ambiente e parâmetros idênticos entre controles;
- registrar seeds e parâmetros;
- avaliar persistência, diversidade, variância genética e estabilidade;
- só então executar simulações longas de 200.000 anos.

---

## 11. Testes necessários

### Testes de contabilidade

- Recurso inicial = recurso final + consumo + perdas, dentro da tolerância numérica.
- Nenhuma população consome mais recurso do que está disponível.
- Recurso negativo nunca aparece.
- Biomassa morta é contabilizada uma única vez.
- Custos e benefícios de traços são aplicados de forma consistente.

### Testes de seleção

- Um traço vantajoso sob uma condição ambiental deve aumentar sua frequência sob condições controladas, se o mecanismo implementado prevê isso.
- Um traço custoso sem benefício deve ser penalizado quando o custo é relevante.
- Mudança de ambiente deve alterar resultados de modo coerente com a hipótese testada.
- Não deve existir recompensa artificial por baixa população, salvo experimento explicitamente configurado.

### Testes de reprodutibilidade

- Mesma seed e parâmetros produzem a mesma série temporal.
- Alterar uma única variável produz uma diferença rastreável.
- Ordem de iteração não deve alterar o resultado agregado.
- Resultados devem ser comparados em várias seeds, não em uma execução isolada.

### Testes de desempenho

- Medir tempo por ano e por região.
- Medir custo de cada sistema separadamente.
- Verificar alocação de arrays temporários no ciclo anual.
- Manter o objetivo de desempenho de 200.000 anos como benchmark, não como pressuposto.

---

## 12. Licença e reutilização

O repositório consultado contém **Apple Public Source License 2.0 (APSL-2.0)** em `LICENSE.txt`. A licença tem condições específicas para modificações e distribuição externa, incluindo disponibilização do código-fonte de modificações externamente implantadas.

A recomendação é **não copiar trechos de código do Polyworld** para o Evolution Simulator. Podemos estudar e implementar independentemente ideias e algoritmos gerais, mantendo o registro da fonte conceitual. Qualquer reutilização literal futura deve passar por revisão de licença e compatibilidade com a licença escolhida para o nosso repositório.

---

## 13. Conclusão

Polyworld demonstra como comportamentos e estratégias podem emergir de regras simples quando organismos precisam equilibrar energia, alimento, reprodução e sobrevivência. Para o Evolution Simulator, o aprendizado mais valioso é reforçar a coerência ecológica e os trade-offs evolutivos.

A arquitetura atual de populações agregadas continua sendo a escolha correta para a escala pretendida. O caminho recomendado é aperfeiçoar contabilidade de recursos, competição, custos dos traços, linhagens e experimentos reproduzíveis. Redes neurais e agentes individuais devem permanecer fora do escopo atual.

**Nenhum arquivo de código do Evolution Simulator foi alterado durante este estudo.**
