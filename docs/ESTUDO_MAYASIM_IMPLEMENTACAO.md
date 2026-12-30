# Estudo 2/7 — MayaSim: proposta de implementação no Evolution Simulator

**Status:** estudo concluído; proposta técnica, ainda não implementada  
**Projeto de referência:** [pik-copan/MayaSim](https://github.com/pik-copan/MayaSim)  
**Revisão analisada:** commit \`ac7de5776f946c63e269ec764b94af1944bf2475\`  
**Projeto-alvo:** [rtmazzeo/life_simulation](https://github.com/rtmazzeo/life_simulation)  
**Revisão do projeto-alvo consultada:** commit \`d18c545bde65262b48b72edccb92f24c22a3b55a\`  
**Engine-alvo:** Godot 4.7.2 / GDScript

> Este documento registra uma análise e uma proposta de adaptação. Nenhum código do Evolution Simulator foi alterado por este estudo. As propostas precisam ser implementadas, testadas e calibradas antes de serem consideradas parte do modelo validado.

---

## 1. Resumo executivo

MayaSim é um modelo socioecológico espacial que combina grade ambiental, autômatos celulares, agentes e redes. Seu maior valor para o Evolution Simulator não está nos assentamentos humanos, agricultura ou comércio, mas em como conecta processos ambientais e ecológicos em escalas diferentes.

Os mecanismos mais úteis para nosso projeto são:

1. **Roteamento espacial de água superficial:** chuva e relevo determinam caminhos de escoamento, acumulação e áreas de água parada.
2. **Acoplamento entre água, temperatura e produtividade:** condições ambientais limitantes afetam a produtividade local.
3. **Sucessão ecológica espacial:** estados de vegetação mudam com o tempo, memória local e vizinhança.
4. **Degradação e recuperação em ritmos distintos:** processos rápidos e lentos são representados separadamente.
5. **Métricas espaciais e agregadas:** resultados locais são resumidos por região e pelo sistema inteiro.
6. **Experimentos de sensibilidade:** parâmetros são variados em conjuntos controlados, com múltiplas execuções.

A adaptação deve respeitar as decisões já aprovadas para o Evolution Simulator:

- a Várzea do Sol Manchado é o primeiro bioma, não o único;
- o motor ambiental é horário e o estado espacial está em \`WorldState\`;
- a hidrologia precisa ter rede conectada, rio, corixos, lagoas, pulso de cheia e balanço de massa;
- o motor de tempo longo deve consumir resumos anuais do ambiente horário;
- humanos e povos inteligentes ficam fora da simulação;
- a evolução continua baseada nas dez espécies e quatro características aprovadas.

**Conclusão principal:** MayaSim oferece uma referência útil para organizar os acoplamentos ecológicos e pensar em água superficial, sucessão e escalas temporais. Seu algoritmo de água pode inspirar a construção de uma rede de fluxo, mas não deve ser copiado literalmente nem tratado como um modelo hidrológico completo.

## 2. O que é MayaSim

O repositório descreve MayaSim como um modelo integrado de agentes, autômatos celulares e redes, aplicado à sociedade maia antiga na península de Yucatán. A paisagem é uma grade espacial baseada em camadas geográficas, e os assentamentos interagem com floresta, agricultura, água, produtividade e redes de comércio.

O código Python atual é uma reimplementação e extensão de um modelo anterior em NetLogo. O núcleo está em \`mayasim/model/core.py\`, parâmetros em \`mayasim/model/parameters.py\` e o roteamento hidrológico em uma extensão Fortran.

Referências:
- [Repositório MayaSim](https://github.com/pik-copan/MayaSim/tree/ac7de5776f946c63e269ec764b94af1944bf2475)
- [README](https://github.com/pik-copan/MayaSim/blob/ac7de5776f946c63e269ec764b94af1944bf2475/README.md)
- [Artigo MayaSim — JASSS, 2013](https://doi.org/10.18564/jasss.2305)
- [Descrição do modelo no CoMSES](https://www.comses.net/codebases/3063/releases/1.3.0/)

### 2.1 O que não é transferível

MayaSim foi concebido para estudar uma sociedade humana histórica. Portanto, estes módulos não devem ser importados para o Evolution Simulator:

- assentamentos como agentes;
- demografia humana;
- agricultura e cultivo;
- degradação do solo causada por lavouras;
- renda, comércio e redes de assentamentos;
- migração de pessoas;
- indicadores de colapso de civilização.

O valor transferível está nas relações biofísicas e na metodologia de modelagem, não no cenário histórico.

---

## 3. Ordem de execução do MayaSim

O código executa, em cada passo anual, uma sequência de processos ambientais e socioeconômicos. A parte biofísica inclui:

1. atualizar precipitação;
2. calcular produtividade primária líquida (NPP);
3. atualizar sucessão florestal;
4. calcular fluxo superficial de água;
5. calcular produtividade agrícola e serviços ecossistêmicos.

Depois disso, o modelo atualiza agricultura, solo, assentamentos, população e redes.

No código Python atual, a sequência de chamadas em \`Core.run()\` é explícita. O artigo também apresenta uma tabela de ordem dos processos biofísicos e antropogênicos.

Referências:
- [core.py — Core.run()](https://github.com/pik-copan/MayaSim/blob/ac7de5776f946c63e269ec764b94af1944bf2475/mayasim/model/core.py)
- [Artigo JASSS — sequência de processos](https://www.jasss.org/16/4/11/11.pdf)

**Lição para nosso projeto:** a ordem dos sistemas precisa ser explícita e documentada, porque a saída de um processo pode ser entrada de outro. No entanto, não devemos copiar a ordem de MayaSim cegamente. Nosso motor é horário; o roteiro aprovado prioriza completar a hidrologia e depois o clima. A ordem final deverá refletir dependências físicas reais e ser validada com testes.

---

## 4. Hidrologia: o mecanismo mais relevante

### 4.1 Como MayaSim calcula o fluxo superficial

MayaSim usa precipitação e elevação para calcular caminhos potenciais de água superficial.

A rotina Fortran \`f90waterflow\` trabalha, de forma resumida, assim:

1. cada célula terrestre gera um volume móvel de água correspondente à precipitação local;
2. a rotina examina a vizinhança de 3×3;
3. cada volume se move para a célula vizinha com menor elevação somada ao volume de água acumulado;
4. a água acumulada altera a superfície hidráulica usada na iteração seguinte;
5. se o volume não encontra uma posição mais baixa, tende a permanecer acumulado, formando padrões de água parada;
6. o processo é repetido por 100 iterações.

A rotina produz duas grades:
- \`flow\`: volume que atravessou cada célula;
- \`water\`: volume acumulado que termina em cada célula após as iterações.

Referências:
- [f90routines.f90 — f90waterflow](https://github.com/pik-copan/MayaSim/blob/ac7de5776f946c63e269ec764b94af1944bf2475/mayasim/model/_ext/f90routines.f90)
- [core.py — get_waterflow()](https://github.com/pik-copan/MayaSim/blob/ac7de5776f946c63e269ec764b94af1944bf2475/mayasim/model/core.py)
- [Artigo JASSS — Surface-flow hydrology](https://www.jasss.org/16/4/11/11.pdf)

### 4.2 O que é aproveitável

O princípio espacial é importante: água não deve permanecer isolada na célula onde caiu. O relevo cria caminhos preferenciais, convergências, zonas de acumulação e áreas potencialmente alagadas.

Isso se conecta diretamente à meta aprovada para a Várzea:

- rio principal atravessando o mapa;
- corixos;
- conexões entre áreas alagadas;
- lagoas nas depressões;
- inundação e retração sazonal;
- água que entra, fica armazenada, evapora, infiltra, se transfere ou sai pelas bordas.

A contribuição mais importante de MayaSim é mostrar como uma grade de relevo pode gerar uma estrutura hidrológica espacial em vez de usar apenas reservatórios independentes por célula.

### 4.3 Limitações do algoritmo MayaSim

O algoritmo é uma aproximação de roteamento, não um modelo hidrodinâmico completo.

Limitações observadas na implementação e reconhecidas no artigo:

- não representa explicitamente infiltração heterogênea por célula no roteamento;
- usa precipitação e elevação como base principal do fluxo;
- não possui um balanço completo com os reservatórios de solo e aquífero que já existem em nosso projeto;
- a rotina usa um número fixo de 100 iterações;
- não representa velocidade, profundidade e capacidade de canal como variáveis físicas completas;
- a água parada é inferida pelo comportamento do roteamento, sem um modelo detalhado de lagoas com armazenamento e extravasamento;
- não é o mesmo que uma simulação horária de cheia com entrada e saída de rio.

O artigo destaca que a infiltração foi simplificada por falta de dados espaciais adequados e tratada como uma taxa constante.

**Decisão recomendada:** aproveitar o conceito de roteamento condicionado pelo relevo, mas desenvolver um sistema próprio, explícito e conservativo para a Várzea.

### 4.4 Como isso se encaixa no nosso código atual

No estado consultado:

- \`hydrology/hydrology.gd\` calcula chuva horária, infiltração, evaporação, percolação e liberação subterrânea local;
- \`core/world_state.gd\` mantém água no solo, água subterrânea e água superficial em milímetros equivalentes por célula;
- \`runoff_mm_hour\` existe, mas atualmente recebe zero;
- \`total_runoff_out_mm\` existe como diagnóstico, mas ainda não representa uma rede de fluxo funcional;
- não existe transferência lateral entre células;
- \`terrain/generator.gd\` produz altitude, gradientes, inclinação e classes de solo;
- os testes atuais verificam determinismo e limites dos reservatórios, mas não testam roteamento, cheias ou conservação de massa com fluxo lateral.

Portanto, MayaSim não exige que criemos uma arquitetura nova. O ponto de integração natural continua sendo o sistema hidrológico e o estado compartilhado já existentes.

---

## 5. Proposta de roteamento hidrológico para a Várzea

### 5.1 Separar o processo em fases

A implementação futura deve separar:

1. **Entrada:** chuva local e entrada do rio pela borda definida.
2. **Infiltração:** transferência da superfície para o solo conforme classe de solo, saturação e capacidade.
3. **Geração de excesso:** água que não infiltra ou que extravasa dos reservatórios.
4. **Roteamento lateral:** transferência entre células segundo relevo, canais e conectividade.
5. **Armazenamento:** acumulação em depressões, lagoas e áreas alagáveis.
6. **Troca com aquífero:** infiltração profunda e descarga subterrânea, mantendo o balanço.
7. **Saída:** água que deixa o mapa pela borda de jusante.
8. **Diagnóstico:** entradas, saídas, transferências e variação dos estoques.

A ordem exata de infiltração e roteamento precisa ser definida por passo físico e testada. Não se deve contar a mesma água simultaneamente como infiltração e escoamento.

### 5.2 Representação física

As quantidades existentes são lâminas equivalentes em milímetros por célula. Para transferir água entre células com segurança, o cálculo interno deve converter lâmina em volume:

\`\`\`text
volume_m3 = lâmina_mm / 1000 × área_da_célula_m2
\`\`\`

Depois do transporte, converter o volume recebido de volta para lâmina na célula de destino.

Isso evita que uma transferência entre células seja confundida com a soma de profundidades sem considerar área.

### 5.3 Direção do fluxo

A primeira versão pode construir uma rede de drenagem determinística a partir da elevação:

- identificar vizinhos conectados;
- calcular declive para cada candidato;
- escolher direção de maior declive descendente ou distribuir fluxo entre múltiplos vizinhos;
- tratar depressões e áreas planas explicitamente;
- impedir ciclos no grafo de drenagem;
- preservar as conexões dos canais definidos no bioma.

**D8:** envia o fluxo para o vizinho de maior declive. É simples, rápido e fácil de testar, mas pode produzir linhas artificiais muito concentradas.

**MFD (Multiple Flow Direction):** divide o fluxo entre vizinhos descendentes, ponderando pelo declive. Produz distribuição mais espalhada, mas exige cuidado para conservar massa e evitar que o mesmo volume seja contado várias vezes.

**Recomendação:** começar com D8 como baseline de validação, mas projetar a interface para permitir MFD depois. A escolha final deve ser feita comparando mapas de fluxo, estabilidade e custo.

### 5.4 Depressões, lagoas e áreas planas

Não preencher automaticamente todas as depressões do terreno: algumas devem ser lagoas ou áreas de retenção da várzea.

O modelo precisa distinguir:
- depressão fechada que armazena água;
- depressão que extravasa ao atingir uma cota;
- canal conectado;
- área alagável sazonal;
- terreno plano com fluxo lento ou ambíguo.

Cada área de armazenamento deve ter cota de fundo, área/capacidade, nível atual e conexão de extravasamento. Esses parâmetros podem ser derivados do terreno ou configurados no bioma.

### 5.5 Rio principal e corixos

A decisão de projeto já prevê um rio permanente que entra por uma borda e sai pela borda oposta, com pulso sazonal.

O rio não deve ser simulado como simples chuva concentrada. Deve ter:
- células/canais identificados;
- vazão de entrada por calendário ou curva sazonal;
- propagação da água ao longo do canal;
- extravasamento para áreas alagáveis;
- retorno/retração quando o nível cai;
- saída medida na borda de jusante.

Corixos podem funcionar como canais secundários conectados ao rio e às depressões. A topologia precisa ser armazenada ou derivada uma vez, não recalculada sem necessidade a cada hora.

### 5.6 Pseudocódigo ilustrativo

O exemplo abaixo descreve a conservação do transporte, não uma implementação pronta:

~~~gdscript
func route_surface_water(world: WorldState, dt_hours: float) -> void:
    var outgoing := PackedFloat64Array()
    outgoing.resize(world.size())

    # A ordem deve seguir uma topologia de drenagem sem ciclos.
    for cell in drainage_order:
        var available_m3 := mm_to_m3(
            world.surface_water_mm[cell],
            cell_area_m2
        )

        var transfer_m3 := minf(
            available_m3,
            routing_limit_m3(cell, dt_hours)
        )

        var target := downstream[cell]
        if target >= 0:
            outgoing[cell] += transfer_m3
            incoming[target] += transfer_m3
        else:
            boundary_outflow_m3 += transfer_m3

    # Aplicar transferências depois de calcular os fluxos,
    # evitando que a ordem de iteração altere o resultado.
    apply_fluxes(world, outgoing, incoming)
~~~

A implementação real deve evitar arrays temporários excessivos e definir corretamente o tratamento de depressões, canais, múltiplos destinos e fluxo de borda.

### 5.7 Balanço de massa obrigatório

Para cada passo:

\`\`\`text
água_final =
    água_inicial
  + chuva
  + entrada_rio
  + outras_entradas
  - evaporação
  - saída_pelas_bordas
  - outras_saídas
\`\`\`

Transferências internas entre células não podem alterar a água total do mundo.

O erro de balanço deve ser calculado e testado em milímetros equivalentes ou metros cúbicos, com tolerância numérica documentada.

---

## 6. Produtividade primária e condições limitantes

### 6.1 Como MayaSim calcula NPP

O código usa uma função simplificada de produtividade primária líquida, limitada por temperatura e precipitação. A forma geral é:

~~~text
NPP = escala × mínimo(
    resposta_saturante_à_chuva,
    resposta_logística_à_temperatura
)
~~~

A ideia é que um fator limitante possa restringir a produtividade mesmo quando o outro é favorável.

Referências:
- [core.py — get_npp()](https://github.com/pik-copan/MayaSim/blob/ac7de5776f946c63e269ec764b94af1944bf2475/mayasim/model/core.py)
- [Artigo JASSS — produtividade primária](https://www.jasss.org/16/4/11/11.pdf)

### 6.2 O que podemos aproveitar

A estrutura de fatores limitantes é interessante para a Várzea:

- temperatura;
- água disponível no solo;
- duração/profundidade de inundação;
- luz;
- fertilidade ou condição do solo;
- eventualmente exposição à Fuligem Mística.

A produtividade ambiental pode influenciar o crescimento das espécies, sem criar uma nova característica hereditária.

### 6.3 O que não devemos copiar

A equação e seus coeficientes foram calibrados para o contexto e os dados geográficos do MayaSim. Não devem ser usados diretamente para nossa Várzea.

Além disso, a função do MayaSim usa precipitação como proxy de água disponível, enquanto nosso projeto já distingue água superficial, solo e aquífero. Para nós, a disponibilidade hídrica deve vir do estado hidrológico real, e não apenas da chuva acumulada.

**Recomendação:** quando a camada ecológica de produtividade for planejada, usar uma função por espécie ou grupo funcional que considere água no solo, temperatura, luz, inundação e solo. Calibrar cada resposta com experimentos isolados.

---

## 7. Sucessão florestal como autômato celular

### 7.1 Estados de vegetação no MayaSim

MayaSim usa três estados de floresta:

1. área desmatada;
2. vegetação secundária em regeneração;
3. floresta madura/clímax.

A degradação pode ocorrer por uma probabilidade natural aumentada pela presença de assentamentos próximos. A regeneração depende de memória/tempo desde a perturbação, produtividade local e número de vizinhos em estado de floresta madura.

O algoritmo é executado várias vezes dentro de cada passo do modelo, e a vegetação tem memória de quanto tempo passou desde a mudança de estado.

Referência:
- [core.py — evolve_forest()](https://github.com/pik-copan/MayaSim/blob/ac7de5776f946c63e269ec764b94af1944bf2475/mayasim/model/core.py)

### 7.2 O que é aproveitável

O conceito de sucessão com memória e vizinhança pode ajudar a representar:
- regeneração após perturbações;
- recuperação lenta de habitats;
- fragmentação de áreas vegetadas;
- dependência de conectividade entre manchas maduras;
- diferença entre recuperação rápida de cobertura e recuperação lenta de estrutura ecológica.

### 7.3 Cuidado com redundância no nosso projeto

Nosso simulador já representa espécies, incluindo uma árvore alagadiça, por populações regionais. Criar um segundo sistema independente de “estado da floresta” pode duplicar a representação da vegetação e produzir inconsistências.

**Recomendação:** não criar agora um autômato celular separado de floresta. Primeiro integrar a espécie vegetal ao ambiente hidrológico. Se houver necessidade de representar estrutura de habitat que não seja equivalente à biomassa da árvore, um estado de sucessão poderá ser considerado depois, derivado ou acoplado à população vegetal.

Também não copiar a pressão de desmatamento humano do MayaSim: humanos estão fora do escopo. Perturbações naturais ou mágicas só devem ser modeladas quando existirem como processos aprovados no nosso projeto.

---

## 8. Processos rápidos e lentos

Uma contribuição metodológica importante de MayaSim é separar processos por escalas temporais.

No modelo de referência:
- cobertura do solo e conexões mudam relativamente rápido;
- demografia e clima mudam em escala intermediária;
- degradação e recuperação do solo são processos lentos.

Para a Várzea, uma separação equivalente pode ser:

| Processo | Escala recomendada | Observação |
|---|---|---|
| Chuva, evaporação, infiltração | Horária | Já pertence ao motor ambiental horário. |
| Roteamento superficial e nível de canais | Horária ou sub-horária | Deve respeitar estabilidade numérica e conservação. |
| Pulso de cheia e retração | Horas a estações | Resultado acumulado do fluxo e da vazão do rio. |
| Umidade do solo e aquífero | Horas a anos | Reservatórios com memória. |
| Produtividade ecológica | Diária, mensal ou sazonal | Pode ser resumida em indicadores anuais. |
| Crescimento e mortalidade populacional | Sazonal/anual | Compatível com motor de tempo longo após integração. |
| Sucessão e recuperação de habitat | Anos a décadas | Só se houver estado ecológico separado e justificado. |
| Evolução hereditária | Gerações | Deve usar as quatro características já aprovadas. |

Não usar o passo anual do MayaSim para substituir o relógio horário do nosso motor.

---

## 9. Métricas e experimentos

### 9.1 Métricas ambientais sugeridas

MayaSim registra tanto variáveis espaciais quanto agregados temporais. Para a Várzea, recomenda-se acompanhar:

**Água**
- precipitação total;
- evaporação;
- infiltração;
- percolação;
- água armazenada no solo;
- água subterrânea;
- água superficial;
- vazão por canal;
- entrada e saída pelas bordas;
- duração e profundidade de inundação;
- erro do balanço hídrico.

**Paisagem**
- área inundada;
- área de lagoas;
- extensão de canais ativos;
- conectividade entre áreas alagadas;
- distribuição espacial da umidade do solo.

**Ecologia**
- produtividade por região;
- biomassa por espécie;
- ocupação regional;
- duração de condições críticas;
- eventos de estresse hídrico, térmico e de inundação.

Não registrar cada campo completo em todos os anos de uma execução de 200.000 anos sem avaliar custo de memória. Usar amostragem, resumos anuais e eventos relevantes.

### 9.2 Plano de experimentos

Antes de calibrar a evolução, testar o ambiente isoladamente:

1. mapa com chuva uniforme e relevo simples;
2. mapa com uma depressão fechada;
3. mapa com uma depressão que extravasa;
4. canal reto entre entrada e saída;
5. canal com corixo lateral;
6. chuva intensa e curta;
7. cheia sazonal com retração;
8. infiltração diferente por classe de solo;
9. mesma configuração com diferentes seeds de terreno;
10. execução longa para verificar estabilidade e conservação.

Para cada cenário, comparar controles e variações de um parâmetro por vez. Repetir seeds quando houver aleatoriedade.

O objetivo não é reproduzir os resultados do MayaSim, mas demonstrar que nossas regras físicas funcionam e que suas consequências ecológicas são explicáveis.

---

## 10. Diagnóstico do Evolution Simulator no commit consultado

### 10.1 Arquivos relevantes

| Arquivo | Estado observado | Relação com MayaSim |
|---|---|---|
| \`core/world_state.gd\` | Grade e arrays ambientais; água em mm por célula | Base adequada para receber fluxos, níveis e diagnósticos. |
| \`hydrology/hydrology.gd\` | Chuva, infiltração, evaporação, percolação e descarga subterrânea local | Principal ponto de evolução; ainda não roteia água lateralmente. |
| \`terrain/generator.gd\` | Relevo, gradientes, declive e classes de solo | Fornece dados para derivar rede de drenagem. |
| \`climate/temperature.gd\` | Temperatura com inércia térmica, ciclo sazonal e efeito de altitude | Pode alimentar produtividade e resumos anuais. |
| \`core/simulation.gd\` | Ordem de execução: relógio, ciclo solar, temperatura, hidrologia | Deve manter dependências explícitas ao adicionar processos. |
| \`tests/run_tests.gd\` | Determinismo, limites de reservatórios, chuva/evaporação e desempenho | Precisa de testes hidrológicos espaciais e de conservação. |
| \`longtime/long_sim.gd\` | Protótipo anual com ambiente simplificado próprio | Não deve ser integrado até consumir resumos ambientais anuais reais. |

### 10.2 O que já existe

- grade espacial configurável;
- relevo com altitude, gradientes e inclinação;
- classes de solo;
- chuva sazonal parametrizada;
- reservatórios de água no solo, subterrânea e superficial;
- infiltração limitada por tipo de solo;
- evaporação influenciada por temperatura e luz;
- percolação e descarga subterrânea local;
- determinismo por seed nos testes atuais.

### 10.3 O que ainda falta

- fluxo lateral entre células;
- grafo ou rede de drenagem;
- depressões e armazenamento de lagoas;
- rio principal com entrada e saída;
- corixos;
- pulso de cheia conectado;
- troca de água entre canais e áreas alagáveis;
- medição física de vazão;
- conservação de massa incluindo transferências e fronteiras;
- duração/profundidade de inundação por célula;
- testes específicos de roteamento.

O sistema atual é uma fundação hidrológica local, não uma hidrologia de várzea completa.

---

## 11. Arquivos e responsabilidades sugeridos

A implementação futura deve aproveitar a arquitetura existente e evitar criar sistemas paralelos.

| Arquivo | Mudança sugerida | Prioridade |
|---|---|---|
| \`hydrology/hydrology.gd\` | Manter processos locais e coordenar infiltração, armazenamento, roteamento e balanço | Alta |
| \`core/world_state.gd\` | Acrescentar apenas campos necessários: vazão/fluxo por célula, nível de água ou duração de inundação, conforme desenho físico | Alta |
| \`terrain/generator.gd\` | Fornecer dados e auxiliares para a rede de drenagem; não recalcular topologia todo passo | Alta |
| \`hydrology/drainage_network.gd\` (novo, candidato) | Construir direções, vizinhanças, ordem topológica e conexões de canais | Alta, se separar responsabilidade ajudar |
| \`hydrology/wetlands.gd\` (novo, opcional) | Armazenamento e extravasamento de depressões/áreas alagáveis | Depois do roteamento básico |
| \`biome/biome_config.gd\` | Parâmetros de rio, canais, área de armazenamento e vazão sazonal | Conforme o modelo físico |
| \`tests/hydrology_tests.gd\` (novo) | Testes de fluxo, depressões, canais, balanço de massa e estabilidade | Antes de integrar |
| \`core/simulation.gd\` | Atualizar ordem dos sistemas somente quando as dependências forem definidas | Depois dos testes unitários |

Os nomes são sugestões. Não criar todos os módulos de uma vez; separar apenas quando houver responsabilidade clara.

---

## 12. Plano de implementação recomendado

A ordem respeita o roadmap já aprovado para o projeto.

### Etapa 0 — Congelar baseline hidrológico

- Registrar commit e branch.
- Executar os testes atuais.
- Guardar os estoques e fluxos atuais com seeds fixas.
- Medir custo por hora simulada.
- Definir tolerância numérica para o balanço de água.

**Aceitação:** baseline repetível e erro de balanço do modelo local conhecido.

### Etapa 1 — Definir geometria e unidades

- Confirmar tamanho físico de cada célula.
- Definir conversão entre mm, m³ e vazão por hora.
- Definir convenção de bordas e vizinhança.
- Definir como altitude, canais e depressões são representados.

**Aceitação:** testes de conversão e conservação em uma única célula e em duas células.

### Etapa 2 — Criar rede de drenagem estática

- Construir direção de fluxo a partir do relevo.
- Tratar células planas e depressões.
- Detectar e impedir ciclos.
- Armazenar uma ordem de processamento válida.
- Recalcular a rede apenas quando o terreno ou os canais mudarem.

**Aceitação:** mapa de teste com declive simples direciona água corretamente; depressões são reconhecidas; não há ciclos no grafo.

### Etapa 3 — Roteamento de água superficial

- Transferir volume entre células.
- Respeitar capacidade/limite temporal de fluxo.
- Atualizar água superficial e vazão.
- Medir saída nas bordas.
- Garantir que transferências internas conservem massa.

**Aceitação:** em mapas artificiais, a água chega aos destinos esperados e o erro do balanço fica dentro da tolerância.

### Etapa 4 — Depressões, lagoas e áreas alagáveis

- Criar armazenamento em depressões.
- Definir cotas de extravasamento.
- Ligar áreas de armazenamento aos canais.
- Registrar profundidade e duração de inundação.

**Aceitação:** lagoa acumula, atinge extravasamento e esvazia de forma estável; nenhuma água desaparece sem saída contabilizada.

### Etapa 5 — Rio e corixos

- Configurar entrada de rio por uma borda e saída pela oposta.
- Definir vazão sazonal.
- Conectar corixos e áreas inundáveis.
- Testar cheias, propagação e retração.

**Aceitação:** entrada, armazenamento e saída fecham o balanço; o pulso sazonal é repetível.

### Etapa 6 — Validar hidrologia e desempenho

- Executar cenários artificiais e seeds diferentes.
- Comparar padrões de fluxo com mapas esperados e, quando houver, referências geográficas.
- Testar longo período sem crescimento de erro numérico.
- Medir custo em 96×96 e nas resoluções planejadas.

**Aceitação:** conservação, estabilidade, determinismo e desempenho documentados.

### Etapa 7 — Clima e produtividade

Depois de a hidrologia estar estável:
- ampliar clima conforme o roadmap;
- gerar água disponível e duração de inundação como indicadores;
- construir produtividade ambiental com fatores limitantes;
- validar respostas isoladas de temperatura, água e luz.

**Aceitação:** as funções ecológicas respondem de maneira previsível a experimentos controlados.

### Etapa 8 — Resumos anuais e integração ecológica

- resumir temperatura, chuva, água no solo, cheia, seca e Fuligem por região;
- criar resumos anuais que preservem extremos e duração dos eventos;
- integrar o motor longo apenas depois de validar esses resumos;
- manter a evolução populacional separada da dinâmica horária.

**Aceitação:** mesma sequência de resumos e mesma seed reproduzem a mesma evolução no motor longo.

---

## 13. Testes automatizados necessários

1. **Conversão de unidades:** mm por célula para m³ e retorno sem perda significativa.
2. **Fluxo em declive simples:** a água percorre o caminho esperado.
3. **Convergência:** dois tributários somam seus volumes sem duplicação.
4. **Depressão fechada:** água acumula sem desaparecer.
5. **Depressão com extravasamento:** água só sai após atingir a cota.
6. **Canal:** a água segue o canal conectado.
7. **Borda de saída:** fluxo que deixa o mapa é contabilizado.
8. **Conservação:** água final = inicial + entradas − saídas, dentro da tolerância.
9. **Infiltração:** classes de solo respeitam suas capacidades e não criam água.
10. **Evaporação:** nunca remove mais água do que está disponível.
11. **Cheia:** duração e profundidade respondem à vazão sazonal.
12. **Determinismo:** mesma seed, mapa e parâmetros produzem os mesmos resultados.
13. **Estabilidade:** nenhum NaN, infinito ou reservatório negativo após execução longa.
14. **Desempenho:** custo por hora permanece dentro das metas definidas pelo projeto.
15. **Regressão:** testes ambientais e do motor longo continuam passando.

---

## 14. Licença e reutilização de código

O repositório MayaSim contém licença **GNU GPL-3.0**. O repositório do Evolution Simulator, no estado consultado, não apresenta um arquivo de licença na raiz.

Por isso, a recomendação deste estudo é:

- reutilizar conceitos, relações matemáticas documentadas e ideias de arquitetura;
- implementar o roteamento de forma independente em GDScript;
- não copiar trechos do código Python ou Fortran para o projeto sem antes decidir a licença do Evolution Simulator e verificar compatibilidade;
- se futuramente houver interesse em incorporar código GPL-3.0, avaliar as obrigações de distribuição e compatibilidade com a licença escolhida.

Esta seção é um alerta técnico de licenciamento, não uma opinião jurídica.

Referências:
- [MayaSim LICENSE.md](https://github.com/pik-copan/MayaSim/blob/ac7de5776f946c63e269ec764b94af1944bf2475/LICENSE.md)
- [GNU GPL versão 3](https://www.gnu.org/licenses/gpl-3.0.html)

---

## 15. Decisões recomendadas e decisões não tomadas

### Recomendações deste estudo

1. Usar MayaSim como referência para acoplamento de processos ecológicos, não como arquitetura-base.
2. Priorizar rede de drenagem, fluxo lateral, depressões, canais e balanço hídrico.
3. Manter as quantidades em unidades físicas coerentes e converter mm para volume durante transferências.
4. Começar com um roteamento D8 testável e deixar espaço para MFD após comparação.
5. Derivar produtividade das condições ambientais reais da Várzea, não copiar a equação calibrada do MayaSim.
6. Não criar um autômato florestal independente antes de esclarecer sua relação com a população da árvore alagadiça.
7. Não importar assentamentos, agricultura, comércio ou demografia humana.
8. Não copiar código GPL-3.0 sem resolver a política de licenciamento do projeto.

### Não aprovado por este estudo

- adotar D8 como algoritmo final;
- adotar MFD;
- criar uma camada independente de floresta;
- alterar espécies ou características;
- alterar o roadmap ambiental;
- importar código ou dados geográficos do MayaSim.

Essas escolhas exigem evidência experimental e, quando necessário, decisão explícita do autor.

---

## 16. Resultado do estudo MayaSim

O estudo mostra que o maior ganho para o Evolution Simulator é transformar a hidrologia de um conjunto de reservatórios locais em uma rede espacial conectada, com transferência de volume, armazenamento em depressões, canais, áreas alagáveis e balanço de massa.

Também reforça a importância de:
- acoplamento explícito entre processos;
- sucessão e recuperação com memória temporal;
- separação entre escalas rápidas e lentas;
- métricas espaciais e agregadas;
- calibração por experimentos controlados.

**Ação recomendada:** usar as conclusões deste documento como referência durante a futura etapa de hidrologia. Não interromper o desenvolvimento paralelo atual nem começar a implementar a proposta antes de concluir a estabilização e a sequência de trabalho aprovada.

**Próximo estudo na sequência:** 3/7 — Avida.

## 17. Referências

### MayaSim
- [Repositório principal — revisão analisada](https://github.com/pik-copan/MayaSim/tree/ac7de5776f946c63e269ec764b94af1944bf2475)
- [README](https://github.com/pik-copan/MayaSim/blob/ac7de5776f946c63e269ec764b94af1944bf2475/README.md)
- [core.py](https://github.com/pik-copan/MayaSim/blob/ac7de5776f946c63e269ec764b94af1944bf2475/mayasim/model/core.py)
- [parameters.py](https://github.com/pik-copan/MayaSim/blob/ac7de5776f946c63e269ec764b94af1944bf2475/mayasim/model/parameters.py)
- [f90routines.f90](https://github.com/pik-copan/MayaSim/blob/ac7de5776f946c63e269ec764b94af1944bf2475/mayasim/model/_ext/f90routines.f90)
- [Artigo JASSS — DOI 10.18564/jasss.2305](https://doi.org/10.18564/jasss.2305)
- [Descrição no CoMSES](https://www.comses.net/codebases/3063/releases/1.3.0/)

### Evolution Simulator
- [README](../../README.md)
- [Arquitetura](ARQUITETURA.md)
- [Decisões aprovadas](DECISOES.md)
- [WorldState](../../core/world_state.gd)
- [Hydrology](../../hydrology/hydrology.gd)
- [TerrainGenerator](../../terrain/generator.gd)
- [Temperature](../../climate/temperature.gd)
- [Testes ambientais](../../tests/run_tests.gd)
- [LongSim](../../longtime/long_sim.gd)

---

**Fim do estudo 2/7 — MayaSim.**
