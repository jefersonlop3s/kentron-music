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

*(preenchido depois da execução)*
