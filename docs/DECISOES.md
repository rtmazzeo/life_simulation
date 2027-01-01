# Decisões de projeto

Este documento registra **decisões aprovadas de escopo e modelagem**, não uma lista de funcionalidades já implementadas. O estado de implementação é indicado em cada seção e deve ser conferido no código e na [arquitetura](ARQUITETURA.md).

As decisões foram consolidadas a partir da entrevista de 29/12/2026 entre o autor e o Claude e das revisões posteriores. O que ainda está em avaliação permanece em [IDEIAS.md](IDEIAS.md).

## Legenda de estado

- **Implementado:** existe no código atual, sem implicar validação científica completa.
- **Parcial / protótipo:** existe uma implementação inicial, mas faltam integração, validação ou partes do comportamento.
- **Planejado:** decisão aprovada, ainda não implementada integralmente.
- **Em avaliação:** não é decisão aprovada; consultar `IDEIAS.md`.

## Propósito

- O projeto é um **simulador de evolução sólido** para o mundo criado pelo autor. A Várzea do Sol Manchado é o ambiente inicial, não o único.
- Rigor e testes valem mais que resultados chamativos.
- Humanos e povos inteligentes ficam **fora** da simulação.
- A ameaça a um humano é medida **nas criaturas**, em nível de desafio (ND) do D&D 5e. Os patógenos afetam **só criaturas**, e por isso não têm índice de ameaça a humano.
- A Várzea do Sol Manchado é o primeiro ambiente de referência; a arquitetura deve permitir outros biomas configuráveis.

## Organização do trabalho

- **Engine:** Godot 4.7.2, com `config/features` atualizado para 4.7.
- **Fluxo de entrega:** um branch por entrega, com Pull Request. O autor decide e realiza o merge.
- **Integração contínua:** GitHub Actions deve executar importação e testes no Godot 4.7.2 a cada Pull Request e atualização da branch principal. Falhas de importação ou testes não podem ser ignoradas.
- **Documentação:** README descreve o estado geral; `ARQUITETURA.md` distingue arquitetura implementada e arquitetura-alvo; este arquivo registra decisões aprovadas; `IDEIAS.md` guarda propostas não aprovadas.
- Os resultados antigos de 100.000 anos não são usados como resultados científicos. `docs/RESULTADOS_100MIL.md` e a pasta `longtime/` devem ser identificados como **protótipo** até a integração e validação do motor.

**Estado atual:** Godot 4.7.2, workflow e documentação-base já foram incorporados à `main`. A CI foi endurecida: a importação é obrigatória (sem `|| true`), `scripts/ci_godot.sh` falha também com erros na saída (o Godot sai 0 quando um recurso não carrega), `tests/carregamento_tests.gd` carrega todos os scripts/recursos e o workflow exige a suíte completa. Testes com limite de tempo seguem sujeitos a variação de carga do runner. Consulte [ARQUITETURA.md](ARQUITETURA.md).

## Ambiente

### Motor horário e integração

**Decisão aprovada:** o **motor horário da Várzea é a fonte oficial do ambiente**. Ele produz resumos anuais por região, incluindo temperatura, chuva, profundidade e duração de cheias, seca e exposição à Fuligem Mística.

O motor de tempo longo deve consumir esses resumos, e não manter um clima/ambiente independente. Para 200.000 anos, a proposta é avaliar uma **biblioteca de anos-modelo** (cerca de 50), sorteada e recombinada. Ela só poderá ser adotada após testes que demonstrem preservação de variabilidade, extremos, autocorrelação e dependências entre variáveis. A hipótese de biblioteca ainda não está validada.

**Estado atual — parcial:** o motor horário, hidrologia, clima, Fuligem Mística e agregação anual por região estão implementados. O motor de tempo longo ainda mantém ambiente simplificado próprio e não consome os resumos anuais.

### Hidrologia da Várzea

**Decisão aprovada — implementado:** a hidrologia deve representar escoamento lateral e uma rede conectada:

- rio permanente entra por uma borda, com pulso sazonal de cheia, e sai pela borda oposta;
- canal principal, corixos e conexões entre áreas alagadas;
- lagoas nas depressões e capões nas partes altas;
- inundação e retração sazonal;
- balanço de massa da água, incluindo entradas, armazenamento, evaporação, transferências e saídas pelas bordas.

**Estado atual — implementado:** a hidrologia conectada da Várzea está no código, incluindo canal principal, cheia sazonal, escoamento lateral, lagoas, corixos e balanço hídrico. Testes e benchmark estão documentados em `docs/HIDROLOGIA.md` e `docs/BENCHMARK.md`. Isso demonstra coerência interna e conservação testada, não calibração hidrológica científica.

### Clima

**Decisão aprovada — implementado em nível de protótipo:** desenvolver vento, umidade e chuva temporalmente e espacialmente coerentes, preservando reprodutibilidade. O sistema atual inclui chuva por eventos, frentes frias, ondas de calor, veranicos, vento, umidade e acoplamento da chuva da bacia à vazão do rio. A calibração contra observações reais permanece pendente; não é um modelo meteorológico completo.

### Desempenho

**Metas aprovadas:**
- **8 ms por hora simulada** no motor horário, com a configuração de benchmark documentada;
- **até 3 horas por execução de 200.000 anos**, com parâmetros e hardware do benchmark registrados.

As metas são critérios desejados, não desempenho já atingido. Primeiro medir e otimizar GDScript; só portar trechos para C++/GDExtension se as otimizações não forem suficientes. Benchmarks devem ser separados dos testes funcionais e não podem apenas imprimir resultados: devem falhar quando um limite obrigatório for ultrapassado.

## Fuligem Mística

**Decisão aprovada:** a Fuligem Mística é uma substância física única, com balanço de massa em seis reservatórios: **ar, solo, água, sedimento, vitrificado e removido**. Esta decomposição foi adotada pelo projeto a partir do adendo e fica oficializada por decisão do autor.

Cada reservatório guarda **massa separada por elemento**: fogo, gelo, eletricidade e putrefação. A lista de elementos é configurável. A fonte de emissão define o elemento ou a mistura. A escala de 0 a 100 representa a soma dos elementos.

Efeitos ambientais, cada um como parâmetro configurável:

- **Fogo:** aquece e resseca; fornece o calor arcano necessário à vitrificação.
- **Gelo:** esfria e forma crostas na água.
- **Eletricidade:** provoca descargas em tempestades que ressuspendem fuligem.
- **Putrefação:** decompõe matéria orgânica e reduz o oxigênio da água.

Correspondência com D&D 5e: fogo = fogo; gelo = frio; eletricidade = raio; putrefação = necrótico.

**Estado atual — implementado no motor horário:** seis reservatórios (ar, solo, água, sedimento, vitrificado e removido), massa por elemento (fogo, gelo, eletricidade e putrefação), fontes, transporte, transformações, efeitos ambientais e balanço de massa testado. O erro relativo documentado é da ordem de 10⁻⁵ %. Os parâmetros ainda não foram calibrados com dados reais. A representação simplificada no motor de tempo longo permanece até a integração. O custo com quatro elementos espalhados é 18,2 ms/h, acima da meta de 8 ms/h (ver `docs/BENCHMARK.md`).

## Criaturas e evolução

**Decisões aprovadas:**

- A evolução é **por população**: média e variação de cada característica por região, com seleção, deriva e mutação.
- As características evolutivas aprovadas são temperatura ideal, tolerância à seca, resistência à Fuligem Mística, tamanho e quantidade de segmentos corporais, respeitando a aplicabilidade por espécie.
- A lista oficial inicial tem **10 espécies**: árvore alagadiça, Nepentes, mosquito, libélula, peixe, besouro, barata, roedor, lacraia gigante e a criatura neutra de quatro patas.
- Espécies novas passam primeiro por `IDEIAS.md`; só entram no escopo depois de aprovação explícita.

**Estado atual — protótipo:** o motor de tempo longo contém populações regionais e mecanismos experimentais de dinâmica populacional/evolução. Essa implementação ainda não está integrada ao ambiente horário da Várzea nem validada como modelo ecológico final.

Atributos evoluíveis adicionais, habilidades por elemento e herança mendeliana continuam em avaliação em `IDEIAS.md`; não implementar sem nova decisão.


### Quinta característica: quantidade de segmentos corporais

**Decisão aprovada — planejado:** para criaturas com anatomia segmentada, a quantidade de segmentos corporais é uma característica evolutiva inteira, hereditária e distinta do tamanho corporal.

- **Variação hereditária:** mudanças raras de um segmento por vez (+1 ou −1), sujeitas a limites anatômicos que ainda deverão ser definidos por espécie. Não assumir agora um número mínimo ou máximo universal.
- **Capacidade de apêndices:** cada segmento oferece até dois espaços para apêndices. A quantidade de segmentos, a ocupação desses espaços e o tipo de apêndice são dimensões distintas do modelo; não devem ser condensadas em um único valor.
- **Tipos de apêndice:** exemplos incluem braços, pernas e asas. A lista, compatibilidades anatômicas, hereditariedade e regras de aquisição/perda dos tipos serão especificadas antes da implementação genética correspondente.
- **Aplicabilidade:** árvores e Nepentes não possuem essa característica; ela deve ser marcada como não aplicável, e não representada por zero como se fosse uma condição anatômica evolutiva.
- **Custos morfológicos:** construir e manter segmentos e apêndices aumenta a demanda metabólica. Apêndices também podem impor custos de movimento e coordenação. Esses custos devem reduzir recursos disponíveis para crescimento e reprodução ou elevar o risco de mortalidade, conforme o balanço energético do modelo.
- **Sem energia duplicada:** não criar uma reserva energética artificial apenas para cobrar custos morfológicos. Integrar a demanda ao orçamento metabólico já utilizado pelas populações.
- **Seleção:** os custos e benefícios funcionais devem atuar por meio dos processos ecológicos, sem uma pontuação universal de aptidão separada.

**Estado atual — planejado:** a decisão amplia de quatro para cinco características evolutivas aprovadas, mas ainda não está implementada no código. O motor de tempo longo continua com quatro características. Antes da implementação, definir limites por espécie, regras de ocupação e compatibilidade dos apêndices, parâmetros de custo e testes de regressão.

**Critérios mínimos de validação futura:** mutações reproduzíveis por seed; segmentos sempre inteiros e dentro dos limites da espécie; no máximo dois espaços por segmento; espécies vegetais com estado não aplicável; custos morfológicos contabilizados uma única vez; e demonstração de que maior custo pode afetar crescimento/reprodução sem produzir valores negativos ou instabilidade numérica.

## Patógenos

**Decisões aprovadas:**

- Três patógenos fictícios (respiratório, locomotor e nervoso), inicialmente transmitidos por mosquito.
- Patógenos afetam **somente criaturas**; plantas não são hospedeiras.
- Não existe índice de ameaça a humano para patógenos.
- Critério de persistência na calibração do protótipo: um patógeno é considerado endêmico numa semente se não for erradicado antes do ano 50.500 e, em pelo menos 80% das amostras (a cada 100 anos, de 1.500 a 50.500), a prevalência média nos hospedeiros competentes (afinidade de 0,3 ou mais, excluindo o mosquito) ficar entre 2% e 30%. O critério deve valer em pelo menos 2 das 3 sementes.
- Um teste automático deve conferir esse critério.

**Estado atual — calibração do protótipo concluída:** os três patógenos passaram em 3 de 3 sementes, com 100% das amostras dentro da faixa documentada em `CALIBRACAO_PATOGENOS.md`. Isso valida o comportamento do módulo no ambiente simplificado de teste, não os valores como parâmetros biológicos nem o comportamento na Várzea real.

**Próxima ação aprovada:** preservar o módulo e seus testes; depois da integração com o ambiente da Várzea, recalibrar os patógenos e repetir os experimentos com as sementes e controles definidos. Não tratar os números atuais como resultados finais.

## Resultados e ficha de D&D

- Cada cenário roda com **3 sementes mais 1 controle** sem patógenos, até os patógenos estarem calibrados no ambiente integrado. Depois disso o número de sementes será revisto.
- Relatórios mostram mediana e intervalo, com aviso quando as sementes divergem muito.
- A ficha segue o **D&D 5e padrão**, em português.
- Haverá uma ficha completa para a criatura de maior ameaça no último ano (mediana entre as sementes) e uma tabela compacta das outras nove.
- Enquanto os atributos de combate não evoluem, a ficha usa **modelos fixos por tipo de criatura**, escalados pelo tamanho evoluído e pela abundância, com aviso explícito dessa aproximação.

**Estado atual — planejado:** os critérios de relatório e ficha ainda dependem da integração e validação do motor de tempo longo.

## Ordem do roteiro

A ordem abaixo é a sequência aprovada. O estado de cada etapa deve ser atualizado quando houver implementação e evidência de teste.

0. **Patógenos no protótipo — concluído:** calibração experimental passou no critério de persistência em 3 de 3 sementes. Preservar o módulo; recalibrar após integração com a Várzea.
1. **Baseline e desempenho — em andamento:** confirmar CI/importação/regressão após PR #13 e tratar o custo da Fuligem, acima da meta de 8 ms/h.
2. **Hidrologia da Várzea — implementado:** canal, corixos, escoamento lateral, cheias, lagoas e balanço hídrico; calibração científica ainda pendente.
3. **Clima — implementado em nível de protótipo:** chuva por eventos, frentes, ondas de calor, veranicos, vento, umidade e acoplamento hidrológico; calibração observacional pendente.
4. **Fuligem Mística — implementado:** seis reservatórios oficiais, massa por elemento, transporte e efeitos no motor horário; parâmetros sem calibração e custo acima da meta.
5. **Resumos anuais — implementado:** agregação regional e exportação CSV; falta validar preservação de extremos/dependências e integrar ao motor de tempo longo.
6. **Motor de tempo longo integrado — planejado:** substituir o ambiente simplificado independente por dados derivados da Várzea; validar a biblioteca de anos-modelo.
7. **Recalibração biológica — planejado:** recalibrar patógenos e validar evolução, controles e sensibilidade no ambiente integrado.
8. **Experimentos de 200.000 anos — planejado:** executar com sementes, controles, relatórios estatísticos e condições reproduzíveis documentadas.

Qualquer mudança nesta ordem ou nos critérios deve ser registrada neste arquivo antes de orientar uma nova entrega.
