# Compasso por compasso: desenho do experimento (2026-12-19)

**Origem:** o experimento da subdivisão no pulso ([protocolo e resultado](2026-12-19-compasso-subdivisao-protocolo-e-resultado.md)) não aceitou nenhuma característica e deixou aberta a versão que o dono descreveu: bumbo e caixa em posições esperadas **dentro do compasso**, nos dois níveis de pulso, em que "o 'e' binário não se encaixa no ternário" e "a semínima pontuada grita contra a tercina". Este documento é só o **desenho**: nada foi implementado nem medido aqui, e `mir_engine` não é tocado.

## 1. O que a checagem de premissa mostrou (medido agora, só leitura)

Nas 63 faixas com gabarito, o intervalo mediano entre as batidas de `tempo.batidas_s` (o rastreador) é de **0,30 a 0,36 s em todos os compassos** (3/4: 0,36; 4/4: 0,34; 6/8: 0,34). A razão entre o intervalo da grade rítmica e o do rastreador não é constante: nas faixas em 4/4 vai de 1,0 a 2,1 (mediana 1,9), em 6/8 de 1,0 a 2,8 (mediana 1,3) e em 3/4 de 1,0 a 2,7 (mediana 1,3). Conclusões que o desenho assume:

- o rastreador marca algo próximo de uma **colcheia** (ou de uma subdivisão ainda mais fina), e não o pulso do compasso; o experimento anterior, que media a fase "dentro do pulso do rastreador", media na prática a fase **dentro da colcheia**: a "fase 1/2" era uma semicolcheia. Isso explica boa parte do sinal fraco e **não pode ser reaproveitado como foi**;
- o nível do pulso **varia de faixa para faixa** e é justamente o que está em disputa entre o cartão e a grade; o desenho não pode assumir um nível, tem de testá-lo como hipótese.

## 2. A ideia, em termos testáveis

Em vez de procurar um padrão sem hipótese, **colocar as duas leituras em disputa frente a frente** e deixar os ataques de bumbo e caixa decidirem qual das duas gradas eles respeitam. Para cada faixa em desacordo há duas hipóteses prontas, que já vêm dos relatórios:

- `H_c`, a do **cartão**: duração de compasso `compasso.compasso_s` (e `inicio_s`), com a família que o cartão disse;
- `H_g`, a da **grade**: `grade_ritmica.periodo_mediano_s × batidas_por_compasso`, com a família que a grade disse.

Cada hipótese é uma duração de compasso `T` e uma família (binária ou ternária). O teste pergunta qual das duas explica melhor **onde** caem os bumbos e as caixas. Só há duas hipóteses por faixa, o que mantém baixos os graus de liberdade (a única busca livre é a **fase** do compasso, descrita abaixo).

## 3. Os modelos de posição (para o dono corrigir, ver a seção 8)

A posição é medida em **fração do compasso** (0 = tempo 1). Cada família tem uma grade de posições permitidas ("encaixe") e posições esperadas para o bumbo e para a caixa. Tudo abaixo é a leitura do desenho, **não** dado do repositório:

| compasso | grade de encaixe (frações do compasso) | bumbo esperado | caixa esperada |
|---|---|---|---|
| 4/4 | múltiplos de 1/8 (colcheia) e 1/16 | 0 e 1/2 (tempos 1 e 3) | 1/4 e 3/4 (tempos 2 e 4) |
| 2/4 | múltiplos de 1/4 e 1/8 | 0 | 1/2 |
| 3/4 | múltiplos de 1/6 (colcheia) e 1/12 | 0 | 1/3 e/ou 2/3 (tempos 2 e 3) |
| 6/8 | múltiplos de 1/6 (colcheia) e 1/12 | 0 (às vezes 1/2) | 1/2 (tempo 4, a segunda semínima pontuada) |

O que separa binário de ternário é duplo:
1. **o encaixe**: posições como 1/8 e 3/8 (o "e" do 4/4) **não existem** na grade de 1/6, e 1/6 e 1/3 não existem na de 1/8; um ataque no "e" binário cai fora da grade ternária e vice-versa;
2. **o acento** dentro de uma mesma grade: 3/4 e 6/8 usam a mesma grade de 1/6, mas o 3/4 acentua 0, 1/3 e 2/3 e o 6/8 acentua 0 e 1/2 (a semínima pontuada); é o par que o dono chamou de "2+2+2 contra 3+3", e o cartão já oferece como alternativas. Este experimento é sobre binário × ternário; o par 3/4 × 6/8 fica como pergunta seguinte.

## 4. A estatística

Para uma hipótese `H = (T, família)` e uma fase `φ` (onde o compasso começa), com os ataques `x` do relatório (`percussao.bumbos_s` e `caixas_s`):

1. **Posição:** `p = ((t − φ) mod T) / T` para cada ataque.
2. **Encaixe:** a fração dos ataques com `p` a menos de `tol` (em **segundos**, 35 ms, convertida em fração de `T`) de um ponto da grade da família, **menos** a fração que um ataque aleatório teria por acaso (densidade da grade vezes `2·tol/T`). A subtração impede que a grade mais densa ganhe só por ter mais pontos.
3. **Acento:** o bumbo no tempo forte esperado e a caixa na posição esperada, com pesos fixos e iguais (+1 por ataque em posição esperada, −1 por ataque do mesmo instrumento num ponto da grade que a família não prevê para ele), normalizados pelo número de ataques.
4. **Ajuste da hipótese:** `A(H, φ) = encaixe + acento`; a fase é escolhida por **máximo** sobre candidatas (cada bumbo, e as posições da grade da grade rítmica), e o `A(H)` é o máximo.
5. **Janelas:** para tratar variação de andamento e músicas que mudam de métrica (`Ousado Amor` fica binária e vira ternária aos 4 minutos), o cálculo é feito em **janelas de 8 compassos** da hipótese, cada uma com a sua fase; a faixa recebe a **mediana** dos `A` por janela, e as janelas ficam disponíveis para olhar a faixa por trecho. Janelas com menos de 12 ataques são ignoradas.
6. **Disputa:** `Δ = A(H_g) − A(H_c)`; positivo favorece a grade.

**Calibração contra o acaso (obrigatória).** O máximo sobre fases favorece quem tem mais pontos livres, e uma estatística que ganha "sempre" não separa nada. Cada `A` é comparado com uma **distribuição nula**: 200 deslocamentos circulares dos ataques por quantidades aleatórias de segundos (preserva a densidade e a estrutura local, quebra a relação com a grade). O que entra na decisão é `A` menos a média nula, dividido pelo desvio nulo (z). Sem passar da nula, o `Δ` não vale.

## 5. Decisão e limiar

Onde o cartão e a grade discordam, a regra candidata é: ficar com a grade só se `Δ_z > m`; caso contrário, **manter o cartão** (o conservador). `m` é o **único parâmetro aprendido**, em validação cruzada deixando um artista de fora, escolhendo o `m` de maior acerto no treino e, em empate, o **maior** (o mais conservador). Os modelos de posição, a tolerância (35 ms), a janela (8 compassos) e os pesos ficam **fixos neste documento** e só mudam por uma versão nova dele, com a razão registrada.

## 6. Protocolo de validação

**Etapa 0, validar os modelos antes de usá-los (sem os leitores do motor).** O golden do Harmonix traz os **tempos de compasso reais** (`beats` com a posição 1 = bar). Com `T` e `φ` do golden, **corrigidos pelo deslocamento de fase do áudio baixado** (`tools/fixtures/harmonix/grade_alinhamento_croma.json`, que existe porque o áudio do YouTube não começa no mesmo instante das anotações), mede-se, nas 26 gravações locais, **a que fração das posições esperadas os bumbos e as caixas detectados pelo motor realmente caem** (por exemplo, em 4/4, a caixa nos tempos 2 e 4). Isso mede duas coisas que o experimento anterior não mediu: se os **modelos de posição da seção 3** descrevem música real (23 das 30 faixas do golden são 4|4; 6|8, 6|4 e 3|4 têm 2 cada, poucas, e a divisão entre as 26 com áudio local não foi contada) e se o **detector de bumbo e caixa do motor** é bom o bastante. **Se a etapa 0 reprovar** (por exemplo, caixa fora do esperado em mais de metade dos 4/4), o experimento para aí e o resultado é "o detector não sustenta a ideia", sem tocar nos leitores.

**Etapa 1, a disputa nas faixas em desacordo.** As 43 faixas com gabarito do dono (33 de cartão binário × grade ternária e 10 do inverso), validação cruzada por artista, ganhos e perdas contra o cartão, IC de 95% por bootstrap da diferença pareada, o mesmo critério do experimento anterior, com a referência "sempre binário" no resultado desde o início (30/43).

**Etapa 2, holdout externo.** As faixas do Harmonix em desacordo (3 hoje) e a regra aplicada ao conjunto inteiro de 26, para contar falsos ternários em 4/4.

**Critério de aceite (fixado agora).** Candidata a proposta de motor só se, ao mesmo tempo: (i) a etapa 0 passar (a definição do limite está na ferramenta, escrita antes de rodar); (ii) na etapa 1, acerto na validação cruzada maior que o do cartão **e maior que o de "sempre binário"**, com limite inferior do IC de 95% da diferença acima de zero; (iii) **perdas = 0** no desacordo; (iv) perdas = 0 no Harmonix; (v) as quatro faixas que o cartão lê certo e a grade como binário (`Desde os confins da terra`, `Em Fervente Oração` acústico, `Colossenses 1`, `Ele Vem`) listadas uma a uma no resultado, sem exigir que passem. Faltando qualquer um dos cinco, "não aceito".

**O que o dono precisa saber antes de aceitar o critério:** com 43 faixas e perdas = 0 exigido, é um critério duro, de propósito (regra do dono de não regredir o que acerta). A consequência é que a regra pode ser "não aceita" mesmo tendo sinal. Nesse caso o resultado diz **se há sinal** (a pergunta do dono: um cruza o outro) e o próximo passo seria usar a informação só como **aviso na tela** ("a grade e o cartão discordam e os ataques apoiam a grade"), sem mudar a leitura, o que é decisão de produto e não de motor.

## 7. Implementação prevista (depois da aprovação)

`tools/experimento_compasso_por_compasso.py`, só leitura sobre `mir --json`, com:
- as funções de posição, encaixe, acento, janelas e nula, cada uma com teste sintético de compasso conhecido (um 4/4, um 3/4 e um 6/8 gerados com bumbo e caixa nas posições da tabela, mais ruído e tempo variável);
- autoteste e mutações: encaixe sem subtrair o acaso (tem de deixar a grade densa ganhar), tolerância colapsada, modelos trocados (4/4 ↔ 6/8; reprova o caso sintético), e a validação cruzada sem otimismo (rótulos aleatórios);
- a etapa 0 e a etapa 1 no mesmo comando, com o `--protocolo` imprimindo o critério antes dos números.

Ordem: ferramenta e etapa 0 primeiro (se reprovar, para), depois as etapas 1 e 2, e o resultado vai neste mesmo documento, em uma seção "Resultado", como foi feito no experimento anterior.

## 8. Pontos que dependem do dono

1. **Os modelos da seção 3 estão certos para o repertório?** Em especial: no 6/8 de louvor, o bumbo e a caixa caem em 0 e 1/2? O 3/4 tem a caixa em 1/3 e 2/3 ou só em 2/3? O 4/4 tem a caixa em 1/4 e 3/4 também nas músicas mais lentas, ou há muita marcação em colcheia no pedal do bumbo? Qualquer correção entra na tabela **antes** de rodar.
2. **O critério de perdas = 0** (a regra "não regredir o que já acerta") fica como está ou se aceita a leitura em "aviso na tela" se ela não passar?
3. **Faixa sem bateria** (violão e voz, piano e voz): o detector acha poucos bumbos e caixas (ou nenhum, ou confunde o toque do instrumento). Pelo desenho, essas faixas ficam sem `Δ` e o cartão vale. Está bem assim?

## 9. Limites que já estão no desenho

- a qualidade do detector de bumbo e caixa é o maior risco e por isso é a etapa 0; se for ruim, a ideia não está testada, está bloqueada;
- só duas famílias (binário e ternário) por vez; o par 3/4 × 6/8 e o 12/8 não entram;
- 63 faixas e um único ouvinte, os mesmos limites de antes; o Harmonix ajuda pouco para ternário (poucas faixas);
- este desenho já viu duas sondagens nas 63 faixas (o pulso e a razão do nível): não é cego a elas, e a etapa 0 no Harmonix (dados que não entraram em nenhum ajuste) é a defesa.
