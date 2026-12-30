# Estudo de implementação — Lenia

**Projeto analisado:** [Chakazul/Lenia](https://github.com/Chakazul/Lenia)  
**Autor:** Bert Wang-Chak Chan  
**Licença do repositório:** MIT  
**Versão-base examinada:** branch `master`, código Python `LeniaF.py` (família v3.6), com consulta ao README, às variantes n-dimensionais/multicanais e aos artigos associados.  
**Data do estudo:** 30/12/2026  
**Projeto-alvo:** `rtmazzeo/life_simulation`, Godot 4.7.2 / GDScript.

> **Escopo:** estudo técnico e proposta de adaptação. Nenhum código do Lenia foi copiado para o Evolution Simulator e nenhuma funcionalidade foi implementada por este documento.

---

## 1. Resumo executivo

Lenia é uma família de autômatos celulares contínuos, criada para produzir padrões autônomos com aparência de formas de vida. Em vez de células binárias que nascem ou morrem, cada posição de uma grade guarda um valor contínuo de atividade entre 0 e 1. A cada passo, o sistema calcula a influência de uma vizinhança circular por convolução, transforma essa influência em crescimento ou redução e atualiza o campo.

O projeto é especialmente interessante por cinco motivos:

1. **Interações espaciais locais:** uma regra simples de vizinhança pode gerar estruturas complexas, movimento, rotação, divisão e outras dinâmicas emergentes.
2. **Separação entre campo, interação e resposta:** estado local, kernel de vizinhança e função de crescimento são componentes independentes.
3. **Múltiplos kernels e canais:** diferentes relações podem ser combinadas sem misturar seus parâmetros.
4. **Instrumentação científica:** o código calcula massa, crescimento, raio de giração, deslocamento, velocidade, rotação, simetria e outras estatísticas.
5. **Busca experimental:** o trabalho associado ao Lenia relata busca semiautomática de parâmetros e padrões, inclusive com algoritmos genéticos. Isso é uma busca externa por configurações interessantes, não um mecanismo de evolução biológica interno ao autômato.

**Conclusão para o Evolution Simulator:** Lenia não deve substituir o motor ecológico/populacional nem ser incorporado ao núcleo de evolução. Seu maior valor é oferecer ideias para um futuro experimento espacial de organismos como campos contínuos, para visualização de morfologia/dinâmica e, com cautela, para modelos locais de dispersão. A arquitetura atual do simulador — populações agregadas por espécie e região, ambiente físico e orçamento ecológico — resolve outro problema.

---

## 2. O que Lenia modela

Lenia é descrito pelo autor como um autômato celular com espaço, tempo e estados contínuos (na implementação, discretizados numericamente em uma grade). Cada célula espacial contém uma atividade (A(x,t)\in[0,1]).

O modelo básico possui três operações:

1. **Convolução:** calcular quanto da atividade da vizinhança alcança cada posição.
2. **Função de crescimento:** transformar o potencial local em uma taxa positiva ou negativa.
3. **Atualização limitada:** adicionar uma fração dessa taxa ao estado e manter o valor no intervalo permitido.

Forma compacta:

\[
U(x,t)=(K*A)(x,t)
\]

\[
G(x,t)=g(U(x,t);\mu,\sigma)
\]

\[
A(x,t+\Delta t)=\operatorname{clip}\left(A(x,t)+\Delta t\,G(x,t),0,1\right)
\]

Onde:

- (A): campo de atividade;
- (K): kernel espacial normalizado;
- (U): potencial produzido pela vizinhança;
- (g): função de crescimento;
- (μ) e (σ): parâmetros que definem a faixa de potencial favorável;
- (Δt=1/T): tamanho do passo temporal.

A atividade não é diretamente uma população de animais, energia ou biomassa ecológica. É o estado matemático do autômato. A interpretação biológica é uma analogia de vida artificial, não uma equivalência com organismos reais.

### 2.1 Kernel espacial

O kernel define como a atividade de posições vizinhas contribui para o potencial local. No Lenia clássico, ele é radial: a influência depende da distância ao centro e é organizada em anéis concêntricos.

O código permite construir o perfil a partir de um núcleo suave e de pesos para anéis. O kernel é normalizado pela soma dos seus valores, de modo que o potencial seja uma média ponderada, e não simplesmente uma soma que cresce com o tamanho da vizinhança.

A família de funções de núcleo inclui perfis polinomiais, exponenciais e em degrau. A variante mais recente também permite definir anéis com raio, largura e peso próprios.

### 2.2 Função de crescimento

O potencial local é convertido em crescimento por uma função com uma região favorável em torno de μ. Quando o potencial está próximo do valor preferido, o campo tende a crescer; longe dessa faixa, tende a diminuir.

A implementação disponibiliza funções polinomiais, gaussianas/exponenciais e em degrau. A função gaussiana tem a forma:

\[
g(U;\mu,\sigma)=2\exp\left(-\frac{(U-\mu)^2}{2\sigma^2}\right)-1
\]

Ela produz valores entre aproximadamente −1 e +1. Isso cria uma resposta local não linear: nem pouca nem muita influência é necessariamente favorável; existe uma faixa intermediária que sustenta o padrão.

### 2.3 Atualização e estabilidade

O incremento temporal (1/T) controla a intensidade da atualização. Após somar crescimento ao estado, o código limita os valores ao intervalo [0,1]. Também oferece alternativas de clipping suave, ruído e quantização.

Esses recursos são importantes para explorar variantes do autômato, mas não devem ser confundidos com processos metabólicos. O clipping é uma restrição matemática do estado, não um mecanismo de conservação de energia ou matéria.

---

## 3. Arquitetura e implementação encontradas no código

O repositório oferece implementações em Python, MATLAB e JavaScript, além de notebook Jupyter. O README identifica Python como a versão mais rápida e com suporte a GPU; JavaScript como a versão original com mais recursos de interface. O código Python examinado concentra o motor em uma classe de autômato e separa a análise estatística em uma classe `Analyzer`.

### 3.1 Ciclo computacional

A sequência principal do código Python é:

1. Criar o campo de atividade e carregar a configuração do padrão.
2. Construir a matriz de distâncias em relação ao centro.
3. Gerar o kernel espacial para cada interação.
4. Normalizar cada kernel pela soma.
5. Calcular e armazenar a transformada de Fourier dos kernels.
6. Em cada passo, transformar os campos de entrada.
7. Multiplicar no domínio da frequência pelo kernel correspondente.
8. Aplicar a transformada inversa para recuperar o potencial espacial.
9. Aplicar a função de crescimento.
10. Somar as contribuições dos kernels/canais.
11. Atualizar os campos, aplicar limites e registrar o tempo/geração.

A transformada de Fourier é usada para acelerar a convolução em grades grandes. Em termos gerais, a convolução direta custa aproximadamente o número de posições multiplicado pelo tamanho da vizinhança; a abordagem FFT troca isso por transformadas e multiplicações no domínio da frequência.

**Atenção a bordas:** a implementação usa FFT sobre matrizes de tamanho finito, sem que o código principal faça um padding espacial para eliminar a periodicidade. A convolução FFT corresponde, portanto, a uma vizinhança periódica/toroidal: a borda de um lado interage com a borda oposta. Isso é adequado para certos experimentos de autômato, mas não representa automaticamente uma paisagem ecológica com fronteiras, rios ou barreiras físicas.

### 3.2 Múltiplos kernels

A extensão multikernel permite que mais de uma regra de vizinhança atue sobre os campos. Cada kernel pode ter seu próprio conjunto de parâmetros, potencial e função de contribuição. Isso permite construir padrões cuja dinâmica depende de várias escalas ou perfis de interação.

**O que isso não significa:** os kernels não são automaticamente espécies, níveis tróficos ou grupos biológicos. São operadores matemáticos de interação.

### 3.3 Múltiplos canais

A extensão multicanal mantém mais de um campo de atividade. Os parâmetros de cada kernel identificam um canal de origem e um canal de destino. Assim, uma atividade em um campo pode influenciar o crescimento de outro campo.

Essa arquitetura aproxima o sistema de uma rede recorrente de convoluções. No artigo de extensão, os autores relatam padrões com divisão de trabalho e diferenciação de tipos de células virtuais, além de autorreplicação e ingestão. Esses fenômenos são emergentes das regras e dos parâmetros; não correspondem a uma anatomia ou metabolismo explicitamente codificados.

### 3.4 Dimensões

O código generaliza o autômato para 2D, 3D e 4D (e estrutura para dimensões superiores). A mesma lógica de campo, kernel e crescimento é aplicada em grades multidimensionais. Isso demonstra flexibilidade matemática, mas o custo de memória e processamento cresce rapidamente com o número de dimensões e com a resolução.

### 3.5 Aceleração

O código pré-calcula kernels e suas transformadas, reutilizando-as entre passos enquanto os parâmetros não mudam. Também possui caminhos CPU e GPU por meio de bibliotecas numéricas externas.

A principal lição de engenharia é **pré-calcular tudo que depende apenas dos parâmetros fixos**. Não é necessário recalcular a matriz de distâncias, o kernel normalizado ou sua FFT a cada passo.

---

## 4. Instrumentação e análise

O Lenia não se limita a renderizar padrões. A classe `Analyzer` calcula medidas que permitem distinguir comportamentos e acompanhar mudanças:

- massa total do padrão (soma da atividade);
- crescimento total;
- centro de massa;
- raio de giração, relacionado à dispersão espacial da massa;
- distância entre centro de massa e centro de crescimento;
- deslocamento e velocidade;
- velocidade angular/rotação;
- assimetria de massa;
- simetria rotacional;
- análise espectral e recorrência em rotinas específicas.

O código também inclui ferramentas para detectar objetos, picos e regiões conectadas, além de exportar séries estatísticas.

**Lição transferível:** toda nova dinâmica do Evolution Simulator deve nascer acompanhada de observáveis. Não basta olhar a animação ou o resultado final; é preciso medir massa, distribuição, deslocamento, estabilidade, extinção e comportamento ao longo do tempo.

Entretanto, as métricas do Lenia não devem ser transplantadas sem tradução. “Massa” no Lenia é soma de atividade do campo; no Evolution Simulator, biomassa/população e reservas ambientais possuem semântica e balanços próprios.

---

## 5. Busca de formas e relação com evolução

O artigo *Lenia and Expanded Universe* descreve extensões dimensionais, multikernel e multicanal e relata o uso de busca semiautomática (por exemplo, algoritmos genéticos) para encontrar padrões e comportamentos.

É importante separar dois níveis:

- **Dinâmica interna:** o autômato evolui seu campo de atividade segundo kernels e funções de crescimento fixados.
- **Busca externa:** um procedimento experimental varia parâmetros ou configurações, avalia os resultados e procura combinações que gerem padrões desejados.

A segunda camada pode usar seleção de candidatos, mas não transforma automaticamente a primeira em evolução darwiniana. O Lenia básico não contém, por si só, genótipos herdáveis de indivíduos, reprodução biológica, mutação de organismos, competição por recursos, metabolismo ou ecologia de espécies.

Para o Evolution Simulator, essa distinção é essencial. Nosso projeto precisa simular populações hereditárias submetidas a ambiente, competição, predação, doença e orçamento energético. A busca externa do Lenia pode inspirar experimentos de calibração de parâmetros, mas não substitui esses mecanismos.

---

## 6. Comparação com o Evolution Simulator

| Dimensão | Lenia | Evolution Simulator |
|---|---|---|
| Unidade de estado | Atividade contínua em cada posição da grade | População por espécie e região; estado ambiental por célula |
| Objetivo | Formas autônomas e vida artificial matemática | Ecossistema e evolução de populações |
| Espaço | Grade de campo, com convolução | Grade ambiental e regiões agregadas no motor de tempo longo |
| Tempo | Passos pequenos e repetidos | Motor ambiental horário; motor longo com um passo por ano |
| Interação | Kernel espacial e função de crescimento | Recursos, desempenho ambiental, dieta, predação, competição, migração e patógenos |
| Hereditariedade | Não existe no autômato básico | Médias de características hereditárias por população regional |
| Mutação | Não é parte da regra básica; pode existir na busca externa | Mutação/deriva na evolução populacional |
| Energia | Não há orçamento metabólico ecológico explícito | Crescimento, mortalidade, alimentação e custos ecológicos modelados por parâmetros |
| Espécies | Canais/campos não equivalem automaticamente a espécies | Dez espécies com papéis e dietas definidos |
| Ambiente físico | Campo matemático abstrato | Várzea configurável, com clima e hidrologia em desenvolvimento |
| Resultado | Padrões, movimentos e auto-organização | Dinâmica de populações, linhagens, extinções e ecossistema |

### 6.1 Estado atual do código-alvo observado

No commit/branch consultado para este estudo, `longtime/long_sim.gd` utiliza:

- grade regional 8×8;
- populações agregadas por espécie e região;
- quatro características médias: temperatura ideal, tolerância à seca, resistência à Fuligem Mística e tamanho;
- desempenho ambiental, alimentação, predação, mortalidade, migração, deriva e mutação;
- divisão de linhagens baseada em distância de características em verificações periódicas.

`longtime/species.gd` define dez espécies, produtores, dietas, taxas de crescimento/mortalidade/competição, necessidades de água e parâmetros por espécie.

O projeto também possui um motor ambiental horário em grade 2D, mas a arquitetura documentada informa que o motor longo ainda não consome resumos ambientais anuais desse motor. Essa separação continua sendo uma limitação prioritária, não algo que Lenia resolva.

**Nota de escopo:** a decisão posterior que aprovou segmentos corporais como quinta característica está documentada em um PR separado no momento deste estudo. O código consultado ainda declara quatro características; a quinta não deve ser descrita como implementada.

---

## 7. O que podemos aproveitar

### 7.1 Separação explícita entre interação e resposta — alta utilidade conceitual

Manter separadas as funções que calculam a influência ambiental e as funções que traduzem essa influência em resposta biológica. No projeto, isso reforça a separação entre:

- ambiente físico (temperatura, água, Fuligem);
- disponibilidade de recursos;
- resposta de cada espécie;
- dinâmica populacional;
- evolução hereditária.

Não é necessário usar convolução para isso. A lição é arquitetural: cada processo deve ter entrada, saída, unidades e testes definidos.

### 7.2 Instrumentação de comportamento — alta utilidade

Adicionar relatórios para medir, por espécie e região:

- população total e distribuição espacial;
- crescimento bruto e mortalidade;
- dispersão espacial e centro de distribuição;
- velocidade de expansão/contração da área ocupada;
- migração líquida;
- estabilidade e variabilidade entre seeds;
- surgimento, persistência e extinção de linhagens.

Essas medidas podem ser implementadas diretamente sobre os arrays populacionais atuais, sem introduzir o motor Lenia.

### 7.3 Busca experimental de parâmetros — utilidade futura

A ideia de busca automatizada pode ser aplicada a calibração, mas somente depois de haver métricas-alvo claras e testes de validade. Um experimento poderia comparar conjuntos de parâmetros para uma espécie ou para a teia alimentar, usando várias seeds e penalizando resultados instáveis.

Não iniciar uma busca genética de parâmetros antes de:
1. integrar o motor longo ao ambiente oficial;
2. definir métricas e faixas biologicamente plausíveis;
3. garantir reprodutibilidade;
4. separar dados de calibração dos dados usados para validação.

### 7.4 Kernels espaciais — uso restrito e experimental

Um kernel normalizado pode inspirar uma distribuição espacial de influência ou dispersão, por exemplo para estudar uma hipótese de propagação local. Mas qualquer uso no ecossistema deve respeitar:

- conservação de massa quando o processo representa transferência de matéria;
- fronteiras reais e barreiras do terreno;
- direção do fluxo quando determinada pela gravidade ou hidrologia;
- escalas e unidades físicas;
- distinção entre dispersão, crescimento e mortalidade.

Para hidrologia, um kernel radial isotrópico seria inadequado como substituto de escoamento dirigido por relevo e rede de drenagem. Para patógenos, uma função de dispersão pode ser uma hipótese adicional, mas não deve substituir transmissão, suscetibilidade, duração infecciosa e dinâmica epidemiológica.

---

## 8. O que não devemos importar

1. **Não substituir populações por campos de atividade.** Isso apagaria a distinção entre espécie, população, biomassa, recurso e indivíduo conceitual.
2. **Não tratar canais como espécies.** Um canal Lenia é um campo matemático; não carrega automaticamente dieta, reprodução ou hereditariedade.
3. **Não usar o crescimento Lenia como metabolismo.** A função (g(U)) não é balanço de energia nem conversão de alimento.
4. **Não importar a convolução FFT para o motor horário agora.** O projeto não possui atualmente uma necessidade demonstrada que justifique essa dependência e complexidade.
5. **Não adotar bordas periódicas no mundo ecológico.** A conexão artificial entre bordas opostas não representa a Várzea.
6. **Não introduzir 3D/4D como prioridade.** O custo de memória e processamento seria alto e não resolve a lacuna de integração ambiental.
7. **Não chamar busca de parâmetros de evolução biológica.** São problemas diferentes e devem permanecer separados na documentação e nos relatórios.

---

## 9. Proposta de experimentos para o nosso projeto

A recomendação é **não alterar o motor principal**. Se houver interesse em explorar Lenia, criar um protótipo independente, descartável e claramente rotulado como experimento de vida artificial espacial.

### Experimento L1 — reprodução mínima do Lenia (opcional)

Objetivo: verificar se conseguimos reproduzir a regra matemática básica numa grade pequena.

- Uma matriz 2D de atividade entre 0 e 1.
- Um kernel radial com um anel.
- Kernel normalizado.
- Função de crescimento gaussiana.
- Atualização com passo fixo e clipping.
- Seed explícita para condições iniciais e ruído.
- Testes de limites, soma do kernel, determinismo e estabilidade numérica.

Implementar primeiro uma convolução direta em grade pequena, apenas para validar a matemática. Não assumir que ela terá desempenho adequado para grades grandes.

### Experimento L2 — comparar métodos de convolução (somente se L1 justificar)

Comparar convolução direta e FFT em grades e raios diferentes. Medir tempo, memória e erro numérico. Antes de escolher FFT, definir tratamento explícito das bordas (periódica, refletida ou sem influência fora do mapa).

### Experimento L3 — observabilidade

Registrar massa do campo, centroide, raio de giração, velocidade e persistência. Comparar séries entre seeds e configurações.

### Critério para encerrar

Se o protótipo não oferecer uma pergunta científica concreta para o Evolution Simulator, não promover o experimento à arquitetura oficial. O valor do estudo pode permanecer como referência conceitual e de instrumentação.

---

## 10. Plano de implementação recomendado para o Evolution Simulator

Ordem recomendada:

1. **Não implementar Lenia no motor principal.**
2. Concluir a estabilização e os benchmarks da arquitetura atual.
3. Completar hidrologia, clima e Fuligem Mística, conforme as decisões já aprovadas.
4. Integrar o motor longo aos resumos ambientais anuais oficiais.
5. Atualizar e validar a evolução populacional, incluindo a quinta característica de segmentos corporais aprovada.
6. Só então decidir se há uma pergunta de pesquisa que justifique um protótipo espacial de campos contínuos.
7. Se aprovado, manter o protótipo em pasta/módulo isolado, com testes e benchmarks próprios; não misturar seus dados com os resultados oficiais de ecologia.

**Prioridade:** baixa para implementação; média/alta como referência de modelagem espacial, instrumentação e busca experimental.

---

## 11. Código e materiais que podem ser consultados

| Material | O que oferece | Recomendação |
|---|---|---|
| [Python/LeniaF.py](https://github.com/Chakazul/Lenia/blob/master/Python/LeniaF.py) | Implementação mais avançada examinada: kernels livres, múltiplas dimensões, kernels e canais, FFT e análise | Consultar como referência algorítmica; não copiar a classe inteira |
| [Python/LeniaND.py](https://github.com/Chakazul/Lenia/blob/master/Python/LeniaND.py) | Versão n-dimensional anterior, com núcleo do autômato mais fácil de estudar | Melhor ponto de entrada para compreender a regra |
| [Python/animals.json](https://github.com/Chakazul/Lenia/blob/master/Python/animals.json) | Catálogo de configurações/padrões | Útil para condições iniciais e reprodução de experimentos |
| [Python/animals3D.json](https://github.com/Chakazul/Lenia/blob/master/Python/animals3D.json) | Configurações tridimensionais | Apenas referência futura |
| [Jupyter/Lenia.ipynb](https://github.com/Chakazul/Lenia/blob/master/Jupyter/Lenia.ipynb) | Demonstração didática do fluxo básico | Bom para entender a matemática em versão reduzida |
| [LICENSE.md](https://github.com/Chakazul/Lenia/blob/master/LICENSE.md) | Licença MIT | Permite reutilização conforme condições da licença, incluindo preservação do aviso de copyright e licença |

### Reutilização de código

A licença MIT do repositório permite uso, cópia, modificação e distribuição, inclusive em software proprietário, desde que o aviso de copyright e o texto da licença sejam preservados nas cópias ou partes substanciais. Isso não significa que a reutilização seja tecnicamente recomendada.

Para o Evolution Simulator, a recomendação é reimplementar apenas a matemática mínima se um experimento independente for aprovado. A implementação original depende de NumPy, SciPy, scikit-image, Pillow e componentes opcionais de GPU/FFT, enquanto o projeto-alvo usa Godot/GDScript. Copiar o motor Python integral criaria uma dependência e uma arquitetura paralela desnecessárias.

---

## 12. Referências

1. Chan, Bert Wang. **Lenia: Biology of Artificial Life**. *Complex Systems*, 28(3), 2019. [Artigo](https://www.complex-systems.com/abstracts/v28_i03_a01/) · [PDF](https://content.wolfram.com/sites/13/2019/10/28-3-1.pdf) · [arXiv](https://arxiv.org/abs/1812.05433).
2. Chan, Bert Wang. **Lenia and Expanded Universe**. Proceedings of ALIFE 2020. [arXiv](https://arxiv.org/abs/2005.03742) · [Repositório e histórico das extensões](https://github.com/Chakazul/Lenia).
3. Chan, Bert Wang. **Chakazul/Lenia — código-fonte**. [GitHub](https://github.com/Chakazul/Lenia).
4. **Appendix for Lenia: Biology of Artificial Life** — pseudocódigo da construção do kernel e do ciclo de atualização. [PDF](https://wpmedia.wolfram.com/sites/13/2019/10/28-3-1-Appendix.pdf).

---

## 13. Conclusão

Lenia demonstra como interações locais contínuas e regras matemáticas simples podem produzir padrões espaciais complexos e persistentes. Suas maiores contribuições para o Evolution Simulator são metodológicas: separar interação de resposta, pré-calcular estruturas estáticas, medir o comportamento em vez de apenas visualizá-lo e explorar parâmetros por experimentos reproduzíveis.

Mas Lenia não é um simulador ecológico darwiniano. Não possui, em sua regra básica, espécies com genótipos, reprodução, metabolismo, recursos ou seleção natural. Por isso, não devemos substituir ou remodelar nosso motor populacional para imitar sua arquitetura.

**Decisão recomendada:** encerrar o estudo como referência técnica concluída; não incorporar Lenia ao núcleo do simulador. Manter aberta apenas a possibilidade de um protótipo isolado de vida artificial espacial, caso surja uma hipótese concreta que ele possa testar.

---

## Apêndice A — pseudocódigo mínimo de referência

O fluxo essencial do Lenia clássico pode ser resumido assim:

```text
kernel = construir_kernel_radial(parametros)
kernel = kernel / soma(kernel)

repetir a cada passo:
    potencial = convolucao(campo, kernel)
    crescimento = funcao_crescimento(potencial, mu, sigma)
    novo_campo = limitar(campo + dt * crescimento, 0, 1)
    campo = novo_campo
```

Este pseudocódigo é uma descrição do algoritmo, não código pronto para ser integrado ao projeto.
