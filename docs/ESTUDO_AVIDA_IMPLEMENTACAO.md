# Estudo Avida — recomendações para o Evolution Simulator

**Estudo:** 3/7 da sequência de projetos de vida artificial  
**Repositório analisado:** https://github.com/devosoft/avida  
**Branch/revisão de referência:** `master`, código consultado na revisão `47f13dadb547fcf10f620ace60247f38b30b8b16` (arquivos de configuração e código-fonte).  
**Repositório-alvo:** https://github.com/rtmazzeo/life_simulation  
**Escopo:** estudo e proposta de implementação. **Nenhum arquivo de código do Evolution Simulator foi alterado.**

---

## 1. Resumo executivo

Avida é uma plataforma de evolução digital: organismos são programas auto-replicantes executados por uma CPU virtual. A sequência de instruções é o genoma; a execução determina o comportamento; a cópia do genoma durante a reprodução pode introduzir mutações. Os organismos competem por espaço populacional e tempo de CPU, e em ambientes configurados também podem competir por recursos associados a tarefas.

A contribuição mais útil para o Evolution Simulator não é importar genomas digitais, CPUs virtuais ou instruções. É aproveitar a disciplina experimental e alguns mecanismos gerais:

1. **Variação herdável associada à reprodução:** a mutação surge na transmissão entre gerações, não como uma deriva direcional aplicada automaticamente a cada ano.
2. **Seleção emergente:** diferenças de sucesso reprodutivo surgem da interação entre organismo, ambiente, recursos limitados e competidores.
3. **Competição por recursos espacializados:** recursos podem ter distribuição, reposição, consumo, difusão, gravidade e decaimento independentes.
4. **Demografia e espaço explícitos:** a forma como o descendente ocupa uma célula altera dispersão, competição local e deriva genética.
5. **Experimentos controlados e rastreáveis:** sementes, parâmetros, controles, estatísticas e histórico de linhagens fazem parte do modelo, não são acessórios.

Avida foi concebido para evolução de programas digitais. Seus mecanismos não são automaticamente modelos biologicamente realistas. A adaptação deve preservar o escopo ecológico do nosso projeto e ser validada com experimentos próprios.

## 2. Como Avida funciona

### 2.1 Genótipo e fenótipo

Um organismo Avida possui uma sequência linear/circular de instruções, memória, registradores/pilhas e uma CPU virtual. A CPU executa as instruções do genoma. O conjunto de instruções permite operações matemáticas, manipulação de memória, controle de fluxo, entrada/saída e cópia/divisão.

O genoma contém as operações necessárias à sua própria reprodução. O fenótipo emerge da execução do programa, em vez de ser calculado apenas a partir de uma lista fixa de atributos.

**O que isso significa:** Avida possui um mapeamento genótipo-fenótipo operacional e potencialmente complexo. Uma mutação pode mudar o comportamento executado, inclusive a capacidade de reprodução, e não apenas deslocar um número de atributo.

**Limite da analogia:** as dez espécies do Evolution Simulator já possuem ecologia, dieta, fisiologia e características contínuas explicitamente modeladas. Criar uma linguagem de instruções ou uma CPU virtual seria um subsistema de enorme custo e não resolveria uma necessidade atual do projeto.

### 2.2 Reprodução e mutação

O organismo executa instruções que alocam espaço, copiam o genoma e dividem. A cópia pode sofrer mutações. Avida separa várias classes e momentos de mutação:

- substituição durante a cópia (`COPY_MUT_PROB`);
- inserção durante a cópia (`COPY_INS_PROB`);
- deleção durante a cópia (`COPY_DEL_PROB`);
- mutações uniformes que escolhem entre classes;
- mutações por posição ou durante a divisão;
- mutações que alteram a própria taxa de mutação, se habilitadas.

A configuração padrão consultada define `COPY_MUT_PROB = 0.0075` por cópia, enquanto inserção e deleção por cópia aparecem zeradas no arquivo-base. Isso é uma configuração de referência do Avida, **não uma taxa a ser copiada** para espécies reais ou para nosso modelo abstrato.

A mutação durante a cópia é especialmente importante: a variação é herdável e aparece na descendência. A seleção atua depois, por diferenças de desempenho e reprodução.

### 2.3 Competição e aptidão implícita

Avida não precisa escolher sempre o organismo com maior pontuação externa. Organismos que replicam mais rapidamente podem produzir mais descendentes e ocupar mais células. A competição por tempo de CPU e espaço populacional gera diferenças de sucesso reprodutivo.

Em ambientes com tarefas recompensadas, organismos podem obter bônus/recursos por realizar operações específicas. Quando os recursos são limitados, o consumo de um organismo reduz o benefício disponível aos demais. Isso pode gerar seleção dependente da frequência: uma estratégia vantajosa quando rara pode perder vantagem quando se torna comum.

A aptidão observada é contextual: depende do ambiente, da comunidade e das regras de reprodução.

### 2.4 Espaço, vizinhança e substituição

Avida permite diferentes topologias, incluindo grade limitada, toroidal, população totalmente conectada e redes. O arquivo de configuração consultado define `WORLD_X`, `WORLD_Y` e `WORLD_GEOMETRY`.

O posicionamento do descendente é configurável por `BIRTH_METHOD`. As opções incluem substituição aleatória na vizinhança, indivíduo mais velho, maior mérito, população inteira, deme, célula enfrentada pelo progenitor ou outras regras. `PREFER_EMPTY` pode priorizar células vazias.

Isso é relevante porque o nascimento não é apenas um incremento numérico da população: ele define quem é substituído, onde o descendente aparece e como a população se mistura espacialmente.

### 2.5 Recursos espaciais

O código `cResourceCount.cc` mantém recursos globais ou espaciais e configura quantidade inicial, reposição (`inflow`), decaimento, geometria e difusão. O código `FlowMatter` em `cResourceCount.cc` calcula redistribuição entre células a partir de diferenças de quantidade, difusão e componentes direcionais descritos como gravidade. O estado é atualizado por deltas para evitar que a ordem de visita altere diretamente todos os fluxos no mesmo subpasso.

O Avida também possui `cSpatialResCount.cc`, que trata aspectos espaciais adicionais, como difusão e gravidade por eixo.

A ideia transferível é modelar cada recurso com regras explícitas e separadas:
- estoque inicial;
- entrada/reposição;
- consumo;
- perda/decaimento;
- transporte espacial;
- limites e condições de habitat.

Não se deve copiar as equações ou constantes do Avida para água, biomassa ou Fuligem Mística sem adaptar unidades e validar conservação.

### 2.6 Controle experimental e estatísticas

Avida é uma plataforma de pesquisa, não apenas uma simulação visual. Configurações de experimento controlam sementes, população, topologia, mutação, reprodução, recursos, ambiente e estatísticas. A plataforma oferece ferramentas para observar genótipos, fenótipos, linhagens, taxas de reprodução, tarefas e mudanças ao longo das gerações.

A consequência prática para nosso projeto é clara: todo resultado de longa duração deve ser reproduzível e explicável por parâmetros e eventos registrados.

## 3. Comparação com o Evolution Simulator

O diagnóstico abaixo foi feito no código disponível no repositório-alvo durante este estudo.

| Tema | Avida | Evolution Simulator atual | Leitura |
|---|---|---|---|
| Unidade biológica | Programa individual com genoma de instruções e CPU virtual | População por espécie/região, com médias de quatro características | Não importar CPU/genoma digital |
| Hereditariedade | Cópia do genoma na reprodução | Características médias herdáveis por região/linhagem | Melhorar a representação da transmissão sem abandonar o modelo populacional |
| Mutação | Erro probabilístico de cópia, com classes configuráveis | `_evolve()` desloca médias por gradientes de aptidão e adiciona deriva aleatória | Revisar a separação entre seleção e mutação |
| Seleção | Sucesso reprodutivo relativo emerge da competição | Crescimento, mortalidade, predação e competição produzem mudanças populacionais; evolução também usa gradientes explícitos | Dar prioridade à seleção demográfica emergente |
| Recursos | Recursos globais/espaciais, consumo, inflow, decay e difusão | Estoques ecológicos simplificados por região (algas, detritos, sementes) e água/fuligem como fatores ambientais | Evoluir estoques ecológicos apenas quando houver pergunta e balanço definidos |
| Espaço | Grade e regras de substituição configuráveis | Grade regional 8×8, vizinhança ortogonal, migração | Melhorar regras de dispersão/colonização com testes |
| Linhagens | Histórico de genótipos e relações de descendência | IDs de linhagem, ancestral, nascimento, extinção e divisão por divergência de traços | Aumentar rastreabilidade, sem criar genomas digitais |
| Experimentos | Configuração, sementes, controles e estatísticas detalhadas | Semente e testes existentes, com relatórios e calibração ainda em evolução | Formalizar protocolo experimental e exportação |

### 3.1 Particularidades do código atual

- `longtime/long_sim.gd` representa cada espécie em cada região por uma biomassa/população e quatro valores médios: temperatura ótima, tolerância à seca, resistência à fuligem e tamanho.
- `Species.GENERATIONS` define uma escala de gerações por ano diferente para cada espécie.
- `_region_step()` atualiza a ecologia: desempenho ambiental, estoques de alimento, predação, crescimento, mortalidade e competição.
- `_evolve()` atualiza as médias de características usando gradientes calculados a partir do ambiente e da pressão ecológica, além de ruído de deriva que depende de gerações, mutação e tamanho populacional.
- `_migrate()` transfere população e características entre regiões vizinhas; a regra atual impede que uma linhagem diferente invada uma região já ocupada pela espécie.
- `_update_lineages()` cria novas linhagens quando a divergência de características ultrapassa um limiar e existe um agrupamento regional suficiente.
- `Species` define dez espécies, dietas, taxas ecológicas e limites de tamanho. Os valores estão documentados no código como parâmetros do modelo, não medições biológicas.

O sistema atual é uma aproximação populacional. Não possui indivíduos com genomas explícitos nem eventos de nascimento individuais. Portanto, um algoritmo de mutação de genoma por cópia não pode ser simplesmente inserido em `_evolve()`.

## 4. O que vale adaptar

### 4.1 Prioridade alta — mutação separada da seleção

Hoje, `_evolve()` desloca a média na direção indicada por gradientes de aptidão e adiciona ruído aleatório. Isso é uma aproximação de resposta evolutiva, mas mistura três processos conceitualmente distintos:

1. **Seleção:** alteração da composição da população porque variantes têm sucesso reprodutivo diferente.
2. **Mutação:** surgimento de novas variantes herdáveis.
3. **Deriva:** flutuação aleatória da frequência de variantes, especialmente em populações pequenas.

Avida reforça a importância de separar esses processos.

**Proposta:** em uma etapa futura, manter a população agregada, mas representar a distribuição de características com média e variância (e, se necessário, poucos momentos adicionais). Aplicar mutação como aumento controlado da variância e/ou introdução de variantes na descendência; aplicar seleção pela contribuição reprodutiva diferencial das variantes; aplicar deriva como ruído de amostragem dependente do tamanho efetivo da população.

Não substituir imediatamente a equação atual. Primeiro criar um experimento comparativo com o modelo atual como controle.

### 4.2 Prioridade alta — seleção dependente da disponibilidade de recursos

Avida demonstra que a competição por um recurso limitado pode produzir seleção sem atribuir uma nota arbitrária a cada organismo.

No Evolution Simulator, o crescimento já depende de alimento, predação, água, temperatura, fuligem e competição interna. A direção recomendada é fortalecer a consistência desse mecanismo, não adicionar um valor geral de fitness.

**Proposta:** para cada recurso ecológico que vier a ser modelado explicitamente:
- definir estoque por região;
- definir produção/reposição;
- definir consumo por espécie e estágio;
- definir perdas;
- limitar o consumo ao estoque disponível;
- registrar balanço e déficit;
- deixar que a limitação altere crescimento, sobrevivência e reprodução.

Isso deve ser feito apenas após especificar o significado ecológico e as unidades do recurso. Não criar um estoque genérico duplicando as variáveis de água, biomassa, algas, detritos ou sementes.

### 4.3 Prioridade média — competição espacial e dispersão

Avida mostra que regras de posicionamento de descendentes alteram o resultado evolutivo. Nosso `_migrate()` já possui uma grade e vizinhança, mas a migração atual é uma transferência agregada e aleatória.

**Proposta:** avaliar futuramente:
- dispersão condicionada à densidade local;
- colonização de regiões vazias;
- limitação de dispersão por barreiras ambientais;
- competição local por espaço/capacidade;
- mortalidade ou substituição local quando a capacidade regional é excedida.

A regra atual de impedir a entrada de linhagens diferentes em regiões ocupadas deve ser tratada como hipótese de modelo, não como verdade ecológica. Testar alternativas em controles separados antes de mudar a regra.

### 4.4 Prioridade média — estatísticas de linhagem e experimentos

Avida é especialmente forte em observabilidade experimental.

**Proposta:** expandir os relatórios do motor de longo prazo para registrar:
- população/biomassa por espécie e região;
- média e variância dos quatro traços;
- tamanho populacional efetivo aproximado;
- eventos de mutação e intensidade acumulada;
- taxa de crescimento e mortalidade;
- nascimentos, extinções e colonizações;
- linhagem ancestral e descendentes;
- diversidade de linhagens e divergência entre elas;
- parâmetros, seed, versão do código e configuração do bioma.

A coleta deve ser configurável para não comprometer o desempenho de execuções de 200.000 anos. Eventos raros podem ser registrados individualmente; séries contínuas podem ser amostradas em intervalos.

## 5. O que não devemos importar

| Recurso do Avida | Decisão | Motivo |
|---|---|---|
| Genoma como programa de instruções | Não importar | Não corresponde à arquitetura populacional atual nem às necessidades das espécies |
| CPU virtual por organismo | Não importar | Custo elevado sem benefício ecológico proporcional |
| Tarefas lógicas recompensadas | Não importar literalmente | É um mecanismo de evolução digital, não uma função ecológica |
| Mérito baseado em velocidade de execução | Não importar | Tempo de CPU não equivale a aptidão biológica |
| Substituição de células a cada nascimento | Não copiar diretamente | Nosso modelo usa biomassa regional contínua, não indivíduos discretos |
| Parasitas digitais e múltiplas CPUs | Não importar | Patógenos já possuem um modelo epidemiológico próprio; integração deve permanecer ecológica |
| Taxas de mutação padrão do Avida | Não copiar | Foram calibradas para genomas digitais e protocolos específicos |
| Topologias de rede arbitrárias | Não priorizar | A grade ambiental e a hidrologia física são a prioridade espacial atual |

## 6. Plano proposto de implementação

As etapas abaixo são propostas para avaliação futura. Não autorizam alterar a ordem de desenvolvimento já aprovada em `docs/DECISOES.md`.

### Etapa A — protocolo de referência (sem alterar o modelo)

1. Fixar uma configuração e uma seed de referência.
2. Executar o modelo atual e exportar séries anuais.
3. Repetir com várias seeds.
4. Registrar distribuição final e trajetória de populações, traços e linhagens.
5. Definir métricas de comparação.

**Critério:** produzir uma linha de base reproduzível para comparar qualquer mudança evolutiva.

### Etapa B — decomposição conceitual da evolução

1. Descrever a contribuição de seleção, mutação e deriva na equação atual.
2. Definir tamanho efetivo da população e unidades dos parâmetros.
3. Projetar uma representação de variância por traço.
4. Especificar como a mutação cria variação herdável sem gerar saltos biologicamente absurdos.
5. Definir como a seleção altera a distribuição por sucesso reprodutivo.

**Critério:** cada processo deve poder ser ligado/desligado em experimento controlado.

### Etapa C — protótipo comparativo

Criar uma implementação experimental isolada, sem substituir o modelo principal, que permita comparar:
- modelo atual;
- seleção sem mutação;
- mutação sem seleção;
- seleção + mutação;
- seleção + mutação + deriva.

Executar múltiplas seeds e comparar variância, resposta ambiental, estabilidade, extinções e diversidade de linhagens.

**Critério:** demonstrar que os mecanismos têm efeitos distinguíveis e previsíveis.

### Etapa D — competição por recursos

Somente depois da integração do ambiente físico e da definição dos recursos ecológicos:
1. especificar estoque, entrada, consumo e perdas;
2. definir transporte espacial quando necessário;
3. garantir que consumo agregado não exceda estoque;
4. testar conservação;
5. conectar disponibilidade aos processos de crescimento e reprodução.

**Critério:** balanço do recurso fecha e a limitação produz respostas ecológicas plausíveis.

### Etapa E — integração e validação

1. Integrar somente a variante que superar os controles.
2. Recalibrar por espécie, sem usar taxas do Avida.
3. repetir testes com e sem patógenos e Fuligem Mística;
4. testar estabilidade em diferentes resoluções;
5. medir custo por ano e desempenho em 200.000 anos;
6. documentar parâmetros e decisões.

**Critério:** não reduzir reprodutibilidade, estabilidade ou desempenho além dos limites definidos pelo projeto.

## 7. Testes que devem acompanhar a implementação

### Testes de mutação
- mesma seed e mesmos parâmetros produzem o mesmo resultado;
- taxa zero não cria novas variantes;
- taxa maior aumenta a variação esperada, sem garantir aumento de aptidão;
- limites dos traços são respeitados;
- mutação ocorre na transmissão/geração definida, não por atualização acidental a cada subpasso;
- mutação não altera diretamente a população total.

### Testes de seleção
- sem diferenças de sucesso reprodutivo, a seleção não desloca sistematicamente a média;
- variantes com vantagem reprodutiva persistente aumentam sua contribuição;
- uma vantagem ambiental muda quando o ambiente muda;
- seleção não deve ser confundida com deriva aleatória.

### Testes de deriva
- deriva é mais intensa em populações efetivas menores;
- deriva não possui direção adaptativa sistemática;
- populações muito grandes apresentam flutuações menores;
- sementes diferentes geram trajetórias diferentes, mas estatísticas compatíveis em conjuntos de réplicas.

### Testes ecológicos e espaciais
- consumo não ultrapassa o recurso disponível;
- recursos não se tornam negativos;
- transporte espacial conserva massa, descontadas entradas, perdas e saídas explicitamente modeladas;
- dispersão não cria biomassa/população;
- colonização respeita as regras ambientais;
- barreiras e vizinhanças produzem resultados esperados em mapas artificiais simples.

### Testes experimentais
- controles e tratamentos diferem apenas na variável investigada;
- múltiplas seeds são executadas;
- os resultados guardam commit, configuração e parâmetros;
- relatórios permitem reconstruir a trajetória de uma linhagem;
- benchmarks medem custo com e sem coleta detalhada de estatísticas.

## 8. Decisões e recomendações finais

### Recomendações aprovadas para orientar o planejamento

1. Manter as dez espécies e a representação populacional regional.
2. Não implementar genomas digitais nem CPUs virtuais.
3. Preservar a seleção ecológica baseada em recursos, ambiente, competição e reprodução.
4. Separar conceitualmente seleção, mutação e deriva antes de reformular `_evolve()`.
5. Usar múltiplas seeds, controles e relatórios como requisito científico.
6. Tratar competição espacial e regras de colonização como hipóteses testáveis.
7. Não adicionar recursos ecológicos duplicados antes da integração ambiental.

### Questões ainda abertas

- A distribuição de cada traço será representada por média/variância ou por poucos grupos de variantes?
- Qual aproximação de tamanho efetivo é defensável para cada espécie?
- A mutação deve ser implementada como variância herdável, coortes de variantes ou outro método agregado?
- Qual a periodicidade adequada para eventos evolutivos de espécies com gerações muito diferentes?
- A competição por espaço deve atuar na biomassa regional, na capacidade de suporte ou em ambos?

Essas decisões precisam de protótipos e experimentos, não de escolha antecipada.

## 9. Fontes consultadas

### Código-fonte Avida
- Repositório: https://github.com/devosoft/avida
- Configuração principal: https://github.com/devosoft/avida/blob/master/avida-core/support/config/avida.cfg
- Configuração e parâmetros: https://github.com/devosoft/avida/blob/master/avida-core/source/main/cAvidaConfig.h
- Recursos espaciais: https://github.com/devosoft/avida/blob/master/avida-core/source/main/cResourceCount.cc
- População e posicionamento de descendentes: https://github.com/devosoft/avida/blob/master/avida-core/source/main/cPopulation.h

### Literatura científica
- Ofria, C., & Wilke, C. O. (2004). *Avida: A Software Platform for Research in Computational Evolutionary Biology*. Artificial Life, 10(2), 191–229. https://doi.org/10.1162/106454604773563612
- Ofria, C., Bryson, D. M., & Wilke, C. O. (2009). *Avida: A Software Platform for Research in Computational Evolutionary Biology*. In: Artificial Life Models in Software. https://pmc.ncbi.nlm.nih.gov/articles/PMC7115006/
- *Ontology for the Avida digital evolution platform* (2023). https://pmc.ncbi.nlm.nih.gov/articles/PMC10492814/
- *Digital Evolution for Ecology Research: A Review* (2021). https://www.frontiersin.org/journals/ecology-and-evolution/articles/10.3389/fevo.2021.750779/full

### Código do Evolution Simulator examinado
- `longtime/long_sim.gd`
- `longtime/species.gd`
- `longtime/pathogens.gd`
- `docs/ARQUITETURA.md`

---

**Conclusão:** Avida oferece uma lição metodológica forte: evolução convincente exige hereditariedade, variação, competição e reprodução diferencial, além de experimentos reproduzíveis. Para o Evolution Simulator, a melhor adaptação é fortalecer a separação entre mutação, seleção e deriva e melhorar a instrumentação experimental — sem transformar nossas espécies em programas digitais e sem antecipar mudanças antes da integração ambiental.
