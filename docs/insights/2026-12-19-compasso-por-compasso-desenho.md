# Compasso por compasso: desenho do experimento (2026-12-19)

**Origem:** o experimento da subdivisão no pulso ([protocolo e resultado](2026-12-19-compasso-subdivisao-protocolo-e-resultado.md)) não aceitou nenhuma característica e deixou aberta a versão que o dono descreveu: bumbo e caixa em posições esperadas **dentro do compasso**, nos dois níveis de pulso, em que "o 'e' binário não se encaixa no ternário" e "a semínima pontuada grita contra a tercina". Este documento é só o **desenho**: nada foi implementado nem medido aqui, e `mir_engine` não é tocado.

**Resultado (mesmo dia): a etapa 0 reprovou e o experimento parou (seção 10); as etapas 1 e 2 rodaram depois, pós-desvio autorizado pelo dono, e a regra não é aceita (seção 11).**

**Revisão 2 (mesmo dia).** O dono respondeu os modelos de posição (6/8: bumbo em 1 e caixa em 4; 3/4: bumbo em 1 e caixa em 1, 2 e 3; 4/4: bumbo em 1 e caixa em 3) e lembrou que músicos variam de propósito (a banda Rush). As seções 3 a 9 foram reescritas. O que mudou de substância: (a) **no 4/4 e no 6/8 do dono, bumbo e caixa caem nas mesmas frações do compasso** (0 e 1/2), então o acento **não separa** os dois e só a subdivisão separa; (b) por isso o encaixe passa a ser medido só nos ataques **fora** dessas posições; (c) o modelo passa a ser **evidência que soma, nunca exigência que pune**, com **abstenção** quando não há evidência.

## 1. O que a checagem de premissa mostrou (medido agora, só leitura)

Nas 63 faixas com gabarito, o intervalo mediano entre as batidas de `tempo.batidas_s` (o rastreador) é de **0,30 a 0,36 s em todos os compassos** (3/4: 0,36; 4/4: 0,34; 6/8: 0,34). A razão entre o intervalo da grade rítmica e o do rastreador não é constante: nas faixas em 4/4 vai de 1,0 a 2,1 (mediana 1,9), em 6/8 de 1,0 a 2,8 (mediana 1,3) e em 3/4 de 1,0 a 2,7 (mediana 1,3). Conclusões que o desenho assume:

- o rastreador marca algo próximo de uma **colcheia** (ou de uma subdivisão ainda mais fina), e não o pulso do compasso; o experimento anterior, que media a fase "dentro do pulso do rastreador", media na prática a fase **dentro da colcheia**: a "fase 1/2" era uma semicolcheia. Isso explica boa parte do sinal fraco e **não pode ser reaproveitado como foi**;
- o nível do pulso **varia de faixa para faixa** e é justamente o que está em disputa entre o cartão e a grade; o desenho não pode assumir um nível, tem de testá-lo como hipótese.

## 2. A ideia, em termos testáveis

Em vez de procurar um padrão sem hipótese, **colocar as duas leituras em disputa frente a frente** e deixar os ataques de bumbo e caixa decidirem qual das duas gradas eles respeitam. Para cada faixa em desacordo há duas hipóteses prontas, que já vêm dos relatórios:

- `H_c`, a do **cartão**: duração de compasso `compasso.compasso_s` (e `inicio_s`), com a família que o cartão disse;
- `H_g`, a da **grade**: `grade_ritmica.periodo_mediano_s × batidas_por_compasso`, com a família que a grade disse.

Cada hipótese é uma duração de compasso `T` e uma família (binária ou ternária). O teste pergunta qual das duas explica melhor **onde** caem os bumbos e as caixas. Só há duas hipóteses por faixa, o que mantém baixos os graus de liberdade (a única busca livre é a **fase** do compasso, descrita abaixo).

## 3. Os modelos de posição (do dono, 2026-12-19)

A posição é medida em **fração do compasso** (0 = tempo 1). As colunas "bumbo" e "caixa" são **as respostas do dono**; a coluna de variantes é minha, marcada como tal, e o dono aprova ou tira:

| compasso | grade de encaixe (frações do compasso) | bumbo (dono) | caixa (dono) | variantes admitidas (minhas) |
|---|---|---|---|---|
| 4/4 | múltiplos de 1/8 e 1/16 | tempo 1: 0 | tempo 3: 1/2 | caixa também em 1/4 e 3/4 (tempos 2 e 4, o "backbeat" clássico) |
| 3/4 | múltiplos de 1/6 e 1/12 | tempo 1: 0 | tempos 1, 2 e 3: 0, 1/3, 2/3 | caixa só em 1/3 e 2/3, ou só em 2/3 |
| 6/8 | múltiplos de 1/6 e 1/12 | tempo 1: 0 | tempo 4: 1/2 | bumbo também em 1/2 |
| 2/4 | múltiplos de 1/4 e 1/8 | 0 | 1/2 | (não declarado pelo dono; leitura minha) |

**O que as respostas do dono implicam**, e que o desenho anterior não previa:

1. **4/4, 6/8 e 2/4 têm o mesmo acento em fração do compasso** (bumbo em 0, caixa em 1/2). O acento **não separa binário de ternário** nesses casos. O que separa é só a **subdivisão do meio compasso**: em 4/4 ela cai em múltiplos de 1/8 (as colcheias, com o "e"), em 6/8 em múltiplos de 1/6 (as três colcheias de cada pulso pontuado). Ou seja, a ideia original do dono, o "e" contra a tercina, é o que sobra, e não o par bumbo × caixa.
2. **Essa evidência só existe fora de 0 e 1/2**, porque 0 e 1/2 estão nas duas grades (a de 1/8 e a de 1/6). Quem carrega a prova são os **ataques extras**: pré-bumbos, notas fantasma da caixa, viradas, bumbo no "e". Uma bateria que toca só o bumbo no 1 e a caixa no 3 (ou no 4) **não tem nenhuma evidência** a favor de nenhum dos dois lados, e o resultado correto para ela é "sem evidência", não um palpite.
3. **O 3/4 se separa pelo acento**: caixa em 1/3 e 2/3 (e no 1), posições que não são as da caixa dos outros (1/2). Contra o 6/8, o 3/4 usa a mesma grade de 1/6 e difere pelo acento (1/3 e 2/3 contra 1/2); esse é o par 2+2+2 × 3+3 do dono e **fica fora deste experimento** (binário × ternário).

## 4. A estatística

Para uma hipótese `H = (T, família)` e uma fase `φ` (onde o compasso começa), com os ataques do relatório (`percussao.bumbos_s` e `caixas_s`):

1. **Posição:** `p = ((t − φ) mod T) / T` para cada ataque, com `tol` = 35 ms convertido em fração de `T`.
2. **Ataques principais e extras:** principais são os que caem a menos de `tol` de 0 ou de 1/2; **extras** são os demais. O encaixe da família usa **só os extras**.
3. **Encaixe (evidência do "e" contra a tercina):** fração dos extras que caem a `tol` de um ponto da grade da família (sem contar 0 e 1/2), **menos** a fração esperada ao acaso (número de pontos extras da grade vezes `2·tol/T`). A subtração impede que a grade mais densa ganhe só por ter mais pontos.
4. **Acento (bônus, nunca punição):** fração das caixas que caem numa posição esperada por **algum dos padrões admitidos** da família (seção 3), somada ao encaixe. Ataque fora do padrão **não subtrai nada**: viradas, notas fantasma e deslocamentos propositais não custam ponto. Quando o padrão da família é igual ao de outra (4/4 e 6/8), o bônus é igual e se anula na disputa, como deve ser.
5. **Ajuste da hipótese:** `A(H, φ) = encaixe + acento`; a fase vem de **máximo** sobre candidatas (cada bumbo, e as posições da grade rítmica), e a hipótese fica com o máximo sobre os padrões admitidos.
6. **Janelas:** `A` é calculado em **janelas de 8 compassos** da hipótese, cada uma com a sua fase (andamento que varia; músicas que mudam de métrica, como `Ousado Amor`). **Janela com menos de 6 ataques extras é "sem evidência"** e não vota. A faixa recebe a mediana de `A` nas janelas com evidência.
7. **Disputa:** `Δ = A(H_g) − A(H_c)`; positivo favorece a grade.

**Calibração contra o acaso (obrigatória).** O máximo sobre fases e padrões favorece quem tem mais liberdade. Cada `A` é comparado com uma **distribuição nula**: 200 deslocamentos circulares dos ataques por quantidades aleatórias de segundos (preserva densidade e estrutura local, quebra a relação com a grade). Entra na decisão `A` menos a média nula, dividido pelo desvio nulo (z).

## 5. Decisão, abstenção e limiar

Onde o cartão e a grade discordam, a regra candidata é: ficar com a grade só se `Δ_z > m`; **em qualquer outro caso, manter o cartão** (o conservador). Quatro situações viram **abstenção** (o cartão vale, e isso **não** conta como erro nem como acerto da regra):
- a faixa não tem bumbo e caixa suficientes (violão e voz, piano e voz);
- menos de 3 janelas com evidência (a bateria só marca o 1 e o 3 ou o 4, sem ataques extras);
- as janelas se dividem (mais de um terço delas apontando a família contrária): faixa **mista**, como `Ousado Amor`, ou música de métrica que varia;
- `Δ_z` dentro da margem.

`m` é o **único parâmetro aprendido**, em validação cruzada deixando um artista de fora, escolhendo o `m` de maior acerto no treino e, em empate, o **maior** (o mais conservador). Os modelos de posição, as variantes admitidas, a tolerância, a janela, o mínimo de extras e os limiares de abstenção ficam **fixos neste documento**; só mudam por uma versão nova dele, com a razão registrada.

## 6. Protocolo de validação

**Etapa 0, validar os modelos antes de usá-los (sem os leitores do motor).** O golden do Harmonix traz os **tempos de compasso reais** (`beats` com a posição 1 = bar). Com `T` e `φ` do golden, **corrigidos pelo deslocamento de fase do áudio baixado** (`tools/fixtures/harmonix/grade_alinhamento_croma.json`, que existe porque o áudio do YouTube não começa no mesmo instante das anotações), mede-se, nas 26 gravações locais, **a que fração das posições esperadas os bumbos e as caixas detectados pelo motor realmente caem** (por exemplo, em 4/4, a caixa nos tempos 2 e 4). Isso mede duas coisas que o experimento anterior não mediu: se os **modelos de posição da seção 3** descrevem música real (23 das 30 faixas do golden são 4|4; 6|8, 6|4 e 3|4 têm 2 cada, poucas, e a divisão entre as 26 com áudio local não foi contada) e se o **detector de bumbo e caixa do motor** é bom o bastante. **Se a etapa 0 reprovar** (por exemplo, caixa fora do esperado em mais de metade dos 4/4), o experimento para aí e o resultado é "o detector não sustenta a ideia", sem tocar nos leitores.

**Etapa 1, a disputa nas faixas em desacordo.** As 43 faixas com gabarito do dono (33 de cartão binário × grade ternária e 10 do inverso), validação cruzada por artista, ganhos e perdas contra o cartão, IC de 95% por bootstrap da diferença pareada, o mesmo critério do experimento anterior, com a referência "sempre binário" no resultado desde o início (30/43).

**Etapa 2, holdout externo.** As faixas do Harmonix em desacordo (3 hoje) e a regra aplicada ao conjunto inteiro de 26, para contar falsos ternários em 4/4.

**Critério de aceite (fixado agora).** Candidata a proposta de motor só se, ao mesmo tempo: (i) a etapa 0 passar (o limite está escrito na ferramenta antes de rodar); (ii) na etapa 1, acerto na validação cruzada maior que o do cartão **e maior que o de "sempre binário"**, com limite inferior do IC de 95% da diferença acima de zero; (iii) **perdas = 0** no desacordo; (iv) perdas = 0 no Harmonix; (v) **cobertura**: a regra decide (não se abstém) em pelo menos **metade** das faixas em desacordo, porque uma regra que se abstém quase sempre não vale nada na prática (a abstenção é resultado válido, mas a cobertura é reportada ao lado do acerto); (vi) o teste sintético de **métrica ímpar e variação proposital** (a "faixa Rush": 7/8, compasso que muda, caixa deslocada) não é decidido com confiança: tem de sair abstenção ou faixa mista, nunca uma família afirmada; (vii) as quatro faixas que o cartão lê certo e a grade como binário (`Desde os confins da terra`, `Em Fervente Oração` acústico, `Colossenses 1`, `Ele Vem`) listadas uma a uma no resultado, sem exigir que passem. Faltando qualquer um dos sete, "não aceito".

**O que o dono precisa saber antes de aceitar o critério:** com 43 faixas e perdas = 0 exigido, é um critério duro, de propósito (regra do dono de não regredir o que acerta). A consequência é que a regra pode ser "não aceita" mesmo tendo sinal. Nesse caso o resultado diz **se há sinal** (a pergunta do dono: um cruza o outro) e o próximo passo seria usar a informação só como **aviso na tela** ("a grade e o cartão discordam e os ataques apoiam a grade"), sem mudar a leitura, o que é decisão de produto e não de motor.

## 7. Implementação prevista (depois da aprovação)

`tools/experimento_compasso_por_compasso.py`, só leitura sobre `mir --json`, com:
- as funções de posição, extras, encaixe, acento (bônus), janelas, abstenção e nula, cada uma com teste sintético de compasso conhecido: um 4/4 (bumbo 1, caixa 3), um 3/4 (caixa em 1, 2, 3) e um 6/8 (bumbo 1, caixa 4), **sem** ataques extras (tem de dar "sem evidência") e **com** ataques extras no "e" (4/4) e na tercina (6/8), mais ruído e andamento variável;
- a **faixa Rush sintética**: 7/8, métrica que muda no meio e caixa deslocada de propósito; a regra tem de se abster ou marcar faixa mista;
- autoteste e mutações: encaixe sem subtrair o acaso (a grade densa ganha: tem de reprovar), acento que **pune** o ataque fora do padrão (tem de reprovar o teste da faixa Rush), tolerância colapsada, modelos trocados (4/4 ↔ 6/8 nos extras: tem de reprovar o sintético), nula removida, e a validação cruzada sem otimismo (rótulos aleatórios);
- a etapa 0 e a etapa 1 no mesmo comando, com `--protocolo` imprimindo o critério antes dos números.

Ordem: ferramenta e etapa 0 primeiro (se reprovar, para), depois as etapas 1 e 2; o resultado vai neste documento, em uma seção "Resultado", como foi feito no experimento anterior.

## 8. Variação humana (Rush) e o que ainda depende do dono

O dono lembrou que músicos variam de propósito, e a banda Rush é o exemplo: métricas ímpares (7/8, 5/4), compasso que muda dentro da faixa, caixa deslocada, polimetria. O desenho trata isso assim:

- **Modelo é evidência que soma, nunca exigência que pune** (seção 4, item 4): fora do padrão não há desconto.
- **Padrões admitidos por família** (seção 3), com o máximo entre eles, e a nula calibrada com a mesma liberdade.
- **Janelas e abstenção** (seções 4 e 5): trecho sem evidência não vota; faixa cujas janelas se dividem é "mista" e o cartão vale.
- **Escopo declarado:** a validação é no repertório do dono (louvor, hinos) e no Harmonix (pop/rock em maioria 4/4); **música de métrica ímpar está fora do escopo da regra**, e o que se exige dela é só **não afirmar uma família errada** (critério vi).
- **O que o desenho não resolve:** uma banda que **desloca de propósito** a caixa para uma posição que cai na grade da outra família pode enganar o encaixe: uma caixa em 1/3 de um 4/4 (deslocamento proposital para um ponto da grade ternária) vira evidência ternária falsa, enquanto uma caixa no "e" (1/8) favorece corretamente o binário. A nula e a abstenção reduzem esse risco, mas não o eliminam; é um limite de ler só bumbo e caixa.

**Decisões do dono (2026-12-19, "li a sessão 8, aceito"):**
1. **Variantes admitidas da seção 3: aceitas** como estão (caixa em 2 e 4 no 4/4; caixa só em 1/3 e 2/3, ou só em 2/3, no 3/4; bumbo também em 1/2 no 6/8). As colunas "bumbo" e "caixa" do dono ficam exatamente como ele respondeu.
2. **Perdas = 0 para mudar a leitura do motor: mantido.** Ajuste do dono: **pode-se avisar na tela**. O aviso (por exemplo, "o cartão e a grade discordam e os ataques apoiam a grade") é um **complemento de produto, que não muda a leitura**; não substitui o critério de perdas = 0, e o desenho dele é um passo separado, depois do resultado.
3. **Cobertura mínima de metade das faixas em desacordo (critério v): aceita.**

**Limite da etapa 0 (escrito antes de rodar).** Nos 4|4 do Harmonix com áudio local (mínimo de 10 faixas, senão a etapa 0 é "inconclusiva" e para), com os compassos reais do golden (corrigidos pelo deslocamento de fase do download): a mediana, por faixa, do **z da fração de caixas em posição esperada do 4/4** (1/2, ou 1/4 e 3/4) e do **z da fração de bumbos em 0** (contra a nula de períodos errados descrita na seção 4) tem de ser **maior ou igual a 3** nos dois. Menos que isso, o experimento para e o resultado é "o detector ou o modelo não sustenta a ideia". As faixas ternárias do Harmonix (poucas) só são reportadas, sem limite.

## 9. Limites que já estão no desenho

- **O detector só entrega bumbo e caixa.** Chimbal, pratos, outros instrumentos de percussão e as notas dos demais instrumentos **não entram**; um 6/8 cuja tercina está só no chimbal não tem evidência neste desenho. A qualidade do detector é o maior risco e por isso existe a etapa 0; se for ruim, a ideia está bloqueada, não testada.
- **A evidência está nos ataques extras** (seção 3): sem eles, a regra se abstém, e a cobertura pode ser baixa. É um resultado possível e legítimo, e é reportado.
- só duas famílias (binário e ternário) por vez; o par 3/4 × 6/8 e o 12/8 não entram;
- 63 faixas e um único ouvinte, os mesmos limites de antes; o Harmonix ajuda pouco para ternário (poucas faixas);
- este desenho já viu duas sondagens nas 63 faixas (o pulso e a razão do nível): não é cego a elas, e a etapa 0 no Harmonix (dados que não entraram em nenhum ajuste) é a defesa;
- métrica ímpar e música progressiva estão fora do escopo; só se exige que a regra não afirme uma família errada nelas.

## 10. Resultado da etapa 0 (2026-12-19): reprova, e o experimento para aqui

`tools/experimento_compasso_por_compasso.py --etapa0` (autoteste com 4 mutações e a faixa Rush sintética passando), com o limite da seção 6 fixado **antes** de rodar: mediana por faixa do z do bumbo em 0 e do z da caixa nas posições do 4/4 **ambas maiores ou iguais a 3**, nas faixas 4|4 do Harmonix (mínimo 10), nos compassos reais do golden corrigidos pelo deslocamento de fase do download.

| | resultado |
|---|---|
| faixas 4\|4 com ataques suficientes | 21 |
| **mediana do z do bumbo em 0** | **4,48** (passa) · 13 das 21 faixas com z ≥ 3 |
| **mediana do z da caixa em 1/2, 1/4 e 3/4** | **0,53** (**reprova**) · só 5 das 21 com z ≥ 3 |
| faixas em que as duas passam | 3 de 21 (`0038_bringmetolife`, `0342_bangpop`, `0711_heartheartheartbreak`) |
| ternárias do Harmonix (só reportadas) | `0362_crazygirl` 6/8: bumbo 4,5 e caixa 7,6 (a única que sustenta o modelo do dono); 3/4 (2 faixas) e 6/4 (2 faixas) ficam em z de −1 a 3 |

**Veredito: o experimento por compasso para aqui.** Etapas 1 e 2 **não foram rodadas** (o desenho manda parar), então nenhum número sobre o repertório do dono foi calculado e nenhuma leitura foi proposta ao motor.

**O que a etapa 0 não decide (e que vale saber antes de reabrir):**
- **Não distingue detector de modelo.** O bumbo cai nos lugares certos, mas em quatro posições por compasso (bins 0, 4, 8 e 12 de 16: um bumbo por tempo, "quatro no chão") em várias faixas, não só no 1; isso passa no teste do z em 0, mas mostra que o modelo "bumbo só no tempo 1" é a exceção no pop do Harmonix. As caixas se concentram em posições **consistentes**, mas diferentes das do modelo: em `0330_50waystosaygoodbye` e em `0340_backintime` dominam os bins 10 e 14 de 16 (frações 0,63 a 0,69 e 0,88 a 0,94 do compasso), não em 1/4, 1/2 ou 3/4. Pode ser o detector pegando outra camada (palma, eco, chimbal), um modelo que não vale para esse repertório, ou os dois; **sem a posição real dos ataques de bateria nessas faixas, não dá para separar**.
- **O repertório do dono não foi medido.** A etapa 0 usa o pop do Harmonix porque é o único conjunto com compasso anotado; o modelo do dono vale para o louvor e os hinos dele, que não estão nesse conjunto.
- **Dois fatos que valem independentemente do veredito:** (1) o detector de caixa do motor (`percussao.caixas_s`) não sustenta, no Harmonix, a posição que a regra por compasso pediria; (2) o argumento do "e" contra a tercina continua testável por outros meios (por exemplo, o chimbal, que o detector não entrega).

**Opções para o dono** (nenhuma foi tomada): (a) encerrar a frente por compasso aqui, mantendo o cartão como está e o **aviso na tela** quando cartão e grade discordam (o complemento de produto que o dono aprovou, que não depende da regra); (b) pedir uma etapa 0 melhor: rotular à mão as caixas de poucas faixas (de preferência do repertório do dono) para medir o detector contra a verdade; (c) mexer no detector de caixa do motor, o que reabre o cuidado de não regredir os compassos acertados e exige proposta própria.

## 11. Resultado das etapas 1 e 2, PÓS-DESVIO D1 (2026-12-19)

O dono aceitou a [ADR-0059](../adr/0059-sondagem-e-validacao-de-mudancas-de-compasso.md) e autorizou o desvio **D1** (registrado no [livro](2026-12-19-compasso-livro-de-sondagens.md) em `c7d8947`, antes de qualquer número): rodar as etapas 1 e 2 **exatamente como pré-registradas** (seção 6 deste documento), apesar da etapa 0 reprovada. Saída integral: `tools/experimento_compasso_por_compasso.py ... --pos-desvio D1`. **Este resultado não pode ser aceito como validação** (critério i não cumprido); vale como informação.

| | resultado |
|---|---|
| etapa 1: faixas em desacordo com gabarito | 43 |
| validação cruzada por artista | **28/43**, igual ao cartão (**28/43**); "sempre binário" 30/43 |
| ganhos / perdas | **0 / 0** (IC95% da diferença +0,00 a +0,00) |
| margem aprendida no ajuste final | **m = 5,10**, bem acima da mediana do \|Δ\| real (2,3, seção 7 do diagnóstico) |
| destino de cada faixa | **3 decidem**, 25 caem na margem, 15 são mistas: **cobertura 7%** |
| etapa 2 (holdout Harmonix, 3 faixas em desacordo) | 1/3, igual ao cartão; cobertura 0% |
| as quatro ternárias que o cartão acerta | todas mantêm o cartão (2 por margem, 2 por mista) |

| critério do desenho | |
|---|---|
| i etapa 0 passa | **não** (reprovou) |
| ii acerto acima do cartão e de "sempre binário", IC acima de 0 | **não** |
| iii perdas = 0 no desacordo | sim |
| iv perdas = 0 no Harmonix | sim |
| v cobertura de pelo menos metade | **não** (7%) |
| vi faixa Rush sintética não decidida | sim |

**Veredito: não aceito**, e **por mérito, não só por construção**: mesmo se o critério (i) fosse ignorado, (ii) e (v) reprovam. O desvio, portanto, **não mudou a conclusão**: ele só a tornou medida.

**O que o resultado diz:**
1. A estrutura existe (seção 7 do [diagnóstico](2026-12-19-compasso-caixa-diagnostico.md): \|Δ\| real ~4× o aleatório), mas **não aponta a família certa melhor que o cartão**. A margem que o aprendizado escolheu (5,10, a mais alta que empata com o melhor acerto de treino) é o sinal: **no ajuste final, nenhuma margem testada superou o cartão**, então a regra aprendeu a se abster. Isso é consequência direta de o empate escolher a maior margem, como o pré-registro mandava.
2. A regra por compasso, com os dados que o detector entrega, **fica como o cartão**: o que ela decide (3 faixas) é sempre a favor do cartão.
3. **Zero perdas** vale pouco aqui: é o efeito de não decidir.

**O que ela não diz:** que **nenhuma** regra por posição de bumbo e caixa serviria, só que **esta**, com **este** detector e **esta** margem aprendida, não serve. Não calculei variantes (por exemplo, a regra sem margem): olhar outro corte do mesmo número seria justamente o desvio que a ADR-0059 proíbe, e as 43 faixas já não são cegas. Uma nova hipótese exige novo protocolo e faixas novas ouvidas pelo dono (ponto 4 da ADR).
