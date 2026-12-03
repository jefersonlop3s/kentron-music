# O ciclo de quintas como segundo estimador de tom — exercitado no repertório

**Data:** 2026-12-02
**Origem:** o dono formulou o método — encontrado um acorde maior, ele pode ser
`I`, `IV` ou `V`; o **centro da janela** de três acordes é a tônica (em D: `G`,
`D`, `A`; em G: `C`, `G`, `D`; em A: `D`, `A`, `E`).
**Status:** medição; insumo do item 1 da [ADR-0030](../adr/0030-nomenclatura-de-acorde-por-tonalidade.md).

---

## O método, formalizado

**É presença, não ordem.** O método não olha a sequência acorde a acorde: ele
responde *"quais graus esta música usa, e por quanto tempo cada um"*. Em `C`, a
música está carregada de `I`, `IV` e `V` — `C`, `F`, `G` — em qualquer ordem; o
**centro do ciclo** (o `I`) é a tônica. A ordem importa para a **cadência**
(seção seguinte), não para a armadura. *Correção do dono, 2026-12-02: a leitura
"o I no meio da progressão" é errada; o que decide é qual acorde é o `I`.*

Para um acorde maior observado `X`, os três centros possíveis são `X` (I),
`X+7` (IV de X) e `X+5` (V de X). Generalizando para a harmonia inteira: cada
candidato a tom `K` recebe peso dos graus diatônicos, com o **centro** pesando
mais — `I` 3,0 · `V` 2,0 · `IV` 1,8 · `vi` 1,0 · `ii` 0,8 · `iii` 0,5 · `vii°`
0,4; para menor, `i` 3,0 · `V` 2,2 · `iv`/`VI`/`VII` 1,2 · `III` 1,0. O vencedor
é o tom; a distância para o segundo é a **margem**.

**Detalhe que a primeira rodada mostrou:** os acordes de **potência** (`5`, sem
terça) não podem votar no **modo** — só na raiz. Antes de corrigir isso, eles
puxavam o resultado para maior e a concordância de modo caía; com peso 0,35 e
sem voto de modo, subiu para 81%.

## O resultado (31 faixas: 27 do acervo de blues + 4 da biblioteca)

| faixa | motor | ciclo | tônica | modo | margem |
|---|---|---|---|---|---|
| JB 02 joe bonamassa drive official music video | E | Em | sim | **não** | 0.03 |
| JB 04 joe bonamassa drive live at carnegie hal | Em | Em | sim | sim | 0.03 |
| JB 05 joe bonamassa official get back my tomor | Em | Em | sim | sim | 0.14 |
| JB 06 joe bonamassa official just cos you can  | Bm | Bm | sim | sim | 0.17 |
| JB 07 joe bonamassa official the great flood l | Gm | Gm | sim | sim | 0.25 |
| JB 08 joe bonamassa official still water live  | G | G | sim | sim | 0.04 |
| JB 09 joe bonamassa official song of yesterday | Am | Am | sim | sim | 0.10 |
| JB 10 joe bonamassa when she dances lyrics mp3 | C | Am | **não** | **não** | 0.05 |
| JB 11 joe bonamassa official breaking up someb | Gm | Gm | sim | sim | 0.14 |
| JB 12 joe bonamassa official stop live from th | Bm | Bm | sim | sim | 0.18 |
| JB 13 joe bonamassa official the thrill is gon | Bm | Bm | sim | sim | 0.23 |
| JB 14 snowy white riding the blues mp3 | Em | Em | sim | sim | 0.34 |
| JB 15 joe bonamassa different shades of blue o | Am | Am | sim | sim | 0.25 |
| JB 16 beth joe i d rather go blind live in ams | A | A | sim | sim | 0.10 |
| JB 17 beth joe i love you more than you ll eve | Gm | Cm | **não** | **não** | 0.07 |
| JB 19 joe bonamassa official the ghost of maco | Gbm | F#m | sim | sim | 0.12 |
| JB 20 joe bonamassa official midnight blues be | Cm | Cm | sim | sim | 0.23 |
| JB 21 joe bonamassa driving towards the daylig | Ab | G# | sim | sim | 0.07 |
| JB 22 joe bonamassa dust bowl mp3 | Abm | G#m | sim | sim | 0.12 |
| JB 23 joe bonamassa quarryman s lament wmv mp3 | Gm | Gm | sim | sim | 0.18 |
| JB 24 joe bonamassa redemption official music  | D | Dm | sim | **não** | 0.03 |
| JB 25 joe bonamassa prisoner lyrics mp3 | Em | Em | sim | sim | 0.19 |
| JB 26 joe bonamassa miss you hate you official | G | G | sim | sim | 0.14 |
| JB 27 joe bonamassa official i ll play the blu | Gm | Gm | sim | sim | 0.20 |
| JB 28 joe bonamassa happier times live from th | Cm | Cm | sim | sim | 0.02 |
| JB 29 joe bonamassa mountain climbing official | D | D | sim | sim | 0.10 |
| JB 30 beth joe close to my fire live from amst | Dm | Gm | **não** | **não** | 0.12 |
| BIB agnus-dei-david-quinlan-dvd-no-infinito-de | C | C | sim | sim | 0.26 |
| BIB fernandinho-faz-chover-cd-uma-nova-histori | A | D | **não** | **não** | 0.15 |
| BIB rendido-estou-cd-extraordinario-amor-de-de | D | D | sim | sim | 0.09 |
| BIB tudo-e-teu-cd-caminho-de-milagres-aline-ba | G | G | sim | sim | 0.25 |


**Tônica igual ao Krumhansl: 27/31 = 87%. Tônica + modo: 25/31 = 81%.**

## Como ler as discordâncias

| faixa | motor | ciclo | o que é |
|---|---|---|---|
| Drive | E | Em | mesmo centro, **modo** |
| Redemption | D | Dm | mesmo centro, **modo** |
| When She Dances | C | Am | **relativa** (Am × C) |
| I Love You More… | Gm | Cm | tônica a uma quarta |
| Close to My Fire | Dm | Gm | tônica a uma quarta |
| Faz Chover | A | D | tônica a uma quarta |

- **Modo** (2): o motor e o ciclo concordam na tônica e divergem no modo — é a
  fragilidade da **terça** que já conhecemos dos acordes (`5` sem terça).
- **Relativa** (1): `Am` × `C` é a ambiguidade clássica; só a **cadência** (ou o
  ouvido) decide.
- **Quarta** (3): `A` × `D`, `Gm` × `Cm`, `Dm` × `Gm` — a diferença entre `I` e
  `V`; é onde o ciclo e o Krumhansl mais divergem, e todas têm margem baixa
  (0,05–0,15).

**As margens confirmam o desenho:** as discordâncias se concentram nas margens
baixas (0,03–0,15) — o mesmo sinal que a ADR-0030 manda publicar.

## O que isso significa para o motor

1. **Dois estimadores independentes** — croma (Krumhansl) e acordes (ciclo) erram
   por motivos diferentes. **Concordância é confiança**; discordância é
   **bandeira** (`R07`), não escolha silenciosa.
2. **O ciclo não substitui o croma — soma.** Ele herda o erro dos acordes (e o
   nosso detector de acordes ainda erra a terça); o croma não depende deles.
3. **O modo depende da terça**: enquanto o detector abster a terça (`5`), o modo
   do tom fica fraco. A correção da terça é pré-requisito do modo.
4. **A margem é o produto**, não o nome: `Faz Chover` sai `A` (motor) × `D`
   (ciclo) com margem 0,15 — o app deve mostrar **incerto** e as duas leituras.

## Existe outro método além do ciclo?

Sim, quatro famílias, e nenhuma é "a certa":

1. **Perfil de croma** (Krumhansl–Schmuckler) — o que usamos; independe dos
   acordes, sofre com croma sujo (mix denso).
2. **Baseado em acordes** (o ciclo do dono) — interpretável, mas **herda o erro
   dos acordes**.
3. **Bayesiano / HMM sobre tons** (Temperley; Sapp) — modela **modulação** e
   suaviza no tempo; é o próximo passo natural depois do segundo estimador.
4. **Aprendizado profundo** (CNN sobre croma/espectrograma) — o estado da arte em
   benchmarks, mas exige conjunto rotulado para não ser opinião.

O desenho que a ADR já aponta — **publicar a margem** — é o que permite combinar
1 e 2 sem escolher: concordam, sobe a confiança; discordam, o app mostra as duas.

## Limites

- **Sem gabarito anotado**, "concordância" não é "acerto": as duas podem estar
  erradas juntas (raro, mas possível).
- O ciclo usa os acordes **do motor**, com a confiança deles; acorde errado vira
  tom errado.
- 4 das 31 são da biblioteca e 27 do acervo de blues — não é amostra
  balanceada por estilo.

## O combinado 1 + 3 + 5, medido (2026-12-02)

O dono indicou rodar **encaixe diatônico (1)**, **dominante/cadência (3)** e
**Krumhansl (5)**, relatando a margem e marcando ambíguo quando ela for pequena.
Primeira implementação, nas 31 faixas:

| medição | resultado |
|---|---|
| sobreviventes do encaixe diatônico | quase sempre **par ou trio** (`Em/G`, `C/Am`, `D/Bm`) — a armadura não separa relativa |
| faixas com **ao menos uma cadência** `V→I/i` nos acordes detectados | **17/31** — **45% não têm nenhuma** |
| faixas que a eliminação estrita deixou **ambíguas** | **18/31** |
| **tempo de acorde sem terça** (`5` e `sus`) | **51,1%** |

**A leitura:** o método está certo; o **dado** não sustenta o modo. Metade do
tempo harmônico não tem terça — e sem terça não há como separar maior de relativa
menor (1), nem reconhecer o `V7` que resolve (3). Não é falha do encaixe
diatônico: é a mesma lacuna do acorde, que já apareceu na cifra.

**Duas correções que a medição impõe:**

1. **Encaixe estrito é frágil.** "Todos os acordes diatônicos" elimina o tom
   certo quando há `bVII` ou dominante secundária — o caso que o próprio dono
   citou (o `A` maior em G). O uso correto é o item 6: **o tom que deixa menos
   acordes fora** (score suave), usando o estrito só como eliminação.
2. **A margem precisa do modo.** Com `5`/`sus` pesando como maior, o resultado
   puxa para maior; sem terça, a resposta honesta é **ambíguo**, não "maior por
   eliminação".

**Caso para o ouvido:** *Faz Chover* — motor `A` (margem 0,15), ciclo `D`,
encaixe diatônico `D/Bm`. **Dois estimadores independentes apontam `D`**; o
Krumhansl está sozinho em `A`. É o primeiro caso real em que a combinação
discorda do motor.

## *Faz Chover* é em `D` — confirmado pelo dono (2026-12-02)

Verdade: intro `Bm – G – D – A` (2×), com um `G9` antes da voz; a voz entra em
`D` ("Assim como a corça…"). **O motor diz `A` (margem 0,15)** — está errado.

Na leitura certa (`D`), a intro é **`vi – IV – I – V`** — a progressão mais comum
do repertório. Na leitura do motor (`A`), ela seria `ii – bVII – IV – I`: o `G`
vira **empréstimo** e o `A` fica como tônica. O croma sozinho não distingue as
duas; o **encaixe diatônico e o ciclo** distinguem — e os dois dizem `D`.

**É a primeira evidência real de que o segundo estimador corrige o primeiro.**

## A terça que o material não tem (medido, 2026-12-02)

O dono apontou o caminho: acorde sem terça não decide sozinho — olhar a **linha
melódica** contra ele. O motor **já faz isso** (`chords::com_a_melodia`, limiar de
20% dos quadros com F0, calibrado em *Me Derramar*). Medido nas 31 faixas:

| | |
|---|---|
| tempo de acorde sem terça (`5`/`sus`) | **51,1%** |
| desses, com **melodia presente** (≥3 quadros com F0) | **100%** |
| desses, com a terça na melodia **≥20%** (maior **ou** menor) | **~1%** (26 de 2.404 trechos) |
| sem terça nenhuma na melodia | **99%** |

**A melodia não falta — ela não canta a terça.** Em blues/rock de guitarra
distorcida, o acorde de potência é a escrita (a terça embola), e a linha evita a
terça ou usa a *blue note* (menor sobre maior). Não é falha do limiar nem do
detector: **a terça não está no material** para ser encontrada.

**Consequência de desenho:** o terceiro local **não é** a solução para o modo
neste repertório. O `5` está certo e deve continuar `5` (fail-loud: não inventar
terça). O modo do tom tem de sair da **evidência de nível de peça** — encaixe
diatônico, cadência e croma — e, quando ela não bastar, o tom sai **ambíguo**.
O caminho da melodia continua valendo para material onde ela canta a terça
(gospel/pop), não como remédio universal.

## Cadências como padrões de graus, por seção (material do dono, em construção)

O dono está montando um material de **cadências como padrões de graus** —
`IV–VI–V` (`C–F–Am–G`), `VI–IV–I–G` (`Am–F–C–G`) — comparadas **por trecho**
(verso, refrão, coro). A hipótese: o padrão cadencial da seção entrega a tônica,
e se repete em muitas obras de pop.

**O que o motor já tem:** `sections` no relatório e os acordes com tempo.
**O que limita:** **45% das 31 faixas não têm nenhuma cadência `V→I`** nos
acordes detectados — a transição de acorde é o gargalo (a mesma terça ausente).
Comparar cadência antes de melhorar a transição mede o erro do detector, não a
cadência. **Aguardo o material** para testar contra as seções reais.
