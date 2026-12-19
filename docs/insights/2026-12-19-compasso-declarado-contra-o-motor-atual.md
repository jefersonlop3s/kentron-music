# Compasso declarado × motor atual: 25 músicas com gabarito e 4 sem (2026-12-19)

**Pergunta do dono:** validar as músicas já demarcadas, pesquisar as que não se sabe e confrontar com o motor atual. **Só medição:** `mir_engine` não foi tocado; o binário é o `mir` da `main` (`8248958`), `--json`.

## O que foi medido

- **Conjuntos demarcados:** `~/Music/EstudoMetro` (9: 3 em 3/4, 3 em 6/8, 3 em 4/4, `lista.tsv`), `~/Music/GabaritoBennett` (8: 4 em 3/4, 4 em 6/8) e 4 hinos/louvores que o dono declarou em 2026-11-22 (`Me Derramar` e `Desde os confins da terra` em 6/8; `Crer e observar` e `Noite feliz` em 3/4). Mais 4 hinos que o dono **declarou com certeza em 2026-12-19**: `Firmeza`, `Sossegai`, `Morri na cruz por ti` e `Em Fervente Oração`, **todos em 3/4** (a web não achava o compasso deles). São **25** com gabarito.
- **Sem gabarito (4):** `Teu Povo`, `Ele Vem Pra Te Salvar` e `Ele Vem` (a web não resolveu) e `Ele é Exaltado`, em que só a pesquisa aponta 6/8 (PraiseCharts), sem confirmação do dono.
- **Pesquisa na web** (busca padrão; fontes de partitura/enciclopédia contam mais que site de cifra): confirmou `Mull of Kintyre` (3/4, Musicnotes), `We Are The Champions` (6/8 na maioria; bateria em 12/8), `Say Something` (12/8, Musicnotes; um arranjo diz 3/4), `He Is Exalted` (6/8, PraiseCharts) e **contrariou** o rótulo de `Delilah` (6/8, Wikipedia e Hooktheory, não 3/4). **Sem resposta** para `Binky`, `Since I've Been Loving You` (só um site diz 4/4, de transcrição de usuário) e para todos os hinos: a web trouxe número e melodia (Firmeza = THE SOLID ROCK; Morri na cruz = KENOSIS; Sossegai = nº 328; Em Fervente Oração = Harpa 577), **nunca o compasso**.

## Tabela

| música | gabarito | fonte do gabarito | leitura do motor (nome · dúvida declarada) | grade | parecer |
|---|---|---|---|---|---|
| Jimi Hendrix Manic Depression | 3/4 | lista do dono | 3/4 (ambíguo) | 6 | Acerta o nome; declara a dúvida 3 × 6. |
| John Coltrane My Favorite Things | 3/4 | lista do dono | 3/4 (ambíguo) | 6 | Acerta o nome, com margem 0,000 (sem folga). |
| Miles Davis Someday My Prince Will Come | 3/4 | lista do dono | 3/4 (ambíguo) | 3 | Acerta o nome. |
| The Animals House of the Rising Sun | 6/8 | lista do dono | 2 bat. sem nome (ambíguo) | 6 | 2 batidas = a pulsação pontuada do 6/8; o nome não sai. A grade lê 6. |
| Metallica Nothing Else Matters | 6/8 | lista do dono | 6/8 (ambíguo) | 3 | Único 6/8 lido com nome e margem (0,21). |
| Led Zeppelin Since I've Been Loving You | 6/8 | lista do dono; web sem resposta (um site diz 4/4) | 3/4 (ambíguo) | 3 | Família certa (3/4 e 6/8 oferecidos); nome 3/4 é a leitura nominal, não a sensação. |
| AC DC Back in Black | 4/4 | lista do dono | 4/4 | 4 | Acerta. |
| Michael Jackson Billie Jean | 4/4 | lista do dono | 2/4 (ambíguo) | 4 | Lê 2/4 (oitava do tempo), declarado ambíguo; a grade lê 4. |
| Queen Another One Bites the Dust | 4/4 | lista do dono | 2/4 (ambíguo) | 4 | Idem: 2/4 ambíguo; a grade lê 4. |
| Wings Mull of Kintyre | 3/4 | lista do dono + Musicnotes 3/4 | 3/4 · 6/8? | 6 | Família certa, nome pendente (3/4 · 6/8?). |
| Queen We Are The Champions | 6/8 | lista do dono + maioria das fontes (Musicnotes 6/8; bateria em 12/8) | 2 bat. sem nome | 4 | Lê 2 batidas com margem 0,07 sem declarar dúvida; a grade lê 4/4. Errado. |
| My Favorite Things Sound of Music Julie Andrews | 3/4 | lista do dono | 3/4 · 6/8? | 6 | Família certa, nome pendente. |
| Tom Jones Delilah | 6/8 | **rótulo do dono era 3/4; Wikipedia e Hooktheory dizem 6/8** | 4/4 | 3 | Lê 4/4: errado nos dois rótulos; a grade lê 3. |
| Alicia Keys Fallin | 6/8 | lista do dono | 2 bat. sem nome | 6 | Lê 2 batidas com margem 0,24 (pulsação pontuada), sem nome; a grade lê 6. |
| A Great Big World Say Something Christina Aguilera | 6/8 | lista do dono; Musicnotes 12/8 (um arranjo diz 3/4) | 3/4 (ambíguo) | 6 | Família certa; 6/8 e 12/8 são a mesma sensação. |
| Bob Dylan The Times They Are a-Changin | 3/4 | lista do dono | 3/4 (ambíguo) | 6 | Acerta o nome. |
| Snarky Puppy Binky | 3/4 | lista do dono; web sem resposta | 4/4 | 4 | Lê 4/4. Gabarito não confirmado: não dá para chamar de erro. |
| Me Derramar | 6/8 | declarado pelo dono (2026-11-22) | 3/4 (ambíguo) | 3 | Família certa (3/4 · 6/8?). |
| Em Fervente Oração | 3/4 | **declarado pelo dono (2026-12-19), com certeza** | 4 bat. sem nome | 6 | Lê 4 batidas sem nome: errado (binário). A grade lê 6: família certa. |
| Firmeza | 3/4 | **declarado pelo dono (2026-12-19), com certeza** | 3/4 (ambíguo) | 6 | Acerta o nome, declarando a dúvida. |
| Teu Povo | ? | sem gabarito; web sem resposta | 2/4 (ambíguo) | 4 | Lê 2/4 ambíguo; a grade lê 4. |
| Ele Vem Pra Te Salvar | ? | sem gabarito; web sem resposta | 4/4 | 4 | Lê 4/4 a 82 bpm. |
| Sossegai | 3/4 | **declarado pelo dono (2026-12-19), com certeza** | 4/4 | 6 | Lê 4/4: errado, e **sem declarar dúvida**. A grade lê 6: família certa. |
| Morri na cruz por ti | 3/4 | **declarado pelo dono (2026-12-19), com certeza** | 3/4 (ambíguo) | 6 | Acerta o nome, mas com margem −0,29 (a pior do conjunto): acerto frágil. |
| Ele é Exaltado | 6/8 | **PraiseCharts: 6/8 (He Is Exalted)**; a gravação é um pot-pourri | 4/4 | 3 | Lê 4/4: o erro de sempre (6/8 como 4/4). |
| Desde os confins da terra | 6/8 | declarado pelo dono (2026-11-22) | 3/4 · 6/8? | 4 | Cartão: família certa. Grade lê 4: errado. |
| Ele Vem | ? | sem gabarito; web sem resposta | 3/4 · 6/8? | 4 | Família ternária oferecida; a grade lê 4. |
| Crer e observar | 3/4 | declarado pelo dono (2026-11-22) | 3/4 (ambíguo) | 3 | Acerta o nome. |
| Noite feliz | 3/4 | declarado pelo dono (2026-11-22) | 3/4 · 6/8? | 3 | Família certa, margem 0,096. |

"grade" = `grade_ritmica.batidas_por_compasso` (3 e 6 são ternários; 2 e 4, binários). "Ambíguo" = o motor declarou `nivel_ambiguo`.

## Números

| medida | cartão (leitura do `compasso`) | `GradeRitmica` |
|---|---|---|
| família certa (binário × ternário), 25 com gabarito | **18/25** | **22/25** |
| nome exato (`3/4`, `4/4`, `6/8`) | **9/25** (8 em 3/4 ou 4/4 e 1 em 6/8) | não dá nome |
| *(antes dos 4 hinos: 21 músicas)* | *16/21* | *18/21* |
| Harmonix (26, pop): nº de batidas exato | 15/26 | 24/26 |

## Pareceres

1. **O motor sabe se é ternário; não sabe o nome.** Em 13 das 21 que já estavam medidas ele oferece "3/4 · 6/8" (várias já com o nome 3/4 e a dúvida declarada) e o músico decide: é o desenho certo. Só o `Nothing Else Matters` sai com `6/8` e margem.
2. **Três padrões de erro, sempre os mesmos.** (a) **6/8 contado em 2** (`House of the Rising Sun`, `We Are The Champions`, `Fallin'`): a pulsação pontuada está certa, o nome não sai; (b) **6/8 lido como 4/4** (`Ele é Exaltado`, `Delilah`): o 6/8 vira quaternário; (c) **4/4 lido como 2/4** (`Billie Jean`, `Another One Bites the Dust`, e 7 das 26 do Harmonix): erro de oitava do tempo, **sempre declarado ambíguo** pelo motor.
3. **A grade erra menos que o cartão, mas não é melhor em tudo.** Trocando o cartão pela grade: ganha `House of the Rising Sun`, `Delilah`, `Fallin'`, `Sossegai` e `Em Fervente Oração` (ternários que o cartão lia binário); **perde** `Desde os confins da terra` (cartão ternário, grade 4). Saldo **+4 nas 25** (22 × 18) e +9 batidas exatas no Harmonix. **Os 4 hinos de 3/4 reforçaram a grade**: o cartão lê dois deles como binário (`Sossegai` em 4/4 sem dúvida declarada), a grade lê 6 nos quatro. Ainda assim **não é motivo para trocar sem A/B**: 25 músicas é pouco, a perda existe e a grade não dá nome. Decisão de motor.
4. **O gabarito também tem erro e lacuna.** `Delilah` está rotulada 3/4 e as fontes dizem 6/8 (**corrigir o rótulo**). `Binky` e `Since I've Been Loving You` não têm confirmação externa: **não contam como acerto nem como erro** até alguém ouvir ou achar a partitura. O `Since I've Been Loving You` é um blues lento que muita gente conta em 12/8; o rótulo 6/8 e a leitura "3/4 · 6/8?" convivem.
5. **Quatro hinos foram resolvidos pelo dono; três seguem sem gabarito.** A web nunca achou o compasso de hino (só número e melodia); quem resolveu foi o dono, com certeza: `Firmeza`, `Sossegai`, `Morri na cruz por ti` e `Em Fervente Oração` são 3/4. Faltam `Teu Povo`, `Ele Vem` e `Ele Vem Pra Te Salvar` (partitura ou o dono ouvindo), e `Ele é Exaltado` só tem a pesquisa (6/8). O motor sobre esses quatro **não pode ser chamado de erro** hoje.
6. **O que vale fazer a seguir, em ordem:** (i) o dono adjudica as que faltam (`Teu Povo`, `Ele Vem`, `Ele Vem Pra Te Salvar`, e confirma `Ele é Exaltado`); (ii) com elas, o conjunto passa de 25 para 29 e a comparação cartão × grade fica menos frágil; (iii) só então rodar o A/B de usar a grade para desempatar 2 × 4 (e, no 6/8 contado em 2, propor o nome) no golden do Harmonix **e** neste conjunto, com a regra de **não perder nenhuma das que hoje acertam** (as 9 de nome exato e o `Desde os confins`).

## Limites

- 25 músicas é amostra pequena; o Harmonix é quase todo 4/4 (22 de 26). Conjunto desequilibrado não prova nada sozinho (lição de 2026-11-24).
- A busca na web não é uma fonte de gabarito: serve para contrariar um rótulo, não para criar um. Nenhum hino foi resolvido.
- Os áudios são gravações de YouTube/clipes, não as partituras: um arranjo pode mudar o compasso da obra.
- Medição do motor de uma execução; o motor é determinístico, mas o resultado vale só para esta versão.
