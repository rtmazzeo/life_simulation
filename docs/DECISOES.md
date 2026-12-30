# Decisões de projeto

Resultado da entrevista de 29/12/2026 entre o autor e o Claude. Nada aqui foi implementado ainda. O que ficou em avaliação está em [IDEIAS.md](IDEIAS.md).

## Propósito

- O projeto é um **simulador de evolução sólido** para o mundo criado pelo autor. A Várzea do Sol Manchado é o ambiente inicial, não o único.
- Rigor e testes valem mais que resultados chamativos.
- Humanos e povos inteligentes ficam **fora** da simulação.
- A ameaça a um humano é medida **nas criaturas**, em nível de desafio (ND) do D&D 5e. Os patógenos afetam **só criaturas**, e por isso não têm índice de ameaça a humano.

## Organização do trabalho

- Godot **4.7.2**, com `config/features` atualizado para 4.7.
- Um branch por entrega, com pull request que o autor mescla.
- Verificação automática (GitHub Actions) roda os testes no Godot 4.7.2 a cada pull request. Se o GitHub recusar o arquivo de configuração, o autor o cola manualmente.
- Os resultados de 100.000 anos antigos não são usados. `docs/RESULTADOS_100MIL.md` e a pasta `longtime/` ganham um aviso de **protótipo**.

## Ambiente

- O **motor horário da Várzea é a fonte do ambiente**. Ele gera resumos anuais por região (temperatura, profundidade e duração da cheia, seca, fuligem).
- O motor de tempo longo consome esses resumos. Para 200.000 anos, usa uma **biblioteca de anos-modelo** (cerca de 50), sorteada e recombinada, e refeita quando a fuligem muda o ambiente.
- A hidrologia ganha escoamento lateral. Um **rio permanente entra por uma borda** com pulso de cheia sazonal e sai pela borda oposta. O terreno passa a ter canal principal, corixos, lagoas nas depressões e capões nas partes altas, sempre com balanço de massa.
- Metas de desempenho: **8 ms por hora simulada** no motor horário e **até 3 horas por execução de 200.000 anos**. Primeiro se otimiza o GDScript e se mede. Só se porta para C++ se não bastar.

## Fuligem Mística

- Continua uma substância física única, com balanço de massa nos 6 reservatórios do adendo.
- Cada reservatório guarda **massa separada por elemento**: fogo, gelo, eletricidade e putrefação. A lista é configurável. A fonte de emissão define o elemento ou a mistura. A escala de 0 a 100 é a soma dos elementos.
- Efeitos no ambiente (cada um é parâmetro configurável): o fogo aquece e resseca e fornece o calor arcano da vitrificação; o gelo esfria e forma crostas na água; a eletricidade provoca descargas em tempestades que ressuspendem fuligem; a putrefação decompõe matéria orgânica e tira oxigênio da água.
- Correspondência com o 5e: fogo = fogo, gelo = frio, eletricidade = raio, putrefação = necrótico.

## Criaturas e evolução

- A evolução é **por população** (média e variação de cada característica por região), com seleção, deriva e mutação.
- Por enquanto valem as **4 características atuais**: temperatura ideal, tolerância à seca, resistência à fuligem e tamanho.
- A lista oficial tem **10 espécies**: árvore alagadiça, Nepentes, mosquito, libélula, peixe, besouro, barata, roedor, lacraia gigante e a criatura neutra de 4 patas. Espécies novas passam antes pelo `IDEIAS.md`.
- Atributos evoluíveis, habilidades por elemento e herança mendeliana estão em avaliação no `IDEIAS.md`.

## Patógenos

- Três patógenos fictícios (respiratório, locomotor e nervoso), transmitidos inicialmente por mosquito.
- Serão recalibrados no protótipo atual. A calibração está pronta quando os três **se mantêm endêmicos** (prevalência de 2% a 30% nos hospedeiros) por pelo menos 50.000 anos em 2 das 3 sementes, podendo se extinguir depois. Um teste automático confere isso.
- Os números dessa calibração não valem como resultado. Só o módulo vale, e depois é portado.

## Resultados e ficha de D&D

- Cada cenário roda com **3 sementes mais 1 controle** sem patógenos, até os patógenos estarem calibrados. Depois disso o número de sementes é revisto. Os relatórios mostram mediana e intervalo, com aviso quando as sementes divergem muito.
- A ficha segue o **D&D 5e padrão**, em português. Terá uma ficha completa para a criatura de maior ameaça no último ano (mediana entre as sementes) e uma tabela compacta das outras nove.
- Enquanto os atributos de combate não evoluem, a ficha usa **modelos fixos por tipo de criatura**, escalados pelo tamanho evoluído e pela abundância, e avisa isso.

## Ordem do roteiro

0. Calibrar os patógenos no protótipo e retirar o índice de ameaça a humano deles.
1. Desempenho, rios e cheia da Várzea.
2. Clima: vento, umidade e chuva.
3. Fuligem elemental no motor horário.
4. Resumos anuais e ligação dos motores.
5. Motor de tempo longo sobre a Várzea.
6. 200.000 anos.
