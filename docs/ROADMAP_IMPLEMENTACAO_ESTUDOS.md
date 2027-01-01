# Roteiro consolidado de implementação — sete projetos de referência

**Projeto:** Evolution Simulator  
**Engine:** Godot 4.7.2 / GDScript  
**Base documental:** sete estudos em `docs/ESTUDO_*_IMPLEMENTACAO.md`, arquitetura e decisões vigentes na branch `main`.  
**Data da consolidação:** 30/12/2026  
**Status:** síntese e proposta de planejamento; não altera decisões aprovadas nem implementa funcionalidades.

> Este documento cruza as ideias dos sete projetos com a arquitetura e o código atuais. Ele distingue recomendações de implementação, decisões já aprovadas e hipóteses que ainda exigem experimento. A presença de uma proposta aqui não significa que ela esteja implementada ou aprovada como regra biológica.

---

## 1. Decisão central da consolidação

**Manter o Evolution Simulator como um modelo ecológico de populações agregadas por espécie e região, alimentado por um ambiente físico compartilhado e reproduzível.**

Não converter o motor principal em uma simulação de indivíduos, agentes com redes neurais ou campos contínuos de vida artificial.

A unidade ecológica principal continua sendo:

`espécie × região = população agregada`

O ambiente horário é a fonte oficial de temperatura, água, cheias, seca e Fuligem Mística. O motor de tempo longo deverá consumir resumos ambientais anuais derivados desse ambiente, em vez de manter um clima independente.

Os sete estudos devem melhorar partes específicas dessa arquitetura, sem criar sete subsistemas paralelos.

## 2. Síntese dos sete estudos

| Projeto | Contribuição aproveitável | Decisão para o Evolution Simulator |
|---|---|---|
| **ALIEN** | Mutação hereditária, separação entre seleção/mutação/deriva, ancestralidade, estatísticas evolutivas e seeds repetidas | Adaptar princípios e instrumentação ao modelo agregado. Não importar genoma estrutural, partículas, redes neurais ou indivíduos persistentes. |
| **MayaSim** | Roteamento de água superficial, acoplamento entre água e produtividade, sucessão espacial, escalas rápidas/lentas e métricas espaciais | Referência prioritária para hidrologia conectada e integração ambiental. Não copiar literalmente o algoritmo hidrológico nem os componentes humanos/socioeconômicos. |
| **Avida** | Mutação na transmissão hereditária, seleção emergente, competição por recursos espacializados e disciplina experimental | Adaptar os princípios. Não importar genomas de instruções, CPUs virtuais ou o modelo de organismos digitais. |
| **Little World** | Orçamento energético, trade-offs, rastreabilidade de linhagens, estruturas de dados e separação entre simulação e renderização | Adaptar custos e observabilidade. Manter agentes e redes neurais fora do motor principal. |
| **Polyworld** | Metabolismo, recursos limitados, custos de atividade, reprodução e seleção sem fitness externo | Usar como referência conceitual para coerência ecológica. Não importar agentes, visão, cérebros neurais ou código sob APSL-2.0. |
| **EcoSim** | Encadeamento alimentação–energia–reprodução–mortalidade, recursos finitos, estatísticas e atualização de estado | Adaptar balanços e organização dos sistemas. Não copiar paralelização com estado compartilhado, limites artificiais de população ou recuperação forçada. |
| **Lenia** | Interações espaciais locais, pré-cálculo, medidas de comportamento e busca experimental de parâmetros | Referência metodológica. Não incorporar o autômato contínuo ao núcleo ecológico; eventual protótipo deve ser isolado e motivado por hipótese concreta. |

### 2.1 Convergências fortes

As fontes independentes convergem em cinco princípios:

1. A seleção deve emergir das consequências de sobrevivência e reprodução em um ambiente com recursos limitados; não de uma pontuação universal de fitness desconectada da ecologia.
2. Hereditariedade, variação, seleção e deriva precisam ser distinguíveis no modelo e nos testes.
3. Custos e benefícios dos traços devem ser contabilizados. Uma característica não pode ser universalmente vantajosa sem contrapartida.
4. A distribuição espacial, a dispersão e a disponibilidade local de recursos importam; médias globais podem esconder dinâmicas regionais.
5. Estatísticas, controles, seeds e experimentos reproduzíveis fazem parte da implementação científica, não são apenas ferramentas de visualização.

### 2.2 Diferenças que devemos preservar

- Lenia modela campos contínuos; Avida modela programas digitais; ALIEN, Little World e Polyworld trabalham com organismos individuais; MayaSim combina agentes, autômatos e redes; EcoSim é um ecossistema simplificado em tempo real.
- Esses modelos têm unidades, escalas, pressupostos e objetivos diferentes. Não se devem importar diretamente seus parâmetros, taxas, limiares ou regras de atualização.
- O Evolution Simulator tem outra escolha de escala: populações regionais agregadas, dez espécies e um ambiente físico horário que deverá alimentar o motor de longo prazo.

---

## 3. Diagnóstico do projeto atual

Diagnóstico baseado nos arquivos consultados na `main` em 30/12/2026. É uma fotografia do repositório nesse momento; conferir novamente os arquivos antes de cada implementação.

### 3.1 Ambiente

| Arquivo | Estado observado | Lacuna principal |
|---|---|---|
| `core/simulation.gd` | Orquestra relógio, terreno e sistemas ambientais; executa passos horários | Ainda precisa receber os sistemas climáticos e hidrológicos planejados e produzir resumos anuais. |
| `core/world_state.gd` | Estado compartilhado por célula, com relevo, temperatura e reservatórios de água em mm | Ainda não contém o estado completo de rio, canais, cheias conectadas e Fuligem Mística planejada. |
| `hydrology/hydrology.gd` | Chuva, infiltração, água no solo, água subterrânea, evaporação e liberação local | O cabeçalho confirma que ainda não há canais nem roteamento lateral. |
| `terrain/generator.gd` | Relevo e tipos de solo com geração determinística por seed | A rede de drenagem e as depressões hidrológicas ainda precisam ser representadas. |

### 3.2 Ecologia e evolução

| Arquivo | Estado observado | Lacuna principal |
|---|---|---|
| `longtime/long_sim.gd` | Motor anual protótipo, grade regional 8×8, dez espécies, populações, quatro médias de características, alimentação, predação, migração e linhagens | Mantém clima/água/Fuligem simplificados próprios; não consome resumos do motor horário. |
| `longtime/species.gd` | Dez espécies, dietas, necessidades de água, taxas de crescimento/mortalidade, gerações e limites de tamanho | Os parâmetros são de simulação e ainda precisam de calibração no ambiente integrado. |
| `longtime/pathogens.gd` | Três patógenos fictícios, infecção, imunidade, resistência e evolução de linhagens | É protótipo acoplado ao LongSim; precisa ser recalibrado após integração ambiental. |

### 3.3 Evolução atual: observações importantes

No código consultado:

- `trait_value` guarda médias regionais das quatro características contínuas.
- `_evolve()` combina gradientes de desempenho e ruído aleatório na atualização das médias.
- O fator chamado de mutação é aumentado pela Fuligem; o ruído de deriva e a alteração direcional não estão instrumentados como processos independentes.
- A deriva é maior em populações pequenas, mas não há uma variância genética explícita por população.
- A migração mistura médias de características, mas não transporta uma distribuição genética.
- A divisão de linhagens ocorre por divergência espacial de características em verificações periódicas; isso não equivale a uma regra completa de ancestralidade mutacional.
- O código ainda declara quatro características. A quinta característica — segmentos corporais — foi aprovada e documentada, mas não está implementada.

### 3.4 Testes atuais e lacunas

Já existem testes headless para relógio, ambiente, determinismo, desempenho, execução longa do protótipo e patógenos. O teste de LongSim observado compara duas execuções de 2.000 anos com a mesma seed.

Ainda faltam testes específicos para:
- conservação de massa da água em cenários controlados e na rede hidrológica completa;
- fluxo de água por canais, depressões, bordas e áreas alagáveis;
- balanço de massa da Fuligem por elemento e reservatório;
- geração e integridade dos resumos ambientais anuais;
- seleção, mutação e deriva desligáveis/testáveis separadamente;
- variância genética, migração e mistura de distribuições;
- herança de segmentos e apêndices, limites anatômicos e custos morfológicos;
- sensibilidade, controles e variação entre múltiplas seeds.

---

## 4. Arquitetura-alvo consolidada

### 4.1 Camada ambiental — fonte oficial

O motor horário mantém o estado físico por célula em `WorldState`. Os sistemas ambientais atualizam esse estado em ordem explícita e determinística.

Responsabilidades:
- terreno, solo e relevo;
- ciclo solar e temperatura;
- chuva, infiltração, armazenamento, escoamento, rio, corixos, lagoas e cheia;
- clima espacialmente coerente;
- Fuligem Mística, com massa e reservatórios por elemento;
- métricas de conservação e diagnósticos ambientais.

**Regra:** nenhum módulo ecológico deve inventar uma segunda versão de temperatura, água ou Fuligem que contradiga o estado oficial.

### 4.2 Interface anual entre ambiente e ecologia

Criar uma etapa explícita de agregação que converta o estado horário em resumos anuais por região.

Os resumos precisam preservar, no mínimo, as variáveis já aprovadas:
- temperatura (incluindo estatísticas relevantes, não apenas uma média cega);
- profundidade, duração e sazonalidade das cheias;
- duração/intensidade de seca;
- exposição à Fuligem Mística, discriminada conforme o modelo de elementos;
- indicadores adicionais de produtividade e disponibilidade de recursos quando estiverem definidos e validados.

A agregação deve registrar unidades, intervalo temporal, método estatístico e região de origem. Não perder extremos e duração de eventos importantes ao resumir um ano.

A proposta de uma biblioteca de aproximadamente 50 anos-modelo para acelerar 200.000 anos continua condicionada a testes: precisa preservar variabilidade, extremos, autocorrelação e dependências entre variáveis. Não tratar a biblioteca como aprovada para uso científico apenas por ser rápida.

### 4.3 Camada ecológica e evolutiva de tempo longo

O motor longo consome resumos ambientais anuais e atualiza:
- disponibilidade de recursos e produtividade;
- populações por espécie e região;
- alimentação, competição, predação, mortalidade e reprodução;
- dispersão/migração;
- patógenos e resistência;
- hereditariedade, seleção, mutação e deriva;
- linhagens e extinções.

Manter a separação entre espécies, linhagens e populações regionais. Não criar indivíduos persistentes no motor principal.

### 4.4 Camada de observação e experimentos

A simulação deve produzir dados sem depender da interface gráfica:
- séries temporais agregadas;
- estatísticas por espécie, região e linhagem;
- eventos relevantes;
- parâmetros e versões do modelo;
- seeds e condições iniciais;
- controles e comparação entre execuções.

A visualização lê os resultados; não deve controlar a ordem ou alterar a física da simulação.

---

## 5. Recomendações consolidadas por subsistema

### 5.1 Hidrologia e ambiente — prioridade alta

**Fonte principal:** MayaSim, complementada pelos princípios de conservação e experimentação dos demais estudos.

Adaptar:
- rede de drenagem baseada no relevo;
- transferência de volume entre células;
- armazenamento em depressões, lagoas e áreas alagáveis;
- canais, rio principal, corixos e pulso sazonal de cheia;
- balanço de massa explícito, incluindo entradas, armazenamento, evaporação e saídas pelas bordas;
- separação entre processos rápidos e lentos;
- métricas espaciais e regionais.

Não copiar:
- o algoritmo de MayaSim como se fosse hidrologia universal;
- kernels radiais de Lenia para substituir fluxo dirigido por relevo;
- valores numéricos de outro modelo sem calibração.

**Critério de aceitação:** a água não aparece nem desaparece silenciosamente; cenários simples têm solução esperada; o balanço global fecha dentro de tolerância definida; a dinâmica de cheia é espacial e temporalmente coerente.

### 5.2 Recursos, energia e trade-offs — prioridade alta após ambiente integrado

**Fontes:** Little World, Polyworld e EcoSim; seleção por recursos em ALIEN e Avida.

Adaptar:
- distinguir disponibilidade, consumo, reposição e perda dos recursos;
- tornar explícito o orçamento energético/biomassa usado pelo modelo;
- garantir que crescimento e reprodução dependam de recursos e condições ambientais;
- contabilizar custos de tamanho, segmentos, apêndices e especializações;
- verificar que benefícios adaptativos têm custos ou limites quando isso fizer sentido para a hipótese ecológica;
- evitar duplicar energia, alimento ou custo em módulos diferentes.

Não copiar:
- energia de agentes individuais como se fosse diretamente equivalente à biomassa regional;
- comportamento individual, caça/fuga neural ou combate;
- limites artificiais e recuperação forçada de populações para manter o ecossistema visualmente ativo.

**Critério de aceitação:** cada fluxo de recurso tem unidade e destino; custos são cobrados uma única vez; controles sem recurso ou com custo elevado produzem respostas explicáveis; nenhuma população é ressuscitada sem um processo explícito de imigração, reprodução ou introdução.

### 5.3 Evolução populacional — prioridade após integração ambiental

**Fontes:** ALIEN e Avida; coerência metabólica de Little World, Polyworld e EcoSim.

Adaptar:
- separar seleção, mutação e deriva em processos identificáveis;
- associar mutação à transmissão hereditária/gerações esperadas, não a uma alteração direcional arbitrária em todo ano;
- manter a seleção como consequência do desempenho ecológico e da reprodução diferencial;
- representar a diversidade hereditária dentro da população regional;
- transportar diversidade durante migração;
- distinguir espécie, linhagem e população regional;
- registrar ancestralidade, origem, persistência e extinção de linhagens;
- executar controles desligando cada mecanismo separadamente.

**Não decidir ainda:** taxa mutacional, sigma por característica, tamanho efetivo populacional, periodicidade evolutiva e limiares de linhagem. Esses parâmetros dependem de unidades e calibração no ambiente integrado.

### 5.4 Morfologia: segmentos e apêndices — projeto de dados antes do código

A quinta característica foi aprovada: **quantidade de segmentos corporais**, inteira, hereditária e evolutiva.

Regras já aprovadas:
- até dois espaços de apêndice por segmento;
- separar contagem de segmentos, ocupação dos espaços e tipo de apêndice;
- mutação de segmento é discreta e rara;
- árvores e Nepentes têm o atributo como inaplicável;
- tamanho corporal não é número de segmentos;
- construção, manutenção, movimento e coordenação geram custos metabólicos;
- não cobrar custos duplicados nem criar energia artificial paralela.

**Implicação da consolidação:** o esquema de média/variância proposto para características contínuas não é suficiente, sozinho, para a morfologia discreta. Antes de implementar, especificar uma representação estatística adequada, por exemplo frequências/proporções de classes morfológicas ou distribuição discreta de contagens, com regras de consistência para os slots de apêndices.

Também será necessário definir:
- limites anatômicos por espécie;
- quais tipos de apêndices são possíveis em cada espécie;
- compatibilidade entre apêndices e segmentos;
- se ocupação e tipo são herdados separadamente ou como configuração morfológica;
- como mutações de segmento afetam a configuração dos apêndices;
- funções de custo e unidades metabólicas;
- como a morfologia afeta locomoção, alimentação, predação e sobrevivência no modelo agregado.

Esses pontos são **especificação pendente**, não decisões que este roteiro inventa.

### 5.5 Linhagens e especiação — escopo controlado

Adaptar o registro de ancestralidade e divergência de ALIEN, Avida e os indicadores de linhagem dos simuladores individuais.

Manter:
- espécie como identidade ecológica;
- linhagem como ramo de ancestralidade dentro da espécie;
- população regional como ocorrência espacial da linhagem.

Uma nova linhagem não cria automaticamente uma nova espécie. Especiação, isolamento reprodutivo e fluxo gênico entre linhagens permanecem fora do escopo até decisão explícita.

O histórico deve ser compacto, com IDs estáveis, parentalidade, ano de origem, extinção, métricas de divergência e população/área ocupada.

### 5.6 Espaço, comportamento e Lenia — fora do núcleo por enquanto

- Continuar com populações regionais e migração agregada.
- Usar buffers de deltas ou atualização síncrona quando leituras/escritas simultâneas puderem tornar o resultado dependente da ordem.
- Não importar redes neurais, flocking, visão individual, agentes persistentes ou paralelização insegura.
- Lenia pode ser reimplementado como experimento separado, apenas se houver uma pergunta concreta sobre auto-organização espacial que o modelo ecológico atual não consiga responder.

### 5.7 Instrumentação, desempenho e ciência reprodutível — transversal

Adaptar de todos os estudos:
- seeds explícitas e determinismo;
- baseline antes de cada refatoração;
- testes headless;
- relatórios por espécie, região e linhagem;
- médias, variâncias e, quando necessário, quantis/histogramas;
- controles sem patógenos, sem Fuligem e com mecanismos evolutivos isolados;
- múltiplas seeds e apresentação de mediana/intervalo;
- benchmarks por etapa e perfil de gargalos;
- armazenamento compacto de eventos e séries.

Não adotar:
- reseed automático;
- ressurreição artificial de populações;
- estatísticas que misturem unidades incompatíveis;
- paralelização de leituras/escritas compartilhadas sem desenho de sincronização.

---

## 6. Decisões, recomendações e questões em aberto

### 6.1 Decisões aprovadas que este roteiro preserva

1. Dez espécies iniciais e humanos/povos inteligentes fora da simulação.
2. Várzea do Sol Manchado como primeiro bioma; arquitetura configurável para outros biomas.
3. Motor horário como fonte oficial do ambiente.
4. Resumos anuais por região como interface do motor longo.
5. Biblioteca de anos-modelo como hipótese a validar para a escala de 200.000 anos.
6. Evolução populacional agregada, sem indivíduos persistentes no motor principal.
7. Quinta característica discreta de segmentos corporais, com apêndices e custos separados.
8. Ordem de desenvolvimento ambiental e integração registrada em `DECISOES.md`.

### 6.2 Recomendações deste documento — ainda dependem de decisão/planejamento detalhado

- Representar diversidade contínua com média e variância por população regional.
- Representar morfologia discreta por frequências/distribuições, e não apenas média.
- Separar seleção, mutação e deriva em módulos ou funções testáveis.
- Transportar variância/distribuições durante migração.
- Instrumentar ancestralidade e divergência persistente.
- Criar relatórios reprodutíveis por espécie, região, linhagem e seed.
- Definir uma contabilidade ecológica única para recursos e custos metabólicos.

### 6.3 Questões que não devem ser resolvidas por suposição

1. Qual é a definição operacional de geração para cada espécie e como ela se relaciona ao passo anual?
2. Como estimar tamanho efetivo populacional a partir da variável populacional agregada?
3. A variância contínua será suficiente para os quatro traços atuais ou será necessário manter coortes/distribuições?
4. Como modelar herança e mutação da contagem de segmentos e da configuração dos apêndices sem indivíduos?
5. Como converter biomassa, alimento e custos de manutenção em um orçamento metabólico consistente?
6. Qual é a escala espacial adequada para recursos, populações e regiões?
7. Quais métricas ambientais anuais preservam extremos relevantes para sobrevivência e reprodução?
8. A biblioteca de anos-modelo preserva sequências e correlações necessárias ou exige outro método?
9. Quais processos podem ser paralelizados sem alterar determinismo ou conservação?

Essas perguntas precisam de especificação, protótipos pequenos e experimentos. Este documento não as transforma em decisões aprovadas.

---

## 7. Roteiro de implementação consolidado

A ordem abaixo respeita `docs/DECISOES.md`. A consolidação dos estudos não autoriza antecipar a evolução antes de o ambiente oficial estar integrado.

### Fase 0 — Baseline, regressão e desempenho (em andamento)

**Objetivo:** fechar uma referência reproduzível da base após PR #13.

- Confirmar workflow GitHub Actions, importação e testes Godot 4.7.2; falhas de importação não podem ser ignoradas.
- Executar regressão ambiental completa, testes A–F da Fuligem, resumos anuais, LongSim e patógenos.
- Registrar commit, parâmetros, seeds e resultados de referência.
- Repetir benchmarks de ambiente, Fuligem e resumos em máquina identificada.
- Perfilar os custos de `_local`, `_transport_air`, `_effects` e agregação anual.
- Separar testes funcionais de critérios de benchmark; decidir explicitamente se a meta de 8 ms/h é bloqueante para a próxima integração.

**Aceitação:** baseline reproduzível, CI sem falhas mascaradas, testes verdes e gargalos quantificados.

### Fase 1 — Hidrologia conectada (implementada; calibração pendente)

A hidrologia conectada foi entregue nos PRs #10 e #11. Não reabrir esta fase como implementação do zero. O trabalho remanescente é comparar chuva, vazão, extensão/duração de cheias e balanço com referências observacionais adequadas, documentando incertezas e limites.

**Aceitação de validação:** séries e mapas comparados com dados de referência, métricas e tolerâncias explicitadas.

### Fase 2 — Clima (implementado em nível de protótipo; calibração pendente)

O clima integrado foi entregue no PR #12. O sistema tem chuva por eventos, frentes frias, ondas de calor, veranicos, vento, umidade e acoplamento chuva-vazão. A prioridade é validação observacional de totais, sazonalidade, extremos, evaporação e resposta hidrológica, não reimplementar os componentes.

**Aceitação de validação:** comparação com séries de referência e documentação explícita das discrepâncias.

### Fase 3 — Fuligem Mística (implementada; desempenho e calibração pendentes)

Entregue no PR #13. Os seis reservatórios oficiais são ar, solo, água, sedimento, vitrificado e removido. A massa é discriminada por fogo, gelo, eletricidade e putrefação; transporte, transformações, efeitos e balanço de massa têm testes. O custo com quatro elementos espalhados está acima da meta de 8 ms/h. Não portar para C++ antes de perfilar e testar otimizações seguras em GDScript.

**Aceitação de estabilização:** conservar os resultados e o balanço de massa, reduzir ou justificar formalmente o custo, e definir parâmetros a calibrar.

### Fase 4 — Resumos anuais e contrato de dados (agregação implementada; validação pendente)

Entregue no PR #13: `EnvironmentSummary` produz dados por região e ano e exporta CSV. Antes da integração, auditar o contrato:

- unidades, convenções, valores ausentes e definição de cada variável;
- médias, máximos/mínimos, quantis, duração e datas de eventos;
- extremos de cheia, seca, calor/frio e exposição à Fuligem;
- consistência de chuva e demais totais com os dados horários de origem;
- determinismo, seeds e metadados de proveniência;
- autocorrelação e dependências conjuntas entre variáveis e entre anos.

A biblioteca de cerca de 50 anos-modelo é uma hipótese, não requisito fechado. Comparar com alternativas e só aprovar após testes de preservação estatística.

**Aceitação:** contrato documentado, conversões sem perda semântica e testes de equivalência/agregação aprovados.

### Fase 5 — Integração do motor de tempo longo (próxima grande entrega)

**Objetivo:** fazer o LongSim consumir exclusivamente o ambiente oficial, por meio de uma interface versionada de resumos anuais.

- Definir API/estrutura de dados independente dos arrays internos do motor horário.
- Especificar calendário, região, unidade, exposição, duração, agregados e política de anos ausentes.
- Remover gradualmente `_climate()` e o modelo local simplificado de Fuligem; não manter estados ambientais duplicados.
- Resolver a diferença entre as 10 espécies oficiais e as 9 usadas em experimentos antigos.
- Definir como recursos/produtividade por região derivam dos dados físicos e quais ainda são hipóteses biológicas.
- Testar determinismo com série ambiental fixa, replay e controles.

**Aceitação:** LongSim não gera clima, água ou Fuligem independentes; mesma série anual e mesma seed produzem resultados reproduzíveis.

### Fase 6 — Recalibração ecológica e evolução

**Objetivo:** tornar a dinâmica populacional coerente com o ambiente integrado.

Ordem interna:
1. Validar recursos, produtividade, alimentação e mortalidade.
2. Instrumentar seleção, mutação e deriva separadamente.
3. Definir unidades de geração e tamanho efetivo.
4. Introduzir representação de diversidade para os traços contínuos.
5. Especificar e implementar morfologia discreta (segmentos/apêndices).
6. Atualizar migração para transportar distribuições hereditárias.
7. Revisar ancestralidade e critérios de linhagem.
8. Recalibrar patógenos e resistência dos hospedeiros.
9. Validar custos metabólicos sem dupla contagem.

**Aceitação:** mecanismos podem ser testados isoladamente, os resultados são explicáveis e a calibração não depende de clima sintético.

### Fase 7 — Experimentos de longa duração

**Objetivo:** demonstrar estabilidade e reprodutibilidade em 200.000 anos.

- Definir protocolo experimental e controles.
- Rodar múltiplas seeds.
- Medir desempenho, extinções, biomassa, distribuição espacial, linhagens e diversidade.
- Relatar mediana, intervalos e divergência entre seeds.
- Validar a biblioteca de anos-modelo, se adotada.
- Documentar parâmetros, versões e limitações.

**Aceitação:** execução completa dentro da meta de desempenho aprovada, sem valores inválidos, com relatórios reproduzíveis e critérios científicos explícitos.

---

## 8. Organização sugerida dos módulos

Não criar todos os módulos antecipadamente. Separar apenas quando houver responsabilidade clara e testes independentes.

| Responsabilidade | Local atual ou destino sugerido | Observação |
|---|---|---|
| Orquestração ambiental | `core/simulation.gd` | Preservar ordem explícita dos sistemas. |
| Estado por célula | `core/world_state.gd` | Fonte comum de estado ambiental. |
| Hidrologia | `hydrology/` | Separar rede/roteamento de balanço local quando a complexidade justificar. |
| Clima | `climate/` | Manter processos climáticos como sistemas do motor horário. |
| Fuligem | novo módulo em `environment/` ou diretório equivalente | Reservatórios, massa por elemento, transporte e efeitos. |
| Agregação anual | novo módulo em `longtime/` ou interface própria | Não acoplar LongSim aos arrays internos do motor horário. |
| Populações e ecologia | `longtime/long_sim.gd` e módulos extraídos conforme necessidade | Evitar refatoração prematura antes da integração. |
| Parâmetros de espécie | `longtime/species.gd` | Manter parâmetros e unidades documentados. |
| Evolução | módulo futuro `longtime/evolution.gd` | Seleção, mutação, deriva e diversidade; criar quando a especificação estiver pronta. |
| Morfologia | módulo futuro em `longtime/` | Modelo discreto de segmentos e apêndices, com custos. |
| Linhagens | módulo futuro em `longtime/` | Ancestralidade, divergência e extinção. |
| Patógenos | `longtime/pathogens.gd` | Preservar protótipo e recalibrar após integração. |
| Testes | `tests/` | Testes por sistema, integração, determinismo e experimentos. |
| Relatórios | módulo headless futuro | Separar coleta de dados, execução e renderização. |

---

## 9. Regras de engenharia e validação

1. Um branch por entrega e Pull Request; merge após revisão e CI.
2. Não combinar grandes mudanças ambientais e evolutivas no mesmo PR.
3. Preservar baseline de testes e resultados antes de refatorações.
4. Testar conservação de massa para água e Fuligem.
5. Testar determinismo com mesma seed e diversidade entre seeds diferentes.
6. Usar controles: sem patógenos, sem Fuligem e mecanismos evolutivos isolados.
7. Preferir atualização síncrona/deltas quando houver interações simultâneas.
8. Não paralelizar leituras e escritas compartilhadas sem estratégia explícita de sincronização.
9. Não introduzir C++/GDExtension antes de medir gargalos e tentar otimização segura em GDScript.
10. Não tratar resultados antigos de 100.000 anos nem protótipos separados como resultados científicos finais.
11. Toda taxa e parâmetro deve ter unidade, escala temporal, justificativa e teste.
12. A visualização não pode alterar o estado nem a ordem de execução da simulação.

---

## 10. O que fica explicitamente fora do plano atual

- Simulação individual persistente como substituta do modelo populacional.
- Redes neurais, cérebros artificiais, CPUs virtuais e genomas digitais.
- Flocking, visão e comportamento individual complexo no motor principal.
- Lenia como núcleo ecológico.
- Especiação automática apenas por distância de traços.
- Herança mendeliana completa antes de decisão e protótipo específicos.
- Novas espécies antes da validação das dez espécies iniciais.
- Atributos de combate, resistências e habilidades elementais antes de decisão formal.
- Paralelização de estado compartilhado sem sincronização.
- Portar sistemas para C++ sem benchmark que demonstre necessidade.

Ideias como herança mendeliana, mutação direcionada pela Fuligem, habilidades elementais e protótipo por indivíduos continuam sujeitas ao estado registrado em `docs/IDEIAS.md`.

---

## 11. Próxima entrega recomendada

**Não começar ainda a reescrever a evolução nem a biblioteca de 50 anos.** A próxima entrega deve ser uma auditoria curta de estabilização pós-PR #13:

- confirmar CI e remover qualquer `|| true` que masque falha de importação;
- executar e registrar a regressão completa, incluindo hidrologia, clima, Fuligem, resumos anuais, LongSim e patógenos;
- reproduzir o benchmark com e sem Fuligem e com resumos anuais;
- perfilar os gargalos e tentar otimizações GDScript sem alterar os resultados;
- auditar o contrato de `EnvironmentSummary` e os dados exportados;
- registrar a discrepância 9 espécies antigas/10 espécies oficiais e definir o mapeamento.

Depois, fazer a especificação da interface ambiental e só então um protótipo de integração LongSim. A biblioteca de anos-modelo deve ser avaliada como hipótese técnica, não implementada por antecipação.

---

## 12. Estudos de referência

- [ALIEN](ESTUDO_ALIEN_IMPLEMENTACAO.md)
- [MayaSim](ESTUDO_MAYASIM_IMPLEMENTACAO.md)
- [Avida](ESTUDO_AVIDA_IMPLEMENTACAO.md)
- [Little World](ESTUDO_LITTLE_WORLD_IMPLEMENTACAO.md)
- [Polyworld](ESTUDO_POLYWORLD_IMPLEMENTACAO.md)
- [EcoSim](ESTUDO_ECOSIM_IMPLEMENTACAO.md)
- [Lenia](ESTUDO_LENIA_IMPLEMENTACAO.md)

Documentos normativos e de estado:
- [Decisões aprovadas](DECISOES.md)
- [Arquitetura e estado atual](ARQUITETURA.md)
- [Ideias em avaliação](IDEIAS.md)
- [README](../README.md)

---

## 13. Conclusão

Os sete estudos não apontam para sete novas funcionalidades independentes. Eles reforçam uma estratégia única:

**primeiro construir um ambiente físico confiável; depois conectar a ecologia a esse ambiente; então aperfeiçoar hereditariedade, seleção, mutação, deriva e morfologia; por fim validar experimentos longos com múltiplas seeds.**

O maior risco seria adicionar complexidade evolutiva antes de o motor ecológico receber dados ambientais reais, ou importar agentes individuais e sistemas de energia que duplicassem a arquitetura existente.

A prioridade continua sendo a sequência aprovada em `DECISOES.md`. Este roteiro organiza como os aprendizados dos sete projetos podem fortalecer cada fase sem mudar essa ordem.
