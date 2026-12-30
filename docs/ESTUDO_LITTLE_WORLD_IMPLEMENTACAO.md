# Estudo Little World — recomendações para o Evolution Simulator

**Estudo:** 4/7 da sequência de projetos de vida artificial  
**Repositório analisado:** https://github.com/rishabhguptajs/littleworld  
**Branch:** `master`  
**Arquivos principais:** `README.md`, `src/sim.js`, `src/render.js`, `src/app.js`, `LICENSE`  
**Repositório-alvo:** https://github.com/rtmazzeo/life_simulation  
**Escopo:** análise técnica e proposta de adaptação. **Nenhum arquivo de código do Evolution Simulator foi alterado.**

---

## 1. Resumo executivo

Little World é uma simulação de vida artificial baseada em organismos individuais. Cada organismo tem posição, energia, saúde, idade, genoma e uma pequena rede neural. Ele percebe alimento e outros organismos, processa os sinais e decide como se mover, comer, atacar e reproduzir. A seleção emerge das consequências energéticas dessas decisões.

O projeto é particularmente útil para estudar:

1. **Percepção → decisão → ação:** uma arquitetura clara para comportamento individual.
2. **Trade-offs energéticos:** movimento, visão, metabolismo, tamanho e reprodução competem pelo mesmo orçamento energético.
3. **Hereditariedade comportamental:** o genoma inclui tanto características físicas/metabólicas quanto pesos de uma rede neural.
4. **Estruturas de dados eficientes:** arrays tipados, armazenamento em estrutura de arrays e hash espacial.
5. **Observabilidade:** linhagens, ancestrais, descendentes, eventos, estatísticas e histogramas de características.

Entretanto, Little World modela organismos individuais móveis em um mundo 2D, enquanto o Evolution Simulator foi deliberadamente definido como um modelo populacional agregado por espécie e região. A rede neural e o genoma de 314 valores do Little World **não devem ser importados para o motor principal**. Isso mudaria o escopo, o custo computacional e a natureza do modelo.

A recomendação é aproveitar principalmente os princípios de orçamento energético, rastreabilidade e experimentação. A arquitetura percepção-decisão-ação pode ser considerada apenas para um experimento futuro e isolado, se houver uma pergunta ecológica que o modelo populacional agregado não consiga responder.

## 2. Como Little World funciona

### 2.1 Mundo e ambiente

O mundo tem 3.200 × 3.200 unidades e topologia toroidal: sair por uma borda faz o organismo reaparecer na borda oposta. O terreno é um campo de fertilidade gerado por value noise em quatro oitavas. Valores baixos representam água; plantas não crescem nessas áreas e o movimento fica mais lento.

Há um ciclo de dia e noite com 3.000 ticks por ciclo. A luz afeta o crescimento das plantas e também é um sinal sensorial. Plantas aparecem em áreas férteis e podem semear plantas próximas. Plantas amadurecem e acumulam energia. Quando um organismo morre, surge uma carcaça que decai ao longo do tempo.

O ambiente é intencionalmente simples. Não há uma hidrologia física, ciclo climático completo, rede de rios ou dinâmica atmosférica. A fertilidade é um campo sintético, não um modelo de solo ou produtividade primária calibrado.

### 2.2 Organismos e orçamento de energia

Cada organismo é armazenado em arrays, não como um objeto independente. Entre os estados estão posição, direção, velocidade, energia, saúde, idade, geração, ID, progenitor, linhagem, filhos, abates, alimento consumido e genoma.

A energia é gasta continuamente em:
- metabolismo basal, relacionado ao tamanho e ao gene metabólico;
- movimento, com custo proporcional ao quadrado da velocidade e ao tamanho;
- visão, proporcional ao alcance e ao campo visual;
- mordidas e ataques;
- custo de reprodução.

A energia é obtida comendo plantas, carcaças ou organismos vivos. A saúde diminui quando o organismo passa fome ou recebe dano e pode se recuperar quando está bem alimentado. O tamanho aumenta a capacidade máxima de armazenamento de energia, mas também eleva custos metabólicos e de movimento.

O ponto central é que as características não são avaliadas isoladamente. Uma velocidade maior só é vantajosa se o ganho de alimento ou sobrevivência compensar o gasto adicional. Visão maior pode ajudar a localizar recursos, mas custa energia a cada tick.

### 2.3 Sensores

São usados 24 sinais de entrada:

- cinco raios de visão, cada um com três canais: alimento, organismo e ameaça;
- fração da energia;
- saúde;
- idade relativa;
- velocidade atual;
- cheiro agregado de alimento próximo;
- luz do dia;
- fertilidade local;
- dor recente;
- constante de bias.

Os raios são preenchidos consultando organismos e alimentos próximos na hash espacial. Não há ray marching: a consulta percorre vizinhos próximos e classifica os sinais por ângulo.

O sensor de ameaça considera tamanho e dieta do outro organismo em relação ao observador. O cheiro é um gradiente não direcional: indica a quantidade/proximidade de alimento, mas não necessariamente a direção.

### 2.4 Rede neural e ações

A rede é uma feed-forward fixa:

`24 entradas → 10 neurônios ocultos → 5 saídas`

Há 305 pesos e biases. As cinco saídas controlam:
- giro;
- impulso/velocidade-alvo;
- comer;
- morder;
- reproduzir.

Os pesos são herdados e mutáveis. Não há regra explícita como “se for herbívoro, vá até uma planta”. A rede recebe sinais e produz ações; comportamentos úteis podem surgir por seleção ao longo das gerações.

A rede é pequena por uma razão de desempenho: cada organismo executa a rede em cada tick. A escolha fixa de topologia limita o custo e facilita o armazenamento.

### 2.5 Genoma

O genoma é um vetor de 314 números de ponto flutuante:
- nove genes de características;
- 305 pesos e biases da rede neural.

Os nove genes controlam tamanho, velocidade, alcance visual, campo visual, metabolismo, limiar de reprodução, taxa de mutação, dieta e cor.

A cor é herdável, mas não tem efeito comportamental. A dieta é contínua entre herbivoria e carnivoria e influencia digestão de plantas/carne e dano de mordida.

### 2.6 Reprodução e mutação

A reprodução é assexuada. Quando o organismo está maduro, tem energia acima do limiar e a rede neural emite a ação de reprodução, o genoma é copiado para o descendente.

Cada gene sofre uma tentativa independente de mutação com probabilidade igual à taxa de mutação herdada do progenitor. Genes de características recebem pequenos deslocamentos gaussianos e são limitados ao intervalo [0, 1]. Pesos da rede também recebem ruído gaussiano, com uma pequena chance de salto maior, e são limitados a [-5, 5].

O progenitor transfere 40% de sua energia ao descendente, paga um custo adicional e entra em cooldown. A criação do filho registra ID do progenitor, geração, tick de nascimento, número de mutações, cor, dieta e raiz da linhagem.

A taxa de mutação também é um gene. Portanto, a capacidade de gerar variação pode evoluir, mas isso não significa que uma taxa maior seja sempre vantajosa: mutação excessiva pode destruir combinações úteis.

### 2.7 Seleção e colapsos populacionais

A seleção emerge de pressões acopladas:
- competição por plantas finitas e espacialmente agrupadas;
- predação e obtenção de energia ao morder;
- custo quadrático de velocidade;
- custo de visão;
- trade-off entre tamanho, armazenamento, metabolismo e mobilidade;
- limiar e frequência de reprodução;
- nichos de fertilidade, água e ciclo diurno.

Se a população cai abaixo de 12 organismos, o simulador introduz 40 novos organismos, parte deles derivados de um hall of fame de genomas cujos portadores tiveram pelo menos quatro filhos.

Esse mecanismo ajuda a manter a experiência interativa funcionando, mas é uma intervenção artificial de resgate populacional. Não deve ser confundido com recuperação ecológica natural.

## 3. Arquitetura e desempenho

### 3.1 Estrutura de arrays

As propriedades dos organismos ficam em arrays tipados separados (`Float32Array`, `Int32Array`, `Uint8Array`). Genomas, entradas sensoriais, ativações ocultas e saídas também ficam em buffers contíguos.

Essa arquitetura é conhecida como *structure of arrays* (SoA). Ela reduz objetos temporários, facilita percorrer grandes populações e tende a melhorar a localidade de memória.

**Aplicação potencial:** quando o motor de longo prazo crescer, manter arrays compactos e evitar alocações dentro dos loops mais executados. Isso não significa converter todo o GDScript para uma arquitetura de indivíduos.

### 3.2 Hash espacial

Uma grade uniforme mantém listas encadeadas por célula usando arrays `head` e `next`. Uma grade serve para organismos e outra para plantas. A cada tick, as grades são reconstruídas em O(n); consultas percorrem apenas as células que intersectam o raio de busca.

É uma solução simples para reduzir consultas ingênuas O(n²) em mundos com muitos agentes.

**Aplicação potencial:** se futuramente existir um módulo individual com milhares de organismos, uma estrutura espacial pode ser necessária. O motor atual de 64 regiões agregadas não precisa de uma hash espacial de agentes.

### 3.3 Separação entre motor e renderização

`src/sim.js` não depende do DOM e pode ser executado no Node ou no navegador. `src/render.js` lê o estado do motor e desenha o mundo. `src/app.js` controla interface, painéis, inspector, gráficos e interação.

Isso permite testes headless e execução acelerada sem renderização. O modo Evolve usa um orçamento de tempo por quadro e renderiza com menor frequência.

**Aplicação potencial:** manter a simulação do Evolution Simulator independente da interface e permitir testes/benchmarks headless. Esse princípio já é compatível com a arquitetura Godot e deve ser preservado.

### 3.4 Determinismo e salvamento

Um gerador pseudoaleatório com seed é usado para controlar a simulação. O README declara que a mesma seed reproduz a mesma história. O salvamento serializa arrays, estado do RNG, população, plantas, linhagens, hall of fame, eventos e histórico; o carregamento reconstrói as estruturas e grades espaciais.

A lição é que salvar apenas a seed não é suficiente para retomar uma execução em andamento: é necessário salvar o estado completo relevante, incluindo o estado do gerador aleatório e os buffers de entidades.

O desempenho publicado pelo autor é de aproximadamente 1,5 ms por tick com 800 organismos e 3 ms com 1.100 organismos, em execução headless num laptop Apple Silicon. Esses números são medições relatadas pelo projeto, não benchmarks independentes e não podem ser comparados diretamente com a meta do nosso motor horário.

## 4. Comparação com o Evolution Simulator

| Tema | Little World | Evolution Simulator | Consequência |
|---|---|---|---|
| Unidade simulada | Organismo individual móvel | População por espécie/região | Não trocar a arquitetura agregada por indivíduos |
| Espaço | Mundo 2D contínuo toroidal | Grade ambiental 96×96 e 64 regiões biológicas | Preservar a geografia e o ambiente físico do projeto |
| Ambiente | Fertilidade sintética, água simplificada, dia/noite | Terreno, temperatura, água no solo/subterrânea/superficial e futura hidrologia/clima | Não substituir ambiente físico por fertility noise |
| Alimentação | Plantas, carcaças e mordidas | Teia alimentar por espécie e estoques regionais | Manter dieta ecológica explícita e regional |
| Comportamento | Rede neural decide movimento, comer, atacar e reproduzir | Dinâmica ecológica agregada por equações | Redes neurais não são necessárias para o escopo aprovado |
| Genética | Nove genes + 305 pesos neurais | Quatro características médias herdáveis por espécie/região | Manter as quatro características aprovadas |
| Mutação | Por gene na cópia do genoma | Ruído/deriva e gradientes na média regional | Estudo ALIEN/Avida já recomendou separar mutação, seleção e deriva |
| Seleção | Energia e sucesso reprodutivo emergentes | Crescimento, mortalidade, competição, predação e gradientes ambientais | Fortalecer a seleção demográfica no modelo agregado |
| Linhagens | Ancestralidade individual detalhada | Linhagens regionais derivadas da divergência de médias | Melhorar eventos e histórico sem exigir árvore individual |
| Tempo | Tick por agente | Um passo anual, quatro subpassos ecológicos | Não introduzir centenas de decisões por ano sem necessidade |
| Desempenho | SoA, hash espacial, rede neural pequena | 64 regiões × 10 espécies, modelo agregado | Priorizar estabilidade e custo do motor existente |

### 4.1 O que o código atual já faz

No `longtime/long_sim.gd`:
- mantém biomassa/população por espécie e região;
- calcula desempenho a partir de temperatura, água e Fuligem Mística;
- calcula estoques de algas, detritos e sementes;
- aplica consumo e predação em quatro subpassos;
- calcula crescimento, mortalidade e competição;
- atualiza quatro características por uma aproximação de gradientes e deriva;
- migra população entre regiões vizinhas;
- cria linhagens quando a divergência de características ultrapassa um limiar.

No `longtime/species.gd`:
- existem dez espécies;
- cada uma tem taxas ecológicas e geração anual próprias;
- dieta, necessidade de água, largura térmica, migração e limites de tamanho são definidos por espécie.

O código ainda é um protótipo independente do motor ambiental horário. A integração com os resumos anuais da Várzea continua sendo prioridade anterior a qualquer ampliação do comportamento.

## 5. O que vale adaptar

### 5.1 Prioridade alta — orçamento energético e trade-offs

O melhor conceito transferível é não avaliar uma característica como universalmente boa. O benefício precisa compensar o custo.

Exemplos aplicáveis ao raciocínio do nosso modelo:
- maior tamanho pode aumentar capacidade de armazenamento/competição, mas elevar manutenção;
- maior atividade ou mobilidade pode aumentar acesso a recursos, mas elevar custo;
- maior resistência à Fuligem pode proteger em regiões contaminadas, mas ter custo basal;
- maior tolerância à seca pode permitir ocupar regiões secas, mas não precisa melhorar a espécie em todos os ambientes.

O motor já possui relações de desempenho e custos simplificados. O estudo recomenda verificar se cada característica tem benefício e custo explícitos e se os custos não foram contabilizados duas vezes.

**Não adicionar uma variável universal de energia para todas as espécies sem definir a unidade ecológica.** Biomassa, energia disponível, estoque alimentar e água não são a mesma coisa. A representação precisa respeitar o balanço de cada recurso.

### 5.2 Prioridade alta — estatísticas de distribuição, não apenas médias

Little World acompanha histogramas dos genes da população viva. Isso revela diversidade e convergência que uma média isolada esconderia.

Nosso modelo foi aprovado como populacional, com média e variação por região. O passo compatível é garantir que os relatórios preservem a variância e, quando útil, quantis ou distribuição aproximada das quatro características.

**Proposta:** por espécie/região, acompanhar:
- média;
- variância;
- mínimo/máximo ou quantis robustos;
- população/biomassa;
- número de regiões ocupadas;
- linhagens presentes;
- taxa de crescimento e mortalidade.

Não é necessário armazenar um genoma por organismo. Uma distribuição agregada é mais coerente com o modelo aprovado e com a meta de 200.000 anos.

### 5.3 Prioridade alta — histórico de linhagem e eventos

A árvore genealógica individual do Little World é mais detalhada do que precisamos, mas o princípio de registrar eventos é valioso.

**Proposta:** manter eventos compactos e auditáveis:
- origem de linhagem;
- divisão de linhagem;
- extinção local e global;
- colonização de região;
- gargalo populacional;
- recuperação;
- mudança ambiental extrema;
- alteração de dominância.

Cada evento deve conter ano, espécie, região, linhagem e parâmetros relevantes. Isso facilita explicar resultados sem armazenar cada estado anual completo.

### 5.4 Prioridade média — percepção e comportamento como experimento isolado

A arquitetura percepção → decisão → ação pode ser útil se o projeto futuramente precisar responder perguntas sobre comportamento individual, por exemplo:
- como uma criatura localiza alimento;
- como evita predadores;
- como escolhe habitat;
- como o custo sensorial altera sua sobrevivência.

Mas isso exigiria definir agentes individuais, movimento, colisões, escala espacial, frequência de decisão e acoplamento com o ambiente horário. É outro nível de modelo, não uma extensão trivial do motor atual.

Se algum dia for necessário, deve começar como um experimento isolado de uma espécie e uma pergunta específica. Não substituir as dez populações regionais nem integrar uma rede neural de 305 parâmetros por organismo no motor de 200.000 anos.

## 6. O que não devemos importar

| Recurso de Little World | Decisão | Justificativa |
|---|---|---|
| Rede neural individual 24-10-5 | Não importar agora | O modelo não simula decisões individuais e a rede não responde a uma necessidade aprovada |
| Genoma de 314 valores | Não importar | Conflita com as quatro características e a representação agregada |
| Movimento contínuo em mundo toroidal | Não importar | A geografia, as fronteiras e a hidrologia da Várzea são físicas e regionais |
| Dieta contínua herbívoro-carnívoro | Não copiar | As espécies têm uma teia alimentar explícita, com recursos e preferências distintas |
| Hall of fame com reseed automático | Não importar | Oculta extinções e injeta organismos sem mecanismo ecológico natural |
| Fertilidade por value noise | Não importar | O projeto já tem gerador de terreno e ambiente físico compartilhado |
| Ciclo dia/noite como único ciclo ambiental | Não importar | O projeto requer sazonalidade, cheias, clima e resumos anuais |
| 305 pesos neurais por organismo | Não importar | Alto custo e complexidade para o horizonte de 200.000 anos |
| Cor como gene visual | Não priorizar | Não contribui para o comportamento ou as métricas científicas atuais |

## 7. Auditoria crítica do código de Little World

O projeto é útil como estudo de arquitetura e design experimental, mas o código também contém escolhas que não devem ser copiadas sem revisão.

### 7.1 Atualização sequencial pode introduzir viés de ordem

A hash espacial é reconstruída antes do loop de organismos. Dentro desse loop, posições e estados são atualizados diretamente. Assim, organismos processados mais tarde podem observar posições já alteradas de organismos processados antes, enquanto outros ainda estão na posição do início do tick.

Isso cria uma atualização parcialmente sequencial. A ordem dos índices pode influenciar interações, apesar da seed fixa. A mesma seed pode ser determinística e ainda assim produzir um modelo com viés de ordem.

**Lição para nosso projeto:** quando houver transferências e interações simultâneas, calcular deltas em buffers separados e aplicar as mudanças em uma fase de commit. A ordem de iteração não deve decidir quem recebe água, alimento ou dano.

### 7.2 Hash espacial pode ficar desatualizada durante o tick

A grade espacial contém os índices das células calculadas no começo do tick, mas as coordenadas dos organismos mudam durante a atualização. Uma consulta posterior pode encontrar uma entidade pela célula antiga e calcular distância com a posição nova, ou deixar de encontrar uma entidade que atravessou para outra célula.

**Lição:** reconstruir a grade em fases claramente definidas ou usar snapshots imutáveis para percepção. Qualquer otimização espacial precisa de testes contra uma consulta de força bruta de referência.

### 7.3 Ataques não parecem exigir orientação

O organismo escolhe o organismo mais próximo por distância, independentemente de estar dentro do campo visual. A saída de mordida pode causar dano se o alvo estiver dentro do alcance físico, sem verificar se está à frente.

Isso pode ser uma decisão de design deliberada, mas não deve ser confundida com comportamento de caça orientado por visão.

### 7.4 Contagem de abates pode ser inflada

O dano é aplicado durante o loop, mas a remoção dos organismos mortos ocorre depois que o loop termina. Se mais de um atacante atingir o mesmo organismo que já chegou a saúde zero, o código pode contabilizar mais de um abate para o mesmo alvo no mesmo tick.

**Lição:** registrar o evento de morte uma única vez, com um estado intermediário de morte pendente ou um identificador de vítima já creditada.

### 7.5 Hall of fame e linhagens

O resgate populacional usa genomas do hall of fame, mas os novos organismos são criados como fundadores sem ancestralidade registrada. Além disso, no caminho de resgate, o genoma pode sofrer mutação depois da criação do registro de linhagem; os metadados de cor/dieta/mutações podem então não refletir exatamente o genoma final.

O hall of fame é útil para uma demonstração interativa, mas introduz memória genética externa ao ecossistema e altera o significado de extinção.

**Lição:** no Evolution Simulator, uma extinção deve continuar extinção. Se um experimento usar reintrodução artificial, isso deve ser um tratamento explicitamente identificado e separado do cenário natural.

### 7.6 Métrica de fitness é apenas uma estimativa

O inspector apresenta uma estimativa combinando filhos e alimento consumido por idade. Essa métrica é útil para depuração, mas não é uma medida universal de aptidão. O sucesso reprodutivo depende de contexto, tempo, sobrevivência dos descendentes e competição.

**Lição:** nossos relatórios devem priorizar taxas demográficas e contribuição reprodutiva ao longo de janelas temporais, em vez de um escore genérico de fitness.

## 8. Plano de implementação proposto

Este plano é uma recomendação para depois das etapas prioritárias já aprovadas em `docs/DECISOES.md`. Não altera a ordem oficial do projeto.

### Etapa A — auditoria do modelo populacional

1. Mapear como cada característica altera desempenho, crescimento, mortalidade e competição.
2. Identificar benefícios e custos por espécie.
3. Procurar características com benefício unilateral ou custo duplicado.
4. Definir métricas por região e por espécie.
5. Criar casos artificiais em que uma única pressão ambiental muda.

**Critério:** cada característica tem efeito rastreável e resultados interpretáveis.

### Etapa B — estatísticas de distribuição

1. Preservar média e variância das quatro características.
2. Definir como a variância é atualizada por mutação, seleção e deriva.
3. Adicionar quantis ou histogramas compactos quando a média/variância não forem suficientes.
4. Exportar séries em intervalos configuráveis.
5. Comparar os resumos com uma execução de referência de maior resolução, quando viável.

**Critério:** o relatório não esconde diversidade, convergência ou divergência regional.

### Etapa C — eventos e linhagens

1. Definir esquema estável de evento.
2. Registrar nascimento/divisão de linhagem, extinção e colonização.
3. Registrar linhagem ancestral e região.
4. Distinguir extinção local de extinção global.
5. Validar consistência dos IDs e das relações ancestrais.

**Critério:** a história de uma linhagem pode ser reconstruída a partir dos eventos e resumos sem guardar todos os estados.

### Etapa D — otimização e reprodutibilidade

1. Manter simulação desacoplada da interface.
2. Evitar alocações dentro dos loops críticos.
3. Medir custo por ano e por sistema.
4. Salvar estado do RNG e todos os estados necessários ao checkpoint.
5. Testar que pausa, velocidade de execução e renderização não alteram o resultado.

**Critério:** mesma configuração, estado inicial e seed reproduzem os mesmos resultados; checkpoint + retomada equivale à execução contínua.

### Etapa E — comportamento individual, somente se justificado

1. Formular uma pergunta ecológica que o modelo agregado não responda.
2. Escolher uma espécie e um domínio espacial reduzido.
3. Implementar agentes como experimento separado.
4. Comparar com um modelo agregado de referência.
5. Medir custo, sensibilidade e robustez.
6. Só propor integração após evidência de valor.

**Critério:** o módulo individual responde a uma pergunta científica específica e não compromete o horizonte de 200.000 anos.

## 9. Testes recomendados

### Determinismo e atualização
- mesma seed e estado inicial produzem as mesmas séries;
- execução contínua e execução pausada/retomada são equivalentes;
- alterar a ordem de iteração não altera resultados além de tolerância definida;
- atualizar em buffers e aplicar deltas conserva os totais esperados;
- execução headless e com renderização produzem o mesmo estado.

### Recursos e energia
- custos de manutenção são não negativos;
- consumo não excede o estoque disponível;
- energia/biomassa não se torna negativa;
- entradas, perdas e transferências fecham o balanço;
- custos e benefícios de características são testados isoladamente.

### Evolução
- mutação zero não introduz novas variantes;
- mutação aumenta variação sem necessariamente aumentar aptidão;
- deriva não tem direção sistemática;
- seleção responde à mudança ambiental;
- população pequena apresenta maior incerteza evolutiva;
- limites de características são respeitados.

### Linhagens e extinções
- IDs de linhagem são únicos;
- ancestral não nasce depois do descendente;
- extinção global só ocorre quando todas as regiões estão vazias;
- extinção não é revertida por mecanismo automático não documentado;
- eventos de colonização e divisão apontam para regiões válidas;
- metadados de linhagem correspondem ao estado efetivamente herdado.

### Desempenho
- custo por ano medido em configuração documentada;
- coleta de estatísticas pode ser reduzida sem alterar a dinâmica;
- benchmark separa simulação, exportação e renderização;
- não há crescimento ilimitado de históricos/eventos em memória;
- checkpoint não duplica nem perde estado.

## 10. Decisões e recomendações finais

### Recomendações para orientar o projeto

1. Manter a arquitetura populacional agregada, as dez espécies e as quatro características aprovadas.
2. Não importar rede neural, genoma digital de 314 valores ou movimento individual.
3. Auditar benefícios e custos de cada característica, evitando atributos universalmente vantajosos.
4. Preservar médias e variâncias por espécie/região; adicionar estatísticas de distribuição se necessário.
5. Melhorar eventos e linhagens com registros compactos e reconstruíveis.
6. Manter simulação desacoplada da renderização e fortalecer testes headless.
7. Usar buffers de deltas para interações simultâneas quando a ordem de atualização puder influenciar o resultado.
8. Não adotar hall of fame/reseed automático no cenário ecológico principal.
9. Considerar agentes individuais apenas como experimento separado, motivado por uma pergunta concreta.

### Questões em aberto

- As quatro características atuais precisam de uma variância explícita por região já na primeira integração ambiental?
- Quais relatórios devem guardar quantis/histogramas e em que intervalo?
- Como registrar linhagens sem que o histórico cresça indefinidamente?
- Quais sistemas precisam de atualização síncrona por buffers de deltas?
- Há alguma pergunta ecológica real que exija comportamento individual, ou o modelo populacional é suficiente?

Essas decisões devem ser respondidas com testes e comparação de modelos, não por semelhança visual com Little World.

## 11. Fontes consultadas

### Repositório Little World
- Repositório: https://github.com/rishabhguptajs/littleworld
- README e descrição do modelo: https://github.com/rishabhguptajs/littleworld/blob/master/README.md
- Motor da simulação: https://github.com/rishabhguptajs/littleworld/blob/master/src/sim.js
- Renderização: https://github.com/rishabhguptajs/littleworld/blob/master/src/render.js
- Interface e inspector: https://github.com/rishabhguptajs/littleworld/blob/master/src/app.js
- Licença MIT: https://github.com/rishabhguptajs/littleworld/blob/master/LICENSE

### Revisão dos arquivos consultados
- `README.md`: blob `40df29181243e3aa94c1e7f4d590a642ac64cd75`
- `src/sim.js`: blob `eafdd6b94ccdde61ea22ea50019a09aa465626e8`
- `LICENSE`: blob `87ffd25746e155c2e8ac2427e0d1d9d559b8268d`

### Código do Evolution Simulator examinado
- `longtime/long_sim.gd`
- `longtime/species.gd`
- `README.md`
- `docs/ARQUITETURA.md`
- `docs/DECISOES.md`

---

**Conclusão:** Little World demonstra como sensores, redes neurais e orçamento energético podem produzir comportamento emergente em agentes individuais. Para o Evolution Simulator, porém, a contribuição mais sólida é metodológica: explicitar trade-offs, preservar distribuição de características, registrar linhagens e eventos e garantir atualização determinística. O projeto deve continuar sendo um modelo ecológico populacional integrado ao ambiente físico — não uma simulação de milhares de cérebros individuais.
