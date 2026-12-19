# Compasso no repertório inteiro: 263 gravações, sem gabarito, e a fila de escuta (2026-12-19)

**Pergunta:** como o motor atual lê o compasso no acervo real do dono (`~/Music/Repertorio`, 263 gravações de louvor, várias versões da mesma obra), e onde as duas leituras do motor discordam?
**Só medição:** `mir_engine` intocado; binário `mir` da `main` (`8248958`; o motor não mudou desde então), `--json`, 0 falhas em 263. Ferramenta: `tools/medir_repertorio_compasso.py` (`--autoteste` prova a contagem e que a mutação separa).

## O que a medição diz (e o que não diz)

**Sem gabarito, isto NÃO é taxa de acerto.** Só há duas coisas confiáveis: a **taxa de cada leitura** e o **desacordo** entre elas. Onde discordam, uma das duas erra; onde concordam, podem errar juntas (é o caso de `We Are The Champions`).

| medida | cartão (`compasso`) | `GradeRitmica` |
|---|---|---|
| binário | 232 (88%) | 201 (76%) |
| ternário | 31 (12%) | 50 (19%) |
| sem família (a grade lê 5 batidas) | 0 | 12 (5%) |

- **Nome do cartão:** 4/4 em 131 (50%), 2/4 em 80 (30%), sem nome em 27, 3/4 em 20, 6/8 em 5. **Duas batidas por compasso em 87 faixas (33%), 76 delas declaradas ambíguas:** é a taxa de "2 batidas" que o PENDING pedia, agora no repertório do dono (no Harmonix era 31%).
- **O cartão admite a dúvida em 105 faixas (40%)** e oferece "3/4 · 6/8" em 31.
- **Desacordo de família: 41 faixas (16%):** 31 em que o cartão diz binário e a grade ternário, 10 no sentido oposto.

## O que o dono já adjudicou dentro do desacordo

Das 41 faixas em desacordo, cinco têm gabarito do dono: a **grade acerta em 3** (`Em Fervente Oração` do Gerson Rufino, `Sossegai`, `Senhor Formoso És - Ele é Exaltado`) e o **cartão em 2** (`Desde os confins da terra`; `Em Fervente Oração` da Julia Vitória, que o cartão lê como 3/4 · 6/8). Cinco era pouco para dizer qual é melhor, e eu li o sentido deles como "a grade ganha onde o cartão lê binário uma música ternária". **Isso estava errado:** com as 35 respostas seguintes do dono (seção "Resultado da escuta da fila"), o cartão acerta em 26 e a grade em 9 neste desacordo.

## Fila de escuta

*(A fila abaixo foi toda ouvida em 2026-12-19; as respostas estão no TSV do gabarito e a leitura na seção "Resultado da escuta".)* Cada linha abaixo é uma faixa em que o motor se contradiz. **Escutar essas 41 é o que mais reduz a dúvida**, mais que qualquer ajuste de motor: cada resposta do dono vira gabarito e desempata o A/B de usar a grade no cartão. Em negrito, o que o dono já disse.

### Cartão binário × grade ternária (31)

| faixa | cartão | grade | dono já adjudicou |
|---|---|---|---|
| Atrai-Me (Ao vivo) [MEUgrcYgNmU] | 4/4 | 3 |  |
| Bem Supremo (Acústico Ao Vivo) [IQmFAf5MpdM] | 2/4 (ambíguo) | 3 |  |
| Cantai (Ao Vivo) [qhXapfyShMM] | 4/4 | 6 |  |
| Canção do Apocalipse (Ao Vivo) [5j0arvaKdqk] | 2/4 (ambíguo) | 3 |  |
| Celebrar Vitória [lhB4NTwAZ1g] | 2/4 (ambíguo) | 6 |  |
| Confissões [WZDbCw7Y7jg] | 2/4 (ambíguo) | 3 |  |
| Ele Vive [F3E_1cgAYeI] | 4/4 | 3 |  |
| Em Fervente Oração [jXs8FZnq2l8] | 4 bat. | 6 | **3/4**; acerta: grade |
| Eterno Deus (Ao Vivo) [D67gv66OmFc] | 2/4 (ambíguo) | 6 |  |
| Eu Te Quero [p4F0XaMrU78] | 2/4 (ambíguo) | 6 |  |
| Família 2026 [arDDEAS6jNU] | 4/4 | 6 |  |
| Há Um Lugar (Ao Vivo) [mUubQBy5OVY] | 4/4 | 6 |  |
| Jesus me transformou [nUi9k_Y9p8I] | 4 bat. | 6 |  |
| Louvor e Honra (Ancient Of Days) (Ao Vivo) [7rddOAFNkDQ] | 4/4 | 3 |  |
| Me Ama (Ao Vivo) [lSwiHA8gymg] | 4/4 | 6 |  |
| Me Atraiu (Ao Vivo) [Z6cONvRUFZQ] | 2/4 (ambíguo) | 6 |  |
| Mil Graus [QTC7_DVENZA] | 2/4 (ambíguo) | 3 |  |
| O Elo [YWC6e6-8Orw] | 4/4 | 6 |  |
| Ousado Amor [YIW7V4xk-yI] | 2 bat. (ambíguo) | 6 |  |
| Perdão [BmDLlq1uRck] | 2/4 (ambíguo) | 3 |  |
| Poder Pra Salvar (Mighty to Save) [gMunWvGyJTs] | 4/4 | 3 |  |
| Santo nome [Q-3R5t6xAls] | 2/4 (ambíguo) | 6 |  |
| Senhor Formoso És - Ele é Exaltado [L-PMBXKmaQk] | 4/4 | 3 | **6/8**; acerta: grade |
| Senhor Te Quero [JMV-K0d1QYQ] | 4/4 | 6 |  |
| Sobre As Águas [sL30wkLYW7w] | 4/4 | 6 |  |
| Sossegai [547QSsNZSuE] | 4/4 | 6 | **3/4**; acerta: grade |
| Tu Sondas (Live) [MvMRg1cNxWo] | 4 bat. | 3 |  |
| Tudo é Teu (Take it All) [QPBmZ6pws48] | 4/4 | 6 |  |
| Tú és Santo [FJY-_jP08_s] | 4/4 | 3 |  |
| Vem Me Buscar (Ao Vivo) [t6Pd8gXIASU] | 2/4 (ambíguo) | 6 |  |
| Videira [_7SULw8uDkU] | 2/4 (ambíguo) | 6 |  |

### Cartão ternário × grade binária (10)

| faixa | cartão | grade | dono já adjudicou |
|---|---|---|---|
| Amigo de Deus (Ao Vivo) [N2AMyjcoNuI] | 3/4 (ambíguo) | 4 |  |
| Caia Fogo (Ao Vivo) [ZgXb-JdQkEw] | 3/4 (ambíguo) | 4 |  |
| Cantai louvores [XNAecNxj1nc] | 3/4 (ambíguo) | 4 |  |
| Colossenses 1 [gk7XWCMwO94] | 6/8 | 4 |  |
| Desde os confins da terra [O7vX1Xib8tE] | 3 bat. (ambíguo) | 4 | **6/8**; acerta: cartão |
| Ele Vem (Ao Vivo) [YudXB8MZRTs] | 3 bat. (ambíguo) | 4 |  |
| Em Fervente Oração (Acústico) [ATf82aQvacY] | 3/4 (ambíguo) | 4 |  |
| Exaltai (Ao Vivo) [uaPpowTEyN8] | 3/4 (ambíguo) | 4 |  |
| Primeira Essência (Ao Vivo) [7gooZ0RZLcY] | 3/4 (ambíguo) | 4 |  |
| Tudo Entregarei [elxxbEoBxRE] | 3/4 (ambíguo) | 4 |  |

## Resultado da escuta da fila (2026-12-19): a grade perde

O dono ouviu a fila e respondeu as 36 faixas abertas (35 com um compasso só; `Ousado Amor` ele descreveu como "4/4 e/ou 6/8", binário no começo e ternário a partir dos 4 minutos, que mistura famílias e fica fora da conta). Com o gabarito já dito, são **63 faixas**, cruzadas por `tools/cruzar_gabarito_compasso.py`:

| onde o motor discorda (35 faixas) | o dono ouviu | quem acerta a família |
|---|---|---|
| cartão **binário** × grade **ternária** (27) | 4/4 em 23, 2/4 em 1, 6/8 em 3 | **cartão em 24**, grade em 3 |
| cartão **ternário** × grade **binária** (8) | 4/4 em 6, 6/8 em 2 | **grade em 6**, cartão em 2 |
| total | | **cartão 26, grade 9** |

No conjunto todo (63), a família está certa no cartão em 45 (71%) e na grade em 32 (51%); o nome do cartão acerta em 24 e só oferece a certa entre as alternativas em 8. **Trocar a família do cartão pela da grade tem 15 ganhos e 28 perdas (saldo −13)** e regride faixas que hoje acertam. A tabela de 27 músicas (grade 23/27, saldo +5) que parecia favorecer a grade vinha de um conjunto montado só com músicas de gabarito ternário já conhecido: provavelmente por viés de seleção (hipótese minha, não medida): eram músicas que o dono declarou por serem ternárias, o que favorece quem lê ternário. Eu li aquilo como sinal a favor da grade; **a fila, que não foi escolhida por mim, o desfez**.

Duas leituras do que o motor erra, só com o que foi ouvido:
- **a grade lê 3 ou 6 batidas em muita música que o dono ouve em binário** (24 de 27 faixas neste lado: 23 em 4/4 e 1 em 2/4): a "ternária" da grade não é confiável como desempate sozinha;
- **o cartão lê ternário em 6 faixas que o dono ouve em 4/4** (Amigo de Deus, Caia Fogo, Cantai louvores, Exaltai, Primeira Essência, Tudo Entregarei), todas com "3/4 (ambíguo)"; a grade, binária, acerta ali.

**Limites:** as 63 não são uma amostra do repertório: 35 delas são, por construção, faixas em que o motor se contradiz, então "cartão 71%" não é taxa de acerto do repertório; só vale a comparação cartão × grade **dentro do desacordo**. Um único ouvinte (o dono), sem segunda anotação. `Amigo de Deus` tem acordes no contratempo do "e", e o dono respondeu 4/4.

O que isto autoriza e não autoriza: **a troca pura da família do cartão pela da grade está refutada** com este conjunto; não autoriza, por si, mexer no motor para outra regra (por exemplo usar a grade só para confirmar um ternário do cartão, ou rebaixar o "3/4 (ambíguo)" quando a grade é binária: 6 de 8 casos, mas 8 é pouco para um limiar). Qualquer regra nova é decisão de motor, com A/B no golden e nestas 63, sem perder nenhum acerto atual.

## Como cruzar novas respostas (ferramenta pronta)

`tools/cruzar_gabarito_compasso.py` junta respostas em TSV (colunas `id` e `resposta`; `3/4|6/8` aceita as duas da mesma família; vazio = não ouvida) ao cartão e à grade dos relatórios `mir --json` e imprime o acerto de família, o do nome e as listas de **ganhos** e **perdas** da troca; não decide nada. O gabarito completo, com a fonte de cada resposta, está em `2026-12-19-compasso-gabarito-do-dono.tsv`; a fila aberta tem hoje 1 faixa (`Ousado Amor`).

```bash
python3 tools/cruzar_gabarito_compasso.py --autoteste
python3 tools/cruzar_gabarito_compasso.py --relatorios <rel> [--relatorios <rel2>] --indice <indice.json> \
    --respostas docs/insights/2026-12-19-compasso-gabarito-do-dono.tsv [--respostas <novas.tsv>] [--modelo fila.tsv]
```

A coluna `id` aceita o id do relatório ou um trecho do caminho/nome (`[547QSsNZSuE]`); trecho que não acha ou que acha mais de uma faixa, resposta inválida e duas respostas diferentes para a mesma faixa param a ferramenta. Os relatórios e o índice vêm de `mir <audio> --json` sobre `~/Music/Repertorio`, `~/Music/EstudoMetro` e `~/Music/GabaritoBennett` (o gerador fica fora do repositório; a identidade da faixa é o caminho do áudio).

## Pareceres

1. **O cartão lê binário em 88% do repertório e a grade em 76%.** Num acervo de louvor, onde 6/8 e 3/4 são comuns, as 19 faixas ternárias a mais da grade são o sinal de que o cartão perde ternários (2 batidas = o pulso pontuado do 6/8; 4/4 por oitava). Não provava, e a escuta mostrou o contrário: a grade lê ternário em 24 faixas que o dono ouve em binário (23 em 4/4, 1 em 2/4).
2. **Nada aqui autoriza mudar o motor.** Sem gabarito, a taxa de cada leitura não diz qual acerta. A saída útil é a fila: 41 faixas para o dono ouvir e dizer 3/4, 6/8 ou 4/4.
3. **Para o A/B:** com as respostas da fila, o conjunto com gabarito passou de 27 para 63 (cinco da fila já estavam nos 27). O resultado está na seção "Resultado da escuta da fila": a troca pura da grade no cartão regride (saldo −13).

## Limites

- **Várias gravações da mesma obra** (ao vivo, acústico, estúdio) entram como faixas separadas: a taxa é por gravação, não por obra.
- **12 faixas** (5%) têm a grade em 5 batidas e ficam fora da comparação (não são binárias nem ternárias).
- Os áudios vêm de YouTube/clipes; o arranjo pode mudar o compasso percebido (caso do `Em Fervente Oração`).
- O motor é determinístico, mas o número vale só para esta versão.
