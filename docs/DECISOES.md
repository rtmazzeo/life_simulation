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

**Estado atual:** Godot 4.7.2, workflow e documentação-base já foram incorporados à `main`. A cobertura efetiva dos testes e o tratamento de falhas do workflow ainda precisam ser verificados e fortalecidos. Consulte [ARQUITETURA.md](ARQUITETURA.md).

## Ambiente

### Motor horário e integração

**Decisão aprovada — planejado:** o **motor horário da Várzea é a fonte oficial do ambiente**. Ele deve gerar resumos anuais por região, incluindo temperatura, profundidade e duração de cheias, seca e exposição à Fuligem Mística.

O motor de tempo longo deve consumir esses resumos, e não manter um clima/ambiente independente. Para 200.000 anos, a proposta aprovada é usar uma **biblioteca de anos-modelo** (cerca de 50), sorteada e recombinada, e refeita quando a Fuligem Mística alterar o ambiente. A biblioteca só poderá ser adotada após testes que demonstrem que preserva variabilidade, extremos e dependências relevantes.

**Estado atual — parcial:** há um motor horário com relógio, ciclo solar, temperatura e fundação hidrológica local. O motor de tempo longo ainda mantém ambiente simplificado próprio e não consome resumos anuais da Várzea.

### Hidrologia da Várzea

**Decisão aprovada — planejado:** a hidrologia deve ganhar escoamento lateral e uma rede conectada:

- rio permanente entra por uma borda, com pulso sazonal de cheia, e sai pela borda oposta;
- canal principal, corixos e conexões entre áreas alagadas;
- lagoas nas depressões e capões nas partes altas;
- inundação e retração sazonal;
- balanço de massa da água, incluindo entradas, armazenamento, evaporação, transferências e saídas pelas bordas.

**Estado atual — parcial:** existem reservatórios locais de água no solo, subterrânea e superficial, precipitação parametrizada, infiltração, evaporação, percolação e liberação subterrânea. Ainda não há roteamento lateral funcional, rede de rios/corixos ou pulso de inundação conectado. Não considerar a hidrologia completa até que os fluxos estejam implementados e testados.

### Clima

**Decisão aprovada — planejado:** desenvolver vento, umidade e chuva espacialmente coerentes. A precipitação configurada atual não deve ser descrita como um modelo meteorológico completo. A implementação deve preservar reprodutibilidade e permitir validação dos totais, sazonalidade e variabilidade espacial.

### Desempenho

**Metas aprovadas:**
- **8 ms por hora simulada** no motor horário, com a configuração de benchmark documentada;
- **até 3 horas por execução de 200.000 anos**, com parâmetros e hardware do benchmark registrados.

As metas são critérios desejados, não desempenho já atingido. Primeiro medir e otimizar GDScript; só portar trechos para C++/GDExtension se as otimizações não forem suficientes. Benchmarks devem ser separados dos testes funcionais e não podem apenas imprimir resultados: devem falhar quando um limite obrigatório for ultrapassado.

## Fuligem Mística

**Decisão aprovada — planejado:** a Fuligem Mística continua sendo uma substância física única, com balanço de massa nos seis reservatórios definidos no adendo do projeto.

Cada reservatório guarda **massa separada por elemento**: fogo, gelo, eletricidade e putrefação. A lista de elementos é configurável. A fonte de emissão define o elemento ou a mistura. A escala de 0 a 100 representa a soma dos elementos.

Efeitos ambientais, cada um como parâmetro configurável:

- **Fogo:** aquece e resseca; fornece o calor arcano necessário à vitrificação.
- **Gelo:** esfria e forma crostas na água.
- **Eletricidade:** provoca descargas em tempestades que ressuspendem fuligem.
- **Putrefação:** decompõe matéria orgânica e reduz o oxigênio da água.

Correspondência com D&D 5e: fogo = fogo; gelo = frio; eletricidade = raio; putrefação = necrótico.

**Estado atual:** o sistema físico está implementado no motor horário (`docs/FULIGEM.md`): seis reservatórios, massa por elemento, transporte, efeitos e balanço de massa testado. A lista dos seis reservatórios é interpretação (o adendo não os numera) e precisa de confirmação. A representação simplificada do motor de tempo longo ainda existe e será substituída na integração. Desempenho acima da meta (ver `docs/BENCHMARK.md`).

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
1. **Estabilização e desempenho — em andamento:** validar workflow, importação e testes; medir gargalos; otimizar GDScript para as metas de desempenho.
2. **Hidrologia da Várzea — planejado:** implementar rio, corixos, escoamento lateral, cheias, lagoas e balanço de massa.
3. **Clima — planejado:** implementar e validar vento, umidade e chuva espacialmente coerente.
4. **Fuligem Mística — implementado (aguardando merge):** seis reservatórios, massa por elemento, transporte e efeitos no motor horário; parâmetros sem calibração; custo acima de 8 ms/h.
5. **Resumos anuais e integração — em andamento:** resumos regionais implementados (`docs/RESUMOS_ANUAIS.md`); faltam a biblioteca de anos-modelo e a conexão ao motor de tempo longo.
6. **Motor de tempo longo integrado — planejado:** substituir o ambiente simplificado independente por dados derivados da Várzea; validar a biblioteca de anos-modelo.
7. **Recalibração biológica — planejado:** recalibrar patógenos e validar evolução, controles e sensibilidade no ambiente integrado.
8. **Experimentos de 200.000 anos — planejado:** executar com sementes, controles, relatórios estatísticos e condições reproduzíveis documentadas.

Qualquer mudança nesta ordem ou nos critérios deve ser registrada neste arquivo antes de orientar uma nova entrega.
