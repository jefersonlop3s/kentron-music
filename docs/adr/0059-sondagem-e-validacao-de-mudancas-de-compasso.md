# ADR-0059: Sondagem e validação de mudanças na leitura de compasso: o protocolo que não se contorna

**Status**: **Aceito** pelo dono em 2026-12-19 ("Aceito a ADR-0059"). Proposto no mesmo dia, a pedido dele ("Abra a ADR para sondagem e validação para não fugirmos do protocolo"). O dono aceitou **sem alterar a redação**; os três pontos da seção "O que o dono decide" ficam **como recomendados** (15 faixas novas em desacordo; livro em `docs/insights/`; verificador automático adiado). **Primeiro uso do ponto 8:** o dono autorizou, na mesma mensagem, o desvio da etapa 0 (ver o livro).
**Data**: 2026-12-19
**Repositório(s) afetado(s)**: kentron-music
**Épico**: nenhum específico. A leitura de compasso é pendência de R4 (`docs/PENDING.md`) e dependência do F4 de [E-001](../epics/E-001-registro-do-evento-e-alinhamento-metrico.md) (o casamento palavra↔tempo forte exige o compasso).
**Relaciona-se com:** [ADR-0049](0049-score-player-compasso-cursor-autorolagem.md) (consome o compasso lido) e o [livro de sondagens](../insights/2026-12-19-compasso-livro-de-sondagens.md), que esta ADR cria como registro vivo.

## Contexto

Entre 2026-12-18 e 2026-12-19, a frente do compasso (cartão do motor × grade rítmica × a ideia do dono de cruzar bumbo e caixa) passou por oito medições. Elas deixaram quatro problemas concretos de método, todos pegos no último momento e não por uma regra:

1. **A tentação de rodar a etapa seguinte depois de uma etapa de validação reprovada.** A etapa 0 do experimento por compasso (validar os modelos de posição e o detector no Harmonix) tinha limite fixado antes e **reprovou** (z da caixa 0,53, limite 3). O desenho mandava parar, e o passo natural seguinte, rodar a etapa 1 contra o gabarito do dono mesmo assim, só não aconteceu porque foi pedido o aval antes. Sem protocolo escrito, essa decisão ficaria com quem estivesse com a sessão aberta.
2. **O conjunto de dados é finito e já foi gasto.** O gabarito do dono tem 63 faixas (43 em desacordo cartão × grade). Ele serviu, nesta ordem, para comparar cartão e grade, escolher características e limiares da subdivisão, e checar premissas. Cada uso torna o seguinte menos cego, e nada registrava essa conta.
3. **Conclusões plausíveis e erradas viraram texto de documento.** Dois casos medidos: (a) documentos anteriores favoreciam trocar o cartão pela grade, e a escuta do dono mostrou que essa troca perde (15 ganhos, 28 perdas, saldo −13 nas 63 faixas); (b) um "+55 ms de latência no áudio" e um "tirar o filtro de coincidência resolve a caixa" foram achados meus, plausíveis e **errados** (o primeiro era do meu STFT; no segundo o z de 4,87 era o bumbo contado como caixa). Foram pegos por medição que os refutaria, e não por regra.
4. **A exigência do dono é não deixar regredir o que já acerta** (2026-12-19: pediu extremo cuidado e cautela com os compassos já acertados). O `mir_engine` ficou intocado em todas as medições, mas por disciplina da sessão, não por norma.

O que já existe e esta ADR **não muda**: o método geral do projeto (pré-registro e prova do verificador no sentido negativo, em `AGENTS.md` e nas skills `disciplina-de-validacao`, `vies-de-plausibilidade`, `conjunto-de-teste-de-fora` e `refute-o-proprio-diagnostico`). Esta ADR fixa o que isso significa **para a leitura de compasso**, onde o conjunto de dados é pequeno, o ouvinte é um só e o custo de regredir é alto.

## Decisão

### 1. Dois tipos de trabalho, que não se misturam

| | **Sondagem** | **Validação** |
|---|---|---|
| Para que serve | entender um fenômeno e achar hipóteses | decidir se uma regra pode mudar a leitura do motor |
| O que produz | números **rotulados "exploratório"** e hipóteses | um veredito **aceito ou não aceito**, nada intermediário |
| Pode escolher características e limiares nos dados | sim | **não**: o que se aprende está fixado antes (ponto 3) |
| Pode calcular acerto contra o gabarito do dono | **só se estiver registrado no livro** (ponto 2) | sim, pelo critério fixado antes |
| Pode propor mudança no motor | **não** | só como proposta própria, depois de aceita (ponto 6) |

Uma sondagem **nunca** vira validação por reaproveitamento do número. Uma pergunta nova que a sondagem levanta vira um **protocolo novo**, escrito antes de rodar.

### 2. O livro de sondagens é obrigatório e vivo

`docs/insights/2026-12-19-compasso-livro-de-sondagens.md` registra, **uma linha por medição**: data, o que perguntou, **quais dados usou e quais consumiu** (ponto 4), se é sondagem ou validação, se calculou acerto contra o gabarito, o veredito e o commit onde o protocolo antecede o resultado. **Sondagem que calcula acerto contra o gabarito e não está no livro não conta como evidência.** O livro nasce preenchido com as oito medições desta frente.

### 3. O pré-registro precede o resultado, e dá para provar

Antes de rodar uma validação (e de qualquer sondagem que calcule acerto), um **commit próprio** fixa: a pergunta; os dados e o que fica de fora; as características; **o que é aprendido nos dados** (no máximo um parâmetro, com o esquema de validação cruzada por artista); o critério de aceite em números; e o que conta como falha. O resultado entra em **commit posterior**. A ordem é verificável por `git log`, e o livro registra os dois hashes. Mudar qualquer item depois de ver o resultado é **novo protocolo**, com a razão escrita e o resultado anterior preservado.

### 4. O gabarito é um bem consumível, com orçamento

- Os 63 do dono (`docs/insights/2026-12-19-compasso-gabarito-do-dono.tsv`) valem para **aprender** (escolher um limiar, uma margem). Cada sondagem que os usa para escolher algo é registrada como **consumo** no livro.
- **Aceitar uma regra exige dados que nunca serviram para escolhê-la**: (a) o Harmonix como holdout, **e** (b) faixas novas ouvidas e respondidas pelo dono (a fila de escuta) **antes** de ele ver o resultado da regra. Mínimo proposto: **15 faixas novas em desacordo** (ponto 1 do "O que o dono decide").
- Só o dono gera gabarito. Eu não rotulo, não infiro o gabarito de uma regra e não "corrijo" a resposta dele; resposta ambígua (como `Ousado Amor`) vira exclusão registrada.

### 5. Etapa 0: validar o instrumento antes de usá-lo, com parada obrigatória

Toda regra que depende de um detector (bumbo, caixa, batida) começa por uma **etapa 0**: provar que o detector e os modelos de posição se sustentam em dados com verdade conhecida, com o limite escrito antes. **Se reprovar, para.** As etapas seguintes não rodam, e nenhum número delas é calculado. Reabrir só por **decisão do dono em chat, registrada como desvio** (ponto 8), e o resultado fica marcado "pós-desvio". Reprovar é um resultado válido e deve ser relatado como tal, com o que a reprovação **não** decide (por exemplo, que ela não separa detector de modelo).

### 6. Não regredir é regra, não esforço

- **Sondagens e validações não alteram `mir_engine`.** Cópias com o código mudado são **descartáveis, fora do repositório**, e removidas ao fim (como a do filtro de coincidência).
- Uma mudança que **troque a leitura de compasso** só entra depois de: validação aceita pelo ponto 4, **A/B no conjunto inteiro de compassos acertados** (golden do Harmonix, o gabarito do dono e o `EstudoMetro`) com **perdas = 0 em cada conjunto**, e proposta própria aceita pelo dono. **Uma perda é "não entra"**, sem compensação por ganhos.
- Abstenção não é erro nem acerto: vale o cartão, e a **cobertura** (a fração em que a regra decide) é reportada ao lado do acerto, com mínimo fixado no pré-registro.
- Enquanto a regra não passa, o **aviso na tela** (cartão e grade discordam e os ataques apoiam a grade) é o complemento de produto permitido pelo dono (2026-12-19): **não muda a leitura** e não substitui o critério acima.

### 7. Contra a conclusão plausível

- Toda afirmação de **causa** vem com **o teste que a refutaria** e o resultado dele. Toda hipótese refutada fica registrada no livro (a lição do "+55 ms" e do "tira o filtro").
- Um **número bom demais** pede o teste de vazamento e de confusão antes de virar conclusão (o z de 4,87 era vazamento do bumbo).
- Verificador que **decide** (gate, critério de aceite) é provado **no sentido negativo** (mutação que o reprova) antes de ser usado. Diagnóstico que não decide declara no cabeçalho que **não é gate**.

### 8. Desvio: só o dono, só por escrito

Agente não desvia por conta própria, nem para "só ver" um número que o protocolo proíbe. O dono pode autorizar um desvio **em chat**, e o livro registra: data, o que foi autorizado, a razão e o que o desvio compromete. **Aprovação não se generaliza**: vale para aquele desvio e não para o próximo.

### 9. Escopo

Aplica-se a medições e mudanças que possam alterar a leitura de **compasso, grade rítmica e percussão** (`compasso.rs`, `grade_ritmica`, `percussao.rs` e as regras de decisão sobre eles). Outras medições seguem o método geral do projeto.

## O que o dono decide

1. **Quantas faixas novas** (ponto 4): 15 em desacordo, como proposto, mais ou menos? Ouvir é caro; menos que ~10 dá intervalo de confiança largo demais para aceitar algo.
2. **O livro mora em `docs/insights/`** (recomendado, é registro vivo e datado) **ou em outro lugar**?
3. **Verificador automático do pré-registro** (um gate que acusa resultado commitado antes do protocolo, pela ordem do `git log`): **recomendo adiar** até a primeira validação nova; agora seria gate sem caso de uso.

## Consequências

**Ganhos:** a decisão de parar (ou de desviar) deixa de depender de quem está na sessão; o gasto do gabarito passa a ser visível; uma regra só chega ao motor depois de passar em dados que nunca a moldaram; o que o dono pediu ("não regredir") vira condição de entrada, não esforço.

**Custos assumidos:**
- É **mais lento**: cada pergunta nova exige um protocolo antes do primeiro número. Algumas boas ideias vão terminar em "inconclusivo".
- **Depende do dono ouvir faixas novas** para existir aceite. Sem elas, a regra pode chegar no máximo a "não rejeitada", e o produto fica com o aviso na tela.
- O **orçamento de dados pode se esgotar**: as 63 faixas já foram muito usadas, e é possível que nenhuma validação futura passe de "inconclusiva" com elas. Isso é informação, não defeito do protocolo.
- O livro precisa de manutenção; entrada esquecida enfraquece a regra do ponto 2.
- O protocolo vale só para compasso. Outras frentes continuam dependendo da disciplina geral, que foi justamente o que falhou aqui por pouco.

**Alternativas consideradas:** (a) **não formalizar**, confiando na disciplina da sessão (descartada: o caso 1 acima quase aconteceu); (b) **gate automático desde já** (adiada, ponto 3 do dono); (c) **proibir sondagens com acerto** (descartada: o cruzamento com o gabarito foi o que refutou a troca da grade, e a escuta do dono era a única forma de saber).

## Referências

- [Livro de sondagens](../insights/2026-12-19-compasso-livro-de-sondagens.md) (criado por esta ADR).
- Insights desta frente: [repertório inteiro](../insights/2026-12-19-compasso-no-repertorio-inteiro.md), [declarado contra o motor](../insights/2026-12-19-compasso-declarado-contra-o-motor-atual.md), [subdivisão: protocolo e resultado](../insights/2026-12-19-compasso-subdivisao-protocolo-e-resultado.md), [desenho por compasso](../insights/2026-12-19-compasso-por-compasso-desenho.md), [diagnóstico da caixa](../insights/2026-12-19-compasso-caixa-diagnostico.md) e o [gabarito do dono](../insights/2026-12-19-compasso-gabarito-do-dono.tsv).
- Skills: `disciplina-de-validacao`, `vies-de-plausibilidade`, `conjunto-de-teste-de-fora`, `refute-o-proprio-diagnostico`.
