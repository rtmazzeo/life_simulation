# Evolution Simulator

Simulador de evolução e ecossistemas em 2D, desenvolvido em **Godot 4.7.2** com GDScript. O projeto busca construir um ambiente físico coerente e testável para, posteriormente, estudar a evolução de populações de criaturas ao longo de milhares de anos.

A **Várzea do Sol Manchado** é o primeiro ambiente de referência. A arquitetura deve permitir outros biomas no futuro.

> **Estado do projeto:** fundação ambiental horária implementada com hidrologia conectada, clima integrado, Fuligem Mística e resumos ambientais anuais por região. A integração desses resumos ao motor de tempo longo ainda está pendente. Resultados antigos do motor de tempo longo são protótipos, não resultados científicos finais.

## Requisitos

- Godot **4.7.2** (versão usada no desenvolvimento e na integração contínua).
- Git, para obter e atualizar o repositório.

## Como abrir

1. Abra o Godot 4.7.2.
2. Escolha **Importar** e selecione o arquivo `project.godot` deste repositório.
3. Aguarde a importação dos recursos.
4. Execute o projeto com **F6/F5**, conforme a cena selecionada ou a cena principal configurada.

Para executar pelo terminal, na raiz do repositório:

```bash
godot --path . 
```

Se o executável não estiver no PATH, substitua `godot` pelo caminho do executável Godot 4.7.2 instalado no sistema.

## Testes

Execute os comandos a partir da raiz do projeto:

```bash
# Importar recursos em modo headless
godot --headless --path . --import

# Testes automatizados principais
godot --headless --path . -s tests/run_tests.gd

# Testes de longa duração
godot --headless --path . -s tests/long_tests.gd

# Testes específicos da calibração de patógenos
godot --headless --path . -s tests/pathogen_tests.gd

# Hidrologia (rio, cheia, balanço de massa) e clima (chuva, eventos, temperatura)
godot --headless --path . -s tests/hydrology_tests.gd
godot --headless --path . -s tests/climate_tests.gd

# Benchmark de desempenho do motor ambiental (não faz parte do CI)
godot --headless --path . -s benchmarks/benchmark_ambiente.gd -- 2 1 2 3
```

O workflow em `.github/workflows/testes.yml` executa verificações com Godot 4.7.2 em eventos de Pull Request e atualizações da branch principal. Os testes específicos de patógenos e as calibrações longas podem ser executados separadamente, conforme os comandos acima.

## O que existe atualmente

### Fundação ambiental

- Grade espacial 2D e estado do mundo organizado por células.
- Relógio de simulação com passo de tempo horário.
- Geração de terreno e parâmetros configuráveis de bioma.
- Ciclo solar e cálculo de temperatura.
- Configuração inicial da Várzea do Sol Manchado, incluindo parâmetros sazonais de precipitação.
- Componentes de água no solo, água subterrânea e água superficial, com evaporação e processos básicos de armazenamento e troca.
- Hidrologia da Várzea: rio com entrada pela borda norte e saída pela sul, corixos, lagoas, capões, cheia sazonal e balanço de massa explícito (`docs/HIDROLOGIA.md`).
- Clima integrado: chuva por eventos calibrada, frentes frias, ondas de calor, veranicos, vento, umidade e rio acoplado à chuva da bacia (`docs/CLIMA.md`).
- Benchmark de referência do motor ambiental em `docs/BENCHMARK.md`.
- Interface e visualização das variáveis ambientais já implementadas.

### Limitações ambientais conhecidas

A hidrologia conectada, o clima e a Fuligem Mística estão implementados e possuem testes automatizados. Isso não equivale a calibração científica dos parâmetros. Permanecem pendentes:

- Comparação dos regimes de chuva, evaporação, vazão e inundação com referências observacionais adequadas.
- Calibração física dos parâmetros da Fuligem e validação das magnitudes de seus efeitos.
- Redução do custo computacional da Fuligem: o benchmark documenta custo total acima da meta de 8 ms por hora simulada em cenários com Fuligem espalhada.
- Validação de que os resumos anuais preservam extremos, duração de eventos e dependências temporais relevantes.
- Integração dos resumos anuais com o motor de tempo longo.

Os modelos são coerentes e testáveis, mas ainda não devem ser apresentados como meteorologia ou ecologia cientificamente calibradas.

### Criaturas, evolução e patógenos

O modelo populacional atual considera dez espécies iniciais e implementa quatro características evolutivas: temperatura ideal, tolerância à seca, resistência à Fuligem Mística e tamanho. Uma quinta característica — quantidade de segmentos corporais — foi aprovada e está documentada como planejada, mas ainda não foi implementada no código.

O motor de tempo longo e o módulo de patógenos ainda são **protótipos separados do ambiente horário da Várzea**. A calibração atual dos três patógenos demonstra o funcionamento do módulo no ambiente de teste, mas seus resultados deverão ser recalibrados quando houver integração com os resumos ambientais reais da Várzea.

A integração entre o motor horário e o motor de tempo longo ainda é uma etapa pendente. Portanto, os resultados antigos de 100.000 anos não devem ser usados como resultados finais do simulador.

Consulte [docs/CALIBRACAO_PATOGENOS.md](docs/CALIBRACAO_PATOGENOS.md) para os critérios, resultados e limitações da calibração experimental.

## Próximas etapas

A ordem de desenvolvimento aprovada está registrada em [docs/DECISOES.md](docs/DECISOES.md). Em resumo:

1. Fechar o baseline pós-PR #13: CI, importação e regressão completa.
2. Auditar e otimizar o custo da Fuligem sem alterar seus resultados físicos; manter benchmark reproduzível.
3. Validar a semântica, unidades e cobertura dos resumos anuais, incluindo extremos e dependências temporais.
4. Definir a interface ambiental e integrar os resumos ao motor de tempo longo.
5. Recalibrar recursos, populações, evolução e patógenos no ambiente integrado.
6. Validar execuções de 200.000 anos com múltiplas sementes e controles.

## Documentação

- [Arquitetura](docs/ARQUITETURA.md) — estrutura e princípios técnicos planejados para o simulador.
- [Decisões de projeto](docs/DECISOES.md) — escopo aprovado, critérios e ordem de desenvolvimento.
- [Ideias em avaliação](docs/IDEIAS.md) — propostas que ainda não foram aprovadas para implementação.
- [Hidrologia da Várzea](docs/HIDROLOGIA.md) — rio, cheia, corixos, lagoas e escoamento lateral.
- [Clima](docs/CLIMA.md) — chuva por eventos, frentes, umidade e acoplamento com a hidrologia.
- [Fuligem Mística](docs/FULIGEM.md) — seis reservatórios oficiais, elementos, transporte, efeitos e balanço de massa.
- [Resumos ambientais anuais](docs/RESUMOS_ANUAIS.md) — agregação regional e exportação CSV.
- [Benchmark ambiental](docs/BENCHMARK.md) — desempenho e resultados de referência.
- [Calibração dos patógenos](docs/CALIBRACAO_PATOGENOS.md) — metodologia, resultados experimentais e limitações.
- [Resultados antigos de 100.000 anos](docs/RESULTADOS_100MIL.md) — material de protótipo; não representa resultados finais validados.

## Estudos de projetos de referência

Os estudos analisam projetos externos para identificar ideias que possam ser adaptadas, sem pressupor que suas arquiteturas devam ser copiadas.

- [ALIEN](docs/ESTUDO_ALIEN_IMPLEMENTACAO.md) — evolução artificial, mutação, seleção e estatísticas de linhagens.
- [MayaSim](docs/ESTUDO_MAYASIM_IMPLEMENTACAO.md) — dinâmica socioecológica e uso da terra.
- [Avida](docs/ESTUDO_AVIDA_IMPLEMENTACAO.md) — evolução digital, hereditariedade e seleção.
- [Little World](docs/ESTUDO_LITTLE_WORLD_IMPLEMENTACAO.md) — simulação de ecossistema e organismos.
- [Polyworld](docs/ESTUDO_POLYWORLD_IMPLEMENTACAO.md) — agentes, redes neurais e evolução comportamental.
- [EcoSim](docs/ESTUDO_ECOSIM_IMPLEMENTACAO.md) — dinâmica de ecossistemas e relações entre espécies.
- [Lenia](docs/ESTUDO_LENIA_IMPLEMENTACAO.md) — autômatos celulares contínuos, auto-organização espacial e instrumentação.
- [Roteiro consolidado de implementação](docs/ROADMAP_IMPLEMENTACAO_ESTUDOS.md) — síntese dos sete estudos, decisões de adaptação e fases de implementação.

## Princípios do projeto

- Reprodutibilidade: mesma semente e mesmos parâmetros devem produzir resultados reproduzíveis.
- Conservação: água e outras substâncias físicas devem ter balanço de massa verificável.
- Separação de sistemas: os módulos ambientais devem operar sobre um estado de mundo compartilhado, com ordem de atualização definida.
- Validação antes de expansão: novas funcionalidades só avançam depois que os sistemas existentes forem testados.
- Rigor acima de resultados chamativos: resultados devem informar sementes, parâmetros, limitações e critérios de validação.
