# Subdivisão dos ataques como desempate entre cartão e grade: protocolo e resultado (2026-12-19)

**Origem:** ideia do dono depois da escuta da fila. O cartão e a grade rítmica discordam porque cada um "ouve" num ponto; em vez de escolher um, cruzar o que cada um mede. Um binário tem um "e" (colcheia em fase 1/2 do pulso) que não cabe no ternário; o ternário tem a semínima pontuada contra a tercina (sestina no 6/8, seis colcheias no 3/4, doze semicolcheias no 6/8), e o par caixa × bumbo cai em pontos diferentes. O dono pediu validação, não adoção.

**Só leitura:** a ferramenta (`tools/experimento_subdivisao_compasso.py`) lê os relatórios `mir --json` que já existem. `mir_engine` não é tocado.

## Protocolo (escrito antes do resultado)

**O que já se viu antes de escrever isto.** Uma sondagem exploratória rápida, nas 63 faixas com gabarito, mostrou que a diferença "massa de tercina − massa do 'e'" separa ternário de binário no desacordo com AUC 0,77 (intervalo 0,61–0,90), e que, como regra isolada com limiar escolhido depois de ver os dados, só empata com o cartão (28 de 43). Portanto **este protocolo não é cego para essa característica**: o que ele acrescenta é o limiar aprendido sem olhar a faixa de teste, o holdout externo e um critério de aceite fixado de antemão.

**Dados.**
- *Desenvolvimento:* as 63 faixas com gabarito do dono (`2026-12-19-compasso-gabarito-do-dono.tsv`). O conjunto de decisão (E1) é o **desacordo**: faixas em que a família do cartão e a da grade são conhecidas e diferentes (43 hoje).
- *Holdout externo (E2):* as 26 gravações do Harmonix Set que existem localmente, com o compasso do golden (`tools/fixtures/harmonix/grade_golden.json`; `4|4` e `2|4` = binário; `6|8`, `6|4` e `3|4` = ternário). **Nada dele entra no ajuste de limiar nem na escolha de característica.**

**Características** (todas de um relatório: ataques = `percussao.bumbos_s` e `caixas_s`; pulso = `tempo.batidas_s`; positivo = ternário):
- `F1` tercina − "e", **todos** os ataques: massa em fase 1/3 e 2/3 (±0,06) menos massa em fase 1/2 (±0,07), com a fase de cada ataque medida dentro do intervalo entre duas batidas.
- `F2` o mesmo só com a **caixa**; `F3` o mesmo só com o **bumbo**.
- `F4` periodicidade: contagem de ataques por intervalo de pulso, autocorrelação com média removida; `r3 − máx(r2, r4)`.
- `F5` voto de maioria entre `F1`, `F2` e `F4` já limiarizados.

**Limiar.** Para cada característica, aprendido **só no treino** de cada dobra, escolhendo o ponto médio entre valores vizinhos que maximiza o acerto de família (empate: o mais próximo de zero). **Validação cruzada deixando um grupo de fora**, onde o grupo é o artista (a pasta do artista no acervo; cada gravação dos conjuntos de estudo é um grupo).

**Como a característica é usada.** Só **onde o cartão e a grade discordam** (desempate): a família que a característica indica substitui a do cartão. Assim ela não toca nenhuma faixa em que os dois concordam, e a regra de não regredir acertos atuais vale ali por construção. Medidas: acerto de família na validação cruzada contra o do cartão no mesmo conjunto; **ganhos** (cartão errado, característica certa) e **perdas** (cartão certo, característica errada), separados por direção (cartão binário × grade ternária e o inverso); intervalo de 95% por bootstrap da diferença pareada em relação ao cartão.

**Critério de aceite (fixado agora).** Uma característica só vira candidata a proposta de motor se, **ao mesmo tempo**: (i) o acerto na validação cruzada do desacordo for maior que o do cartão **e** o limite inferior do intervalo de 95% da diferença for maior que zero; (ii) **perdas = 0** no desacordo (nenhum acerto atual do cartão se perde); (iii) **perdas = 0** nas faixas em desacordo do Harmonix, aplicando o limiar aprendido nas 63. Faltando qualquer um, o resultado é "não aceito" e é escrito como tal. Mesmo aceita, **não muda o motor**: a próxima etapa seria A/B no golden completo, com decisão do dono.

**Limites declarados de antemão.**
- A fase é medida dentro do **pulso do rastreador**, e não dentro do compasso, e não se sabe em que nível o rastreador marcou o pulso (a semínima pontuada do 6/8 ou a colcheia): o mesmo padrão de ataques pode aparecer deslocado de nível. O "dentro do compasso" com bumbo no tempo forte e caixa em posição esperada fica como etapa seguinte, se o pulso não bastar.
- Bumbo e caixa vêm do detector do próprio motor, com erro de detecção que não foi medido aqui.
- Poucas faixas: 43 no desacordo, 13 delas ternárias; a validação cruzada limita o otimismo, mas não cria dado.
- Um único ouvinte para o gabarito.

## Resultado

Rodado uma vez, com o protocolo acima, em 63 faixas com gabarito (43 em desacordo: 33 com cartão binário × grade ternária e 10 com o inverso) e 26 do Harmonix (3 em desacordo). **Nenhuma característica foi aceita.** Autoteste da ferramenta: ok, incluindo a mutação que tira a regra de perdas do aceite (reprova, como deve), a que apaga a fase (F1 perde o sinal) e o teste de que a validação cruzada não é otimista (rótulo aleatório fica perto do acaso).

**Protocolo (limiar aprendido nas 63, validação cruzada por artista), acerto de família no desacordo (43):**

| característica | AUC | validação cruzada | cartão | ganhos / perdas | IC95% da diferença | Harmonix (3 em desacordo) |
|---|---|---|---|---|---|---|
| F1 tercina − "e", todos os ataques | 0,77 | 25 | 28 | 7 / 10 | −0,26 a +0,12 | 1 × 1 do cartão, 0 / 0 |
| F2 o mesmo, só caixa | 0,63 | 24 | 28 | 11 / 15 | −0,33 a +0,14 | 3 × 1, 2 / 0 |
| F3 o mesmo, só bumbo | 0,79 | 28 | 28 | 7 / 7 | −0,16 a +0,16 | 1 × 1, 0 / 0 |
| F4 periodicidade `r3 − máx(r2, r4)` | 0,46 | 10 | 28 | 1 / 19 | −0,58 a −0,26 | 2 × 1, 1 / 0 |
| F5 voto de F1, F2, F4 | — | 23 | 28 | 8 / 13 | −0,33 a +0,09 | 2 × 1, 1 / 0 |

Falharam todos no critério (i) (acerto maior que o do cartão com limite inferior do intervalo acima de zero) e no (ii) (perdas = 0 no desacordo). **Referência que o protocolo não tinha e que muda a leitura:** dizer sempre "binário" acerta **30 de 43** no desacordo, mais que o cartão (28). Em outras palavras, nesta amostra o desacordo é majoritariamente binário, e qualquer regra que ganha só por "na dúvida, binário" parece boa sem separar nada.

**Variante exploratória, fora do protocolo** (a única mudança: o limiar aprende só nas faixas em desacordo, porque o protocolo dizia "aprendido nas 63", e a proporção binário × ternário do desacordo é outra; olhei esta variante **depois** de ver o resultado oficial, então vale como pista e não como prova):

| característica | validação cruzada | ganhos / perdas | IC95% da diferença |
|---|---|---|---|
| F1 | **32**/43 | 6 / 2 | −0,02 a +0,23 |
| F5 | 31/43 | 6 / 3 | −0,07 a +0,21 |
| F2, F3, F4 | 30/43 (= sempre "binário") | 6 / 4 | −0,09 a +0,19 |

Só `F1` e `F5` passam um pouco da referência de 30. `F1` perde duas faixas que o cartão acerta (`Santo nome`, que o dono ouve em 4/4, e `Ele Vem`, que ouve em 6/8) e o intervalo encosta em zero por baixo: **não atende o critério** (perdas = 0 e limite inferior > 0), e por isso o veredito segue "não aceita".

**O que o resultado diz, só com o que foi medido:**
1. **A subdivisão dos ataques separa de verdade, mas pouco e no lugar errado para decidir.** `F1` e `F3` têm AUC 0,77 e 0,79 no desacordo (intervalo do `F1` na sondagem anterior: 0,61 a 0,90), isto é, há informação; só que ela não vira regra que acerte mais que o cartão sem perder nada.
2. **O limiar não transporta de um conjunto para outro** (a diferença de 25 para 32 acertos em `F1` vem só de onde o limiar é aprendido): é sinal fraco e sensível à calibração, com 43 faixas.
3. **As faixas que qualquer regra do tipo "na dúvida, binário" perde são as mesmas:** `Desde os confins da terra`, `Em Fervente Oração` (acústico), `Colossenses 1` e `Ele Vem`, todas ternárias que o cartão lê como ternário e a grade como binário (o pulso pontuado do 6/8 e a hemíola do 3/4). A fase dentro do pulso do rastreador não enxerga o que as distingue, e é aí que o argumento do dono (a semínima pontuada contra a tercina, bumbo e caixa dentro do compasso) ainda não foi testado, porque o desenho atual só mede a posição **no pulso**.
4. **Holdout do Harmonix:** só 3 faixas em desacordo; `F2` acerta as 3 contra 1 do cartão (2 ganhos, 0 perdas), mas 3 faixas não sustentam conclusão, e a mesma característica falha no conjunto de 43.

**O que não foi feito e o que viria depois:**
- posição dentro do **compasso** (bumbo no tempo forte, caixa em posição esperada para cada compasso candidato 2, 3, 4 e 6), e as duas hipóteses de nível de pulso (colcheia contra semínima pontuada), que é a leitura mais fiel ao que o dono descreveu e que este experimento não cobre;
- mais gabarito de faixas em desacordo (hoje 43; só as 41 do acervo, mais as que o dono for acrescentando), e as 10 faixas de cartão ternário × grade binária (4 delas ternárias) são o caso a resolver;
- **nada do motor muda por este resultado.** A próxima decisão é do dono: vale tentar a versão por compasso, ou parar aqui e manter o cartão como está.

Reprodução (os relatórios `mir --json` estão fora do repositório):

```bash
python3 tools/experimento_subdivisao_compasso.py --autoteste
python3 tools/experimento_subdivisao_compasso.py --relatorios <rel_acervo> --relatorios <rel_estudo> --indice <indice.json> \
    --respostas docs/insights/2026-12-19-compasso-gabarito-do-dono.tsv \
    --harmonix-golden tools/fixtures/harmonix/grade_golden.json --harmonix-relatorios <rel_harmonix> [--limiar-no-desacordo]
```
