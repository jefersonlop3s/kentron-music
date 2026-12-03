# Redemption em Dm: o modo menor natural e o limite do "tríade I/IV/V" (2026-12-03)

**Data:** 2026-12-03
**Origem:** o dono mandou a cifra e pediu o debate: por que `Dm` e por que é
ambíguo.
**Status:** análise; a cifra é a fonte.

---

## A cifra, em graus de D menor natural

| acorde | grau em Dm | função |
|---|---|---|
| Dm | **i** | tônica (pedal: 8×, 4×) |
| F | **III** | relativo maior |
| G | **IV** | subdominante **maior** (não `iv`) |
| Bb | **VI** | empréstimo do modo — aqui é **diatônico** |
| C | **VII** | subtônica (sem sensível) |

**Todos os acordes são diatônicos a D menor natural (eólio).** Não há `C#` em
lugar nenhum: **não existe dominante** (`A7`), nem sensível. O único `A` é o
trecho instrumental — `A 4× → Dm 4×` — a **única** cadência `V→i` da música.

E a tônica não é afirmada por cadência: é afirmada por **pedal e retorno** —
`Dm 8×` na intro, `Dm 4×` entre as seções, e o refrão termina em `Dm`
("Beyond redemption"). É a definição de harmonia **modal**, não funcional.

## Por que o `G` engana

O refrão **abre no `G`** e a palavra "Redemption" cai no `G`. Ele é o **IV** —
o acorde mais "brilhante" da música —, mas **nunca cadencia**: não há `G → C`,
nem `G → Dm` como chegada. Quem pesa primeira posição ou frequência escolhe
`G`; quem pesa **chegada** escolhe `Dm`.

## Por que o ciclo (I/IV/V) falhou aqui

A tríade do método para menor é `i`, `iv`, `V` — a tríade da **menor harmônica**.
Esta música **não tem** `iv` (`Gm`) nem `V` (`A`): tem `IV` (`G` maior) e `VII`
(`C`). O ciclo deu a `Gm`/`A` um crédito que o material não tem, e `Dm` ficou
com **1 de 3**.

**Medido:** trocando a tríade do menor pelo **conjunto eólio** (`i, III, IV, VI,
VII`), o `Redemption` vira **Dm (0,54)** — mas o método **quebra as maiores**:
`Faz Chover` → `Bm` (0,55), `Agnus` → `Am` (0,73). Porque o eólio da relativa
menor é **o mesmo conjunto** da maior.

**Cobertura × ênfase da tônica** (7 graus × tempo do acorde da tônica) dá
**6/9 exatos (0,811)** — não supera a cadência (0,833), e erra o `Faz Chover`
para `A`.

## O limite real: o dado de acorde

O `Faz Chover` erra para `A` **em qualquer método que use os nossos acordes** —
porque os acordes detectados são `A`-pesados. A cifra verdadeira é `Bm–G–D–A`;
o detector não erra a tônica, erra o **peso** dos acordes. Nenhum método de tom
conserta isso: **o teto é o dado de acorde**.

## O que a cifra ensina ao motor

1. **Modo menor não é "i, iv, V".** O menor natural (eólio) é `i, III, IV, VI,
   VII`; o `iv` e o `V` são da menor **harmônica**. O candidato tem de incluir
   os dois — e o custo do eólio é que ele **coincide com a relativa maior**.
2. **A tônica modal se prova por pedal/retorno**, não por cadência. O tempo do
   acorde da tônica (o pedal) é o sinal — e é o que o `Redemption` tem de sobra.
3. **A relativa maior/minor é ambígua por construção** quando o conjunto é o
   mesmo: só a **ênfase** (pedal, primeira, última) ou a **chegada** decide. É o
   caso do `Redemption` (Dm × F) e do `When She Dances` (C × Am) — o dono aceita
   os dois, e o app deve mostrar os dois.
4. **O `G` como IV** é o caso que a ADR-0030 já previu: acorde diatônico que
   "brilha" mais que a tônica, mas não é centro. O relatório tem de dizer
   **`IV`**, não "outro tom".

## As duas janelas de quinta — e o teste com a cifra verdadeira (2026-12-03)

O dono apontou o mecanismo: lendo os acordes **individualmente**, aparecem **dois
ciclos de `I/IV/V`** que enganam — `F, C, G` → **C**; `Bb, F, C` → **F**. Nenhum
é a tônica. E completou: *"a menor natural se resolve com o seu sexto e sétimo
grau, antes de chegar na tônica menor"* — `Bb, C, Dm` = **`VI–VII–i`**.

**Medido nos acordes detectados** (Redemption): o ciclo devolve `G 0,41`,
`D 0,40`, `Dm 0,36`, `Am 0,33`, `Gm 0,32` — a tônica é a **terceira**, e as duas
janelas estão na lista. A causa está na extração:

| detectado | tempo | a cifra diz |
|---|---|---|
| **D `5`** (potência) | **46,9%** | Dm |
| C `5` | 6,5% | C |
| **B `5`** + **A# `5`** | 3,8% + 3,6% | **Bb** (o mesmo acorde, partido em dois nomes) |
| Dm `sus` / Dm `min` | 6,2% + 3,8% | Dm |

**46,9% do tempo é `D5`** — sem terça. O `Dm` da cifra nunca aparece como menor,
e o `Bb` aparece como `B` (um semitom acima) **e** como `A#` (enarmonia). É a
mesma parede da terça, agora medida num caso real.

**E o teste decisivo:** alimentando o motor com a **cifra verdadeira** (um
compasso por acorde, na forma real):

| método | resultado |
|---|---|
| **Ciclo** | **Dm 0,71** (Am 0,67 — estreito) |
| **Cadência** | **Dm 1,25** (segundo colocado 0,00) |

**Com o dado certo, os dois acertam** — e a cadência acerta com margem enorme, a
partir do `Bb–C–Dm`. O método não é o problema; **o dado de acorde é o teto**.

## O que isso pede (ordem de conserto)

1. **A terça do acorde** — `D5` tem de virar `Dm` quando qualquer camada canta o
   `F` (voz, contracanto, dedilhado). Sem isso, 47% desta música é ambíguo.
2. **A enarmonia pelo tom** — `B` e `A#` são o **mesmo** `Bb`; o nome tem de sair
   do grau (ADR-0030), não da convenção do detector.
3. **A cadência modal `VI–VII–i`** entra no catálogo — mas só dispara depois de
   1 e 2, porque hoje a sequência chega como `B5 → C5 → D5`.
4. **O ciclo tem um defeito próprio**, visível até com a cifra certa: `Am` fica
   em 0,67 porque o `Dm` é o **`iv` de Am**. A tríade do menor dá crédito ao `iv`
   de outro tom. O desempate tem de ser a chegada/pedal, não a presença bruta.
