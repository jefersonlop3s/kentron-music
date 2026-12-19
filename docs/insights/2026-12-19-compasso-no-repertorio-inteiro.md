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

Das 41 faixas em desacordo, cinco têm gabarito do dono: a **grade acerta em 3** (`Em Fervente Oração` do Gerson Rufino, `Sossegai`, `Senhor Formoso És - Ele é Exaltado`) e o **cartão em 2** (`Desde os confins da terra`; `Em Fervente Oração` da Julia Vitória, que o cartão lê como 3/4 · 6/8). Cinco é pouco para dizer qual é melhor, mas o sentido combina com o resto: **a grade ganha onde o cartão lê binário uma música ternária (31 casos nesta lista) e o cartão ganha onde a grade lê 4 numa ternária** (10 casos).

## Fila de escuta

Cada linha abaixo é uma faixa em que o motor se contradiz. **Escutar essas 41 é o que mais reduz a dúvida**, mais que qualquer ajuste de motor: cada resposta do dono vira gabarito e desempata o A/B de usar a grade no cartão. Em negrito, o que o dono já disse.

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

## Como fechar a fila (ferramenta pronta)

A fila **ainda aberta** tem 36 faixas (as 41 menos as 5 que o dono já adjudicou), em `2026-12-19-compasso-fila-de-escuta.tsv`: colunas `id`, `faixa`, `cartao`, `grade`, `resposta`. Quem ouvir preenche `resposta` com `3/4`, `6/8`, `4/4`, `2/4` ou `12/8` (`3/4|6/8` aceita as duas, para faixa ambígua de propósito); linha em branco = ainda não ouvida. O gabarito já dito pelo dono (28 gravações, com a fonte de cada uma) está em `2026-12-19-compasso-gabarito-do-dono.tsv`.

`tools/cruzar_gabarito_compasso.py` junta os dois arquivos aos relatórios `mir --json` e imprime: acerto de família do cartão e da grade, acerto do nome, e a lista de **ganhos** (a grade acerta e o cartão não) e **perdas** (o cartão acerta e a grade não) de trocar a família do cartão pela da grade. Com o gabarito de hoje (sem a fila) o resultado é: cartão 19/28, grade 23/28, 6 ganhos e 2 perdas. A ferramenta não decide a troca; a regra do dono (não regredir o que já acerta) é lida na lista de perdas.

```bash
python3 tools/cruzar_gabarito_compasso.py --autoteste
python3 tools/cruzar_gabarito_compasso.py --relatorios <rel> [--relatorios <rel2>] --indice <indice.json> \
    --respostas docs/insights/2026-12-19-compasso-gabarito-do-dono.tsv --respostas <fila-preenchida.tsv>
```

A coluna `id` aceita o id do relatório ou um trecho do caminho/nome (`[547QSsNZSuE]`, `EstudoMetro/billie-jean`); trecho que não acha ou que acha mais de uma faixa, resposta inválida e duas respostas diferentes para a mesma faixa param a ferramenta com o motivo. Os relatórios e o índice vêm de `mir <audio> --json` sobre `~/Music/Repertorio`, `~/Music/EstudoMetro` e `~/Music/GabaritoBennett` (o gerador usado fica fora do repositório; a identidade da faixa é o caminho do áudio).

## Pareceres

1. **O cartão lê binário em 88% do repertório e a grade em 76%.** Num acervo de louvor, onde 6/8 e 3/4 são comuns, as 19 faixas ternárias a mais da grade são o sinal de que o cartão perde ternários (2 batidas = o pulso pontuado do 6/8; 4/4 por oitava). Não prova, mas aponta o A/B de amanhã.
2. **Nada aqui autoriza mudar o motor.** Sem gabarito, a taxa de cada leitura não diz qual acerta. A saída útil é a fila: 41 faixas para o dono ouvir e dizer 3/4, 6/8 ou 4/4.
3. **Para o A/B:** com as respostas da fila, o conjunto com gabarito passa de 27 para até 63 (cinco da fila já estão nos 27); a regra "não perder nenhum acerto atual" passa a valer com repertório real, e não só com o Harmonix (quase todo 4/4).

## Limites

- **Várias gravações da mesma obra** (ao vivo, acústico, estúdio) entram como faixas separadas: a taxa é por gravação, não por obra.
- **12 faixas** (5%) têm a grade em 5 batidas e ficam fora da comparação (não são binárias nem ternárias).
- Os áudios vêm de YouTube/clipes; o arranjo pode mudar o compasso percebido (caso do `Em Fervente Oração`).
- O motor é determinístico, mas o número vale só para esta versão.
