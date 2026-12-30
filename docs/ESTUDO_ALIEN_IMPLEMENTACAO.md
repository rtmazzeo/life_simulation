# Estudo 1/7 — ALIEN: proposta de implementação no Evolution Simulator

**Status:** estudo concluído; proposta técnica, ainda não implementada  
**Referência:** [chrxh/alien](https://github.com/chrxh/alien)  
**Projeto-alvo:** [rtmazzeo/life_simulation](https://github.com/rtmazzeo/life_simulation)  
**Engine:** Godot 4.7.2 / GDScript  
**Escala pretendida:** até 200.000 anos

> Este documento é uma proposta de adaptação. Nenhum código do Evolution Simulator foi alterado por este estudo. As propostas precisam ser implementadas, testadas e calibradas antes de serem consideradas parte do modelo validado.

---

## 1. Resumo executivo

O ALIEN oferece ideias úteis em cinco áreas:

1. mutação hereditária associada à reprodução;
2. separação conceitual entre variação genética, seleção e disponibilidade de recursos;
3. acompanhamento de ancestralidade e formação de linhagens;
4. estatísticas evolutivas;
5. experimentos controlados com seeds repetidas.

A adaptação deve respeitar as decisões já aprovadas para o Evolution Simulator:

- evolução baseada em **populações regionais**, não em indivíduos;
- dez espécies iniciais;
- somente quatro características evolutivas: temperatura ideal, tolerância à seca, resistência à Fuligem Mística e tamanho;
- médias e variações das características por região;
- seleção, deriva e mutação;
- motor horário da Várzea como fonte oficial do ambiente;
- motor de tempo longo consumindo resumos ambientais anuais, sem manter clima independente.

**Conclusão:** aproveitar princípios e algoritmos isolados do ALIEN, mas não importar seu genoma estrutural, redes neurais, física de partículas ou simulação individual.

## 2. O que foi analisado no ALIEN

### 2.1 Mutação ligada à reprodução

No ALIEN, o genoma é copiado e mutado quando uma criatura começa a construir sua primeira descendente. A criatura passa a usar o genoma mutado e o transmite às descendentes; cada descendente pode sofrer mutação quando começa a reproduzir.

A mutação, portanto, está associada à transmissão hereditária, não a uma alteração contínua a cada passo de tempo.

Referências:
- [Mutations — documentação](https://github.com/chrxh/alien/blob/develop/resources/docs/mutations.md)
- [MutationProcessor.cuh — implementação](https://github.com/chrxh/alien/blob/e4182087accfbb52eb7f9c7979e34bf30dbddc45/source/Engine/Impl/Kernels/MutationProcessor.cuh)
- [How life works](https://github.com/chrxh/alien/blob/develop/resources/docs/how-life-works.md)

**Adaptação:** como nosso modelo não instancia indivíduos nem eventos individuais de nascimento, a mutação deve ser representada estatisticamente por população e por geração esperada. Não devemos copiar literalmente o evento individual de reprodução.

### 2.2 Mutação gaussiana e limites

O ALIEN utiliza alterações aleatórias com distribuição normal para propriedades numéricas. A intensidade é controlada por sigma. Há probabilidades e intensidades distintas para categorias de mutação.

O código usa uma transformação Box–Muller para gerar valores gaussianos. Em Godot, RandomNumberGenerator.randfn() fornece uma operação equivalente.

**Adaptação:** usar ruído gaussiano para representar variação mutacional, com intensidade calibrável por característica, limites específicos por espécie e seed reproduzível.

Não importar probabilidades nem valores de sigma do ALIEN: pertencem a outro modelo e outra escala temporal.

### 2.3 Seleção por recursos limitados

O ALIEN não atribui uma pontuação universal de aptidão para escolher vencedores. A seleção emerge da competição por energia: organismos que obtêm recursos e sustentam a reprodução deixam mais descendentes; recursos limitados impedem crescimento ilimitado.

Referência: [Evolution experiments](https://github.com/chrxh/alien/blob/develop/resources/docs/evolution.md).

**Adaptação:** manter os mecanismos ecológicos do nosso simulador como origem da seleção. Água, alimento, abrigo, temperatura, Fuligem, competição, predação e patógenos devem influenciar sobrevivência e reprodução. Não criar uma pontuação de fitness independente desses processos.

### 2.4 Linhagens por divergência hereditária

O ALIEN acumula a magnitude das mutações desde a origem da linhagem. Mantém um contador total da ancestralidade e outro reiniciado quando uma nova linhagem é fundada. O limiar é configurável.

Na implementação analisada, a magnitude acumulada é normalizada pelo número de nós do genoma. Ao ultrapassar o limiar, é criado um novo identificador de linhagem.

Referências:
- [MutationProcessor.cuh](https://github.com/chrxh/alien/blob/e4182087accfbb52eb7f9c7979e34bf30dbddc45/source/Engine/Impl/Kernels/MutationProcessor.cuh)
- [Simulation parameters — New lineage threshold](https://github.com/chrxh/alien/blob/develop/resources/docs/simulation-parameters.md)

**Adaptação:** aproveitar o registro de ancestralidade e divergência. O limiar numérico do ALIEN não é transferível: nosso modelo usa quatro características contínuas, médias regionais e variâncias, e não genomas compostos por nós e genes.

### 2.5 Estatísticas e experimentos

O painel de estatísticas do ALIEN acompanha população, número de linhagens, geração média, taxa de mutação e mudanças genéticas por mil passos. Seus experimentos recomendam variar uma condição por vez, comparar com controle e repetir execuções porque mutações aleatórias produzem trajetórias diferentes.

Referências:
- [Evolution experiments](https://github.com/chrxh/alien/blob/develop/resources/docs/evolution.md)
- [User interface — Statistics](https://github.com/chrxh/alien/blob/develop/resources/docs/user-interface.md)

**Adaptação:** adotar métricas equivalentes em escala anual, com séries temporais por espécie, região e linhagem. Comparações devem usar várias seeds e controles.

---

## 3. Diagnóstico do Evolution Simulator

A inspeção foi feita na branch main, no estado consultado durante este estudo. Antes de implementar qualquer etapa, conferir novamente os arquivos: o desenvolvimento paralelo pode alterá-los.

### 3.1 Implementação existente

| Arquivo | Estado observado | Implicação |
|---|---|---|
| longtime/long_sim.gd | Motor anual, grade regional 8×8, populações, quatro médias de características, migração, deriva e divisão de linhagens | Não criar outro motor evolutivo paralelo. Evoluir/refatorar este protótipo depois da integração ambiental. |
| longtime/species.gd | Dez espécies, parâmetros ecológicos, taxas de crescimento, mortalidade, gerações e limites de tamanho | Preservar a lista e as características aprovadas. |
| longtime/pathogens.gd | Três patógenos fictícios, compartilhando o RNG de LongSim | Preservar módulo e testes; recalibrar após integração ambiental. |
| tests/long_tests.gd | Verifica valores válidos e determinismo com a mesma seed | Expandir com testes de mutação, variância, migração e linhagens. |
| tests/pathogen_tests.gd | Testes funcionais e determinismo do protótipo de patógenos | Manter como regressão. |

### 3.2 Evolução já presente em longtime/long_sim.gd

O protótipo já possui:

- trait_value: um valor médio por característica, espécie e região;
- _evolve(): aproximação baseada em gradientes de desempenho, com ruído aleatório;
- deriva maior em populações menores;
- fator de mutação atualmente aumentado pela Fuligem;
- migração entre regiões vizinhas;
- troca de características somente entre populações da mesma linhagem;
- _update_lineages(): divisão regional por distância de características, verificada a cada 250 anos;
- lineages: espécie, ano de origem, ano de extinção, linhagem parental e características;
- summary(): biomassa, regiões ocupadas, número de linhagens vivas e médias das características.

Portanto, o protótipo já tem deriva e divergência regional. Porém, não representa explicitamente uma distribuição genética (média + variância) por característica e população. A rotina atual também combina resposta seletiva e ruído em uma atualização da média; não registra separadamente as contribuições de seleção, mutação e deriva.

### 3.3 Limitações que impedem adoção imediata

1. O motor longo mantém clima e ambiente simplificados próprios.
2. Não consome resumos anuais do motor horário da Várzea.
3. Cada população regional guarda uma média por característica, mas não variância genética explícita.
4. O ruído atual de _evolve() não permite decompor claramente mutação e deriva.
5. A divisão atual de linhagens por distância regional não é a mesma regra de ancestralidade mutacional do ALIEN.
6. A migração mistura médias, mas ainda não transporta uma distribuição de variância genética.
7. As métricas de geração, mutação e divergência são insuficientes para comparar experimentos evolutivos.

O protótipo não deve ser tratado como resultado final de evolução na Várzea.

---

## 4. Arquitetura proposta

### 4.1 Unidade de simulação

Manter a unidade atual:

**espécie × região = população agregada**

Cada população deve possuir:
- biomassa/abundância;
- identificador de linhagem;
- média de cada característica;
- variância genética de cada característica;
- métricas temporárias para seleção, mutação e deriva.

Não criar indivíduos virtuais persistentes. A amostragem estatística de descendentes pode existir matematicamente, mas o estado salvo continua agregado.

### 4.2 Separar média e variância

Manter trait_value inicialmente como média, para reduzir mudanças simultâneas, e acrescentar um array compacto para a variância por característica, com nome sugerido trait_variance.

Índice recomendado:

~~~gdscript
func trait_index(population_index: int, trait: int) -> int:
    return population_index * TRAITS + trait
~~~

A variância deve representar diversidade hereditária dentro da população, não variação ambiental entre regiões.

Regras:
- variância nunca negativa;
- limites coerentes com o intervalo permitido da característica;
- população pequena sofre maior deriva;
- mutação acrescenta variabilidade;
- seleção altera média e pode alterar variância;
- migração transporta e combina média e variância, não apenas a média.

### 4.3 Separar os três processos evolutivos

O passo evolutivo deve deixar explícito:

1. **Seleção:** diferenças de sobrevivência e reprodução impostas pelo modelo ecológico e pelo ambiente.
2. **Mutação:** introdução de novas variações hereditárias, representada estatisticamente.
3. **Deriva:** flutuação aleatória associada ao tamanho efetivo da população.

Não somar os três efeitos em uma única constante opaca.

A implementação atual de gradientes pode ser preservada como aproximação inicial da resposta seletiva, mas deve ser documentada e validada. Os testes precisam conseguir desligar seleção, mutação ou deriva separadamente.

---

## 5. Algoritmos propostos

Os trechos são exemplos de GDScript, não código pronto para colar sem integração e testes.

### 5.1 Mutação gaussiana

~~~gdscript
func gaussian_mutation(
    value: float,
    sigma: float,
    minimum: float,
    maximum: float,
    rng: RandomNumberGenerator
) -> float:
    if sigma <= 0.0:
        return clampf(value, minimum, maximum)

    return clampf(
        value + rng.randfn(0.0, sigma),
        minimum,
        maximum
    )
~~~

Sigma deve ser calibrado por característica e unidade. Temperatura ideal, tolerância à seca, resistência à Fuligem e tamanho não compartilham a mesma escala.

**Importante:** não aplicar uma mutação aleatória diretamente à média de toda a população como se todos os indivíduos tivessem o mesmo descendente. O ruído mutacional deve aumentar a variância hereditária; a média só muda por amostragem/efeito estatístico justificável ou por seleção.

### 5.2 Variância acrescentada por mutação

Em uma aproximação agregada simples, se a mutação tem média zero e variância sigma², a variância genética pode receber contribuição proporcional ao número esperado de gerações:

~~~text
variância_nova ≈ variância_atual
                 + gerações_no_passo × taxa_mutacional × sigma²
~~~

Esta expressão é um ponto de partida conceitual. A definição exata da taxa mutacional, o efeito de mutações múltiplas, a seleção e os limites da característica precisam ser formalizados antes da implementação.

Não usar automaticamente Species.GENERATIONS como número de nascimentos reais sem confirmar sua interpretação e calibrar as unidades.

### 5.3 Deriva

O protótipo já aumenta o ruído em populações menores. Preservar o princípio, mas separar a contribuição de deriva da mutação.

Uma aproximação futura pode usar o tamanho efetivo da população:

~~~text
intensidade_da_deriva ∝ 1 / sqrt(N_efetivo)
~~~

O tamanho efetivo não deve ser igualado automaticamente à biomassa. Será necessário definir uma conversão coerente entre abundância/biomassa e tamanho populacional efetivo.

### 5.4 Seleção

A seleção deve continuar vindo das diferenças ecológicas entre fenótipos e populações. A resposta da média deve ser testável sem mutação e sem deriva.

A primeira implementação deve manter o mecanismo atual de gradientes como baseline e instrumentar:
- gradiente seletivo por característica;
- mudança da média atribuída à seleção;
- mudança da variância;
- contribuição da mutação;
- contribuição da deriva.

Uma formulação mais sofisticada, como equação do criador ou distribuição de descendentes, só deve substituir o mecanismo atual após testes comparativos.

### 5.5 Linhagens e ancestralidade

Preservar a distinção:

- **Espécie:** identidade ecológica fixa, por exemplo libélula.
- **Linhagem:** ramo de ancestralidade dentro da espécie.
- **População regional:** ocorrência dessa linhagem em uma região, com média e variância próprias.

Cada linhagem deve manter, no mínimo:
- ID estável;
- espécie;
- ano de origem;
- ID da linhagem parental;
- ano de extinção ou estado vivo;
- vetor de referência genética no momento da fundação;
- histórico resumido de divergência.

Não usar o limiar 0,25 do ALIEN. A distância deve ser normalizada pelas escalas das quatro características, como já ocorre parcialmente em LongSim.distance().

**Melhoria recomendada:** uma linhagem regional candidata só deve ser fundada quando a divergência persistir por mais de uma verificação e houver população suficiente. Isso reduz linhagens criadas por ruído temporário. O critério de persistência e o limiar precisam ser calibrados.

A divisão de linhagem não deve criar automaticamente uma nova espécie. Especiação e isolamento reprodutivo não estão aprovados como mecanismo nesta etapa.

### 5.6 Migração

Ao combinar duas populações da mesma linhagem, usar média ponderada e variância combinada.

Para proporções de abundância w1 e w2, com w1+w2=1:

~~~text
média = w1 × média1 + w2 × média2

variância = w1 × (var1 + (média1 - média)²)
          + w2 × (var2 + (média2 - média)²)
~~~

A fórmula preserva a variabilidade interna e a diferença entre médias das populações que se misturam.

A regra atual de não misturar linhagens distintas deve ser preservada até decisão explícita sobre fluxo gênico entre linhagens.

---

## 6. Estatísticas evolutivas

Criar registro periódico (por exemplo, a cada 100 anos no protótipo inicial; a frequência final deve ser avaliada em benchmark) com:

### Por espécie
- biomassa total;
- regiões ocupadas;
- número de linhagens vivas;
- média e variância global ponderadas das quatro características;
- geração média estimada;
- taxa de extinção regional.

### Por linhagem
- ID e ID parental;
- idade da linhagem;
- biomassa total;
- regiões ocupadas;
- média e variância das quatro características;
- taxa de crescimento no intervalo;
- mutações estimadas por geração e por mil anos;
- estado vivo/extinto.

### Por região
- abundância por espécie;
- ID de linhagem;
- média e variância genética;
- indicadores ambientais usados para explicar a seleção.

Não armazenar todos os estados anuais indefinidamente se isso comprometer memória ou desempenho. Definir intervalos de amostragem e eventos compactos. Relatórios finais podem guardar resumos, quantis e eventos relevantes.

---

## 7. Arquivos e responsabilidades sugeridos

A implementação futura deve começar pequena e aproveitar a organização atual.

| Arquivo | Mudança sugerida | Quando |
|---|---|---|
| longtime/long_sim.gd | Orquestrar seleção, mutação, deriva, migração e atualização de linhagens | Após integração ambiental |
| longtime/species.gd | Adicionar parâmetros de mutação por característica e limites/escala, após calibração | Etapa evolutiva |
| longtime/evolution.gd (novo, opcional) | Encapsular cálculos de mutação, variância e deriva | Se a lógica justificar módulo |
| longtime/lineages.gd (novo, opcional) | Encapsular ancestralidade, divergência, persistência e extinção | Após regras aprovadas |
| longtime/evolution_stats.gd (novo, opcional) | Acumular amostras e métricas | Etapa de instrumentação |
| tests/long_tests.gd | Manter regressões e adicionar testes determinísticos | Todas as etapas |
| tests/evolution_tests.gd (novo) | Testar mutação, variância, seleção, deriva, migração e linhagens | Antes da integração |

Os módulos separados são sugestões, não obrigação. Evitar fragmentação prematura: só criar arquivos quando houver responsabilidade clara e testes próprios.

---

## 8. Plano de implementação por etapas

A ordem respeita o roadmap já aprovado. Não implementar tudo de uma vez.

### Etapa 0 — Congelar baseline e medir o protótipo atual

- Registrar commit e branch usados.
- Executar testes atuais.
- Guardar resultados de referência com seeds fixas.
- Medir tempo para 10.000, 50.000 e 200.000 anos no protótipo.
- Exportar resumo de biomassa, ocupação, características e linhagens.

**Aceitação:** baseline repetível, resultados arquivados e custo medido.

### Etapa 1 — Completar o ambiente oficial

- Estabilizar o motor horário.
- Implementar hidrologia conectada, clima e Fuligem conforme decisões do projeto.
- Criar resumos anuais por região.
- Validar a biblioteca de anos-modelo antes de usá-la na escala de 200.000 anos.

**Dependência obrigatória:** a evolução final não deve ser calibrada contra o clima inventado atualmente em LongSim.

### Etapa 2 — Integrar o motor de tempo longo ao ambiente oficial

- Fazer LongSim consumir resumos anuais do motor horário.
- Remover gradualmente o ambiente sintético independente.
- Preservar seeds e testes de regressão.
- Confirmar que a mesma entrada ambiental produz os mesmos resultados com a mesma seed.

**Aceitação:** o motor longo não cria por conta própria temperatura, água ou exposição à Fuligem que deveriam vir do ambiente oficial.

### Etapa 3 — Instrumentar a evolução existente

- Registrar separadamente resposta seletiva, deriva e ruído atual.
- Definir unidades de geração e população efetiva.
- Acrescentar métricas de geração, mutação estimada e variância.
- Não mudar simultaneamente os parâmetros ecológicos.

**Aceitação:** cada mecanismo pode ser ligado/desligado em testes e seus efeitos são observáveis.

### Etapa 4 — Introduzir variância genética explícita

- Criar trait_variance por espécie e região.
- Definir inicialização por espécie e região.
- Atualizar migração com média e variância combinadas.
- Garantir limites e não negatividade.

**Aceitação:** variância permanece finita e não negativa; migração conserva a estatística combinada dentro da tolerância numérica.

### Etapa 5 — Separar mutação e deriva

- Implementar mutação gaussiana como contribuição à distribuição genética.
- Calibrar sigma por característica e espécie.
- Definir tamanho efetivo da população.
- Desligar mutação e deriva em testes de controle.
- Verificar que mutação zero não produz variação mutacional.

**Aceitação:** com seleção desligada e mutação ligada, a variância pode aumentar de forma controlada; com mutação e deriva desligadas, a distribuição só muda pela seleção explicitamente habilitada.

### Etapa 6 — Melhorar linhagens

- Preservar ID parental e histórico.
- Usar divergência normalizada nas quatro características.
- Exigir persistência temporal e tamanho populacional mínimo antes de fundar linhagem.
- Registrar extinção e duração.
- Evitar que uma linhagem regional seja confundida com espécie nova.

**Aceitação:** casos sintéticos controlados geram a divisão esperada; ruído transitório não gera divisão; linhagens extintas não reaparecem com o mesmo ID.

### Etapa 7 — Calibrar com experimentos controlados

Para cada cenário:
- executar pelo menos três seeds independentes;
- manter um controle sem mutação;
- testar seleção sem mutação e mutação sem seleção;
- comparar baixa, média e alta pressão ambiental;
- reportar mediana e intervalo, não somente uma execução;
- testar sensibilidade aos parâmetros.

**Aceitação:** comportamento reproduzível, explicável e robusto a pequenas alterações de seed. Não exigir que todas as espécies sobrevivam: extinção pode ser resultado legítimo, desde que explicável.

### Etapa 8 — Benchmark de longo prazo

- Rodar 200.000 anos com seeds e parâmetros documentados.
- Medir tempo total, memória e tamanho dos relatórios.
- Verificar ausência de NaN, infinito, populações negativas e IDs inválidos.
- Confirmar metas de desempenho aprovadas no projeto.

**Aceitação:** só declarar a meta de 200.000 anos atingida depois de benchmark real no hardware documentado e testes completos.

---

## 9. Testes automatizados necessários

1. **Mutação determinística:** mesma seed e parâmetros geram a mesma sequência.
2. **Mutação desligada:** sigma zero não adiciona variância.
3. **Limites:** características não ultrapassam limites específicos da espécie.
4. **Variância:** nunca negativa, NaN ou infinita.
5. **Seleção isolada:** com mutação e deriva desligadas, pressão seletiva sintética desloca a média na direção prevista.
6. **Deriva isolada:** efeito esperado aumenta quando o tamanho efetivo diminui, sem tendência direcional sistemática.
7. **Migração:** média e variância combinadas correspondem à fórmula ponderada.
8. **Linhagem:** divergência persistente funda descendente com parent ID correto.
9. **Persistência:** divergência breve não funda linhagem.
10. **Extinção:** linhagem sem populações vivas recebe ano de extinção.
11. **Escopo:** nenhuma característica ou espécie extra é criada implicitamente.
12. **Determinismo integrado:** mesmo ambiente, seed e parâmetros produzem resultados idênticos.
13. **Regressão de patógenos:** testes existentes continuam passando após integração.

---

## 10. Riscos e decisões que não devem ser tomadas automaticamente

- **Não copiar os valores do ALIEN.** Probabilidades, sigma e limiar de linhagem dependem da escala e da representação do outro simulador.
- **Não introduzir genes estruturais, redes neurais ou indivíduos persistentes.** Isso mudaria o modelo populacional aprovado.
- **Escopo histórico do estudo:** no momento do diagnóstico original, quatro características estavam aprovadas. Essa restrição foi posteriormente atualizada pela decisão documentada em DECISOES.md, que aprovou a quantidade de segmentos corporais como quinta característica. Não inferir que ela já esteja implementada.
- **Não criar espécies por simples divergência estatística.** Linhagem não é sinônimo de espécie.
- **Não calibrar evolução com o ambiente sintético atual.** Integração com o motor horário é pré-requisito.
- **Não interpretar maior variância como evolução necessariamente melhor.** Mutações podem ser neutras ou prejudiciais; a seleção deve determinar seus efeitos.
- **Não alterar a ordem do roadmap aprovado.** Primeiro ambiente oficial e integração; depois evolução e calibração.
- **Não sacrificar determinismo para acelerar processamento.** Otimizações devem preservar testes com seeds.

---

## 11. Critério de conclusão do estudo ALIEN

O estudo está concluído quando a equipe consegue explicar:

- como mutação, seleção e deriva são representadas no modelo agregado;
- como a variância genética é mantida e transmitida;
- como a migração combina distribuições;
- como uma linhagem é fundada, rastreada e extinta;
- como experimentos com controles e seeds validam resultados;
- como o custo computacional permanece compatível com 200.000 anos.

**Resultado:** aproveitar mutação gaussiana, herança associada a gerações, separação dos mecanismos evolutivos, ancestralidade de linhagens e metodologia experimental. Manter o modelo populacional regional e a arquitetura ambiental próprios do Evolution Simulator.

## Adendo — decisão posterior sobre morfologia segmentada (30/12/2026)

Este estudo foi escrito quando o escopo aprovado continha quatro características evolutivas. Posteriormente, o projeto aprovou uma quinta característica: **quantidade de segmentos corporais**. Este adendo atualiza o escopo da proposta sem alterar o diagnóstico histórico do código observado durante o estudo.

### Modelo morfológico aprovado

- A quantidade de segmentos é inteira e hereditária, com mutações raras de +1 ou −1. Limites anatômicos deverão ser definidos por espécie; não há um limite universal aprovado.
- Cada segmento oferece até dois espaços para apêndices.
- Quantidade de segmentos, ocupação dos espaços e tipo de apêndice são dimensões separadas. Exemplos de tipos incluem braços, pernas e asas. As regras genéticas detalhadas de ocupação e tipo ainda precisam ser especificadas.
- Árvores e Nepentes têm a característica como **não aplicável**, não como zero.
- Construção e manutenção de segmentos/apêndices, além de movimento e coordenação, impõem demanda metabólica. O custo deve afetar crescimento, reprodução ou sobrevivência pelo orçamento metabólico existente, sem criar uma segunda reserva de energia.

### Consequências para a adaptação das ideias do ALIEN

1. A arquitetura populacional agregada continua válida: não é necessário introduzir indivíduos persistentes ou genomas estruturais completos.
2. A quinta característica exige estender os vetores e estruturas de características, mas não deve ser tratada como um quinto número contínuo comum. É uma variável inteira com limites e mutações discretas.
3. A variância gaussiana proposta para características contínuas não deve ser aplicada automaticamente à contagem de segmentos. A distribuição dessa característica deve respeitar valores inteiros e limites anatômicos; uma representação por frequências ou outra estatística discreta deverá ser escolhida na implementação.
4. Apêndices não devem ser codificados como parte da contagem de segmentos. A capacidade máxima de dois espaços por segmento impõe uma restrição de consistência entre contagem e ocupação.
5. Custos morfológicos entram como demanda metabólica e pressão seletiva ecológica. Não devem ser adicionados como uma pontuação de fitness independente nem cobrados duas vezes.
6. Os testes de evolução deverão cobrir mutações discretas, limites por espécie, não aplicabilidade em plantas, ocupação dos espaços, compatibilidade anatômica e efeitos metabólicos.

**Estado de implementação:** decisão aprovada e documentada; ainda não implementada. O código descrito nas seções de diagnóstico deste estudo permanece como fotografia histórica do protótipo com quatro características. A arquitetura e o plano de implementação devem ser atualizados antes de codificar a quinta característica.

Consulte DECISOES.md para a decisão normativa vigente.

---

## 12. Referências

### ALIEN
- [Repositório principal](https://github.com/chrxh/alien)
- [Evolution experiments](https://github.com/chrxh/alien/blob/develop/resources/docs/evolution.md)
- [Mutations](https://github.com/chrxh/alien/blob/develop/resources/docs/mutations.md)
- [How life works](https://github.com/chrxh/alien/blob/develop/resources/docs/how-life-works.md)
- [Energy](https://github.com/chrxh/alien/blob/develop/resources/docs/energy.md)
- [Statistics interface](https://github.com/chrxh/alien/blob/develop/resources/docs/user-interface.md)
- [MutationProcessor.cuh — código fixado no commit e418208](https://github.com/chrxh/alien/blob/e4182087accfbb52eb7f9c7979e34bf30dbddc45/source/Engine/Impl/Kernels/MutationProcessor.cuh)

### Evolution Simulator
- [README](../README.md)
- [Arquitetura](ARQUITETURA.md)
- [Decisões aprovadas](DECISOES.md)
- [Protótipo de tempo longo](../longtime/README.md)
- [LongSim](../longtime/long_sim.gd)
- [Espécies](../longtime/species.gd)
- [Testes de tempo longo](../tests/long_tests.gd)

---

**Próximo estudo na sequência:** 2/7 — MayaSim.
