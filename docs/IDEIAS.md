# Ideias

Lugar para o que **ainda não entra no código**. Regra combinada: o que já existe precisa ficar estável antes de qualquer ideia daqui ser implementada. Quando uma ideia for adotada, ela sai daqui e ganha lugar na arquitetura.

Status possíveis: **nova**, **em avaliação** (o autor está pensando), **adotada**, **descartada**.

---

## 1. Evolução das criaturas pela Fuligem Mística

**Status: em avaliação.** O autor pesquisou projetos parecidos no GitHub e no YouTube e quer pensar melhor antes de decidir. Por enquanto vale o modelo atual (4 características por espécie).

Proposta discutida:

- Atributos que evoluem: couraça (CA), velocidade, força de ataque e veneno.
- 4 resistências elementais (fogo, frio, raio, putrefação) e 4 afinidades elementais, que liberam habilidades.
- Criaturas com muito contato com fuligem de um elemento ganham resistência e habilidades ligadas a ele.
- Elementos iniciais: fogo, gelo, eletricidade e putrefação. A lista deve ser configurável.

## 2. Herança mendeliana

**Status: em avaliação.** O autor quer características herdadas por herança mendeliana e talvez um sistema de sensibilidade e resistência herdado, mas ainda não sabe bem como.

Notas para quando for decidido:

- Dá para fazer sem indivíduos, no modelo por população: guardar a **frequência de cada alelo** por região, com dominância, e calcular as frequências dos genótipos.
- Cada característica teria um ou mais genes, em vez de uma média contínua.
- A resistência elemental seria um bom primeiro candidato.

## 3. Habilidades por elemento

**Status: nova.** Surgem quando a afinidade com um elemento passa de um limiar, e cobram um custo em crescimento ou reprodução.

| Elemento | Exemplos | Dano no 5e |
|---|---|---|
| Fogo | mordida em chamas, aura de calor | fogo |
| Gelo | aura gélida, toque que congela | frio |
| Eletricidade | descarga, pele condutora | raio |
| Putrefação | toque pútrido, nuvem de esporos | necrótico |

## 4. Mutação inclinada pela exposição

**Status: nova.** A exposição acumulada a cada elemento aumenta a taxa de mutação e inclina a direção dela, como previsto na seção 13 do adendo da Fuligem. Os traços seguem herdáveis e sujeitos à seleção.

## 5. Efeitos de cada elemento no ambiente

**Status: nova, para validar.** Proposta inicial, com cada efeito como parâmetro configurável:

| Elemento | Efeito no ambiente |
|---|---|
| Fogo | aquece a superfície, resseca o solo e fornece o calor arcano que a vitrificação exige |
| Gelo | esfria, forma crostas de gelo na água e reduz a evaporação |
| Eletricidade | descargas em tempestades, que ressuspendem fuligem |
| Putrefação | decompõe matéria orgânica, consome oxigênio da água e aumenta os detritos |

## 6. Protótipo por indivíduos

**Status: nova.** Em escala curta, na Várzea, para conferir se o modelo por população se comporta bem.

## 7. Desempenho

**Status: nova.** Se otimizar o GDScript não bastar para as metas (8 ms por hora no motor horário; 3 horas por execução de 200.000 anos), portar o trecho mais pesado para C++ (GDExtension).

## 8. Espécies adicionais

**Status: nova.** A lista inicial é a de 10 espécies já usada. Novas espécies entram aqui antes de entrar no modelo.
