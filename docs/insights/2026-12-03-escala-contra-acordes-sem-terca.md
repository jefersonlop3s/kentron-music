# Escala contra acordes sem terça: o `Mountain Climbing` (2026-12-03)

**Data:** 2026-12-03
**Origem:** pedido do dono — confrontar a escala de **G menor melódica** com os
acordes do `Mountain Climbing`, onde as quintas (drop D) não definem acorde.
**Script:** `tools/bench/escala_contra_acordes.py`.

---

## O método

Cada acorde vira **as notas que ele realmente toca** (a terça/sétima/nona só
entram se o acorde as tiver; `5` = raiz + quinta). Mede-se a **cobertura** de
cada escala de G: a fração do tempo de acorde cujas notas cabem na escala, e os
acordes que ficam **fora** (com a nota que falta).

## O resultado (101 acordes, 6 min)

| escala de G | cobertura | acordes fora (amostra) |
|---|---|---|
| **dórico** | **82,6%** | `Dmaj7` (F#/C#), `A` (C#), `G7` (B) |
| maior | 78,9% | `Dmaj7` (C#), `A` (C#), `F5` (F) |
| mixolídio | 78,5% | `Dmaj7` (F#/C#), `A` (C#), `D` (F#) |
| **menor melódica** | **77,5%** | `Dmaj7` (C#), `A` (C#), `F5` (F) |
| menor natural | 74,0% | `C` (E), `Dmaj7` (F#/C#), `A` (C#/E), `Am` (E) |
| menor harmônica | 68,9% | `C` (E), `Dmaj7` (C#), `A` (C#/E) |
| frígio | 36,2% | `C` (E), `D5` (A), … |

## O que isso diz

1. **A melódica explica o que a natural não explica**: o `E` natural (do `Em7` e
   do `C`) e o `F#` (do `Dmaj7`). Cobre **77,5%**.
2. **Mas o `F5` (o `F` natural) e o `A` (o `C#`) ficam fora** dela. O `F`
   natural é o `VII` mixolídio; o `C#` do `A` maior é uma **dominante
   secundária** (`V/V`) — fora de qualquer escala de G.
3. **O dórico é o que mais cobre (82,6%)** — porque tem `E` **e** `F` naturais.
   A natural cobre menos (74%) porque o `E` do `Em7`/`C` não está nela (ela tem
   `Eb`, do `Cm7`).
4. **O material mistura `E`/`Eb` e `F`/`F#`.** Nenhuma escala única cobre tudo —
   é mistura modal + dominante secundária, não uma escala.

## A consequência de desenho

A pergunta *"qual escala?"* não tem uma resposta única neste material — e a
saída certa não é escolher: é publicar a **cobertura** e os **acordes fora**.
Assim o músico vê que o `Cm7` (`Eb`) e o `Em7` (`E`) convivem, e que o `A`
(`C#`) é a dominante secundária que puxa para D.

E o ponto do dono fica medido: **acorde de quinta dá duas notas (raiz + quinta),
que quase toda escala cobre**; a discriminação vem dos acordes que têm terça,
sétima ou nona. Por isso a escala é hipótese a confrontar, nunca decreto.

## A menor harmônica: a escala do `V`, não a da peça (2026-12-03)

Confrontada a **menor harmônica** com os mesmos acordes:

| obra | natural | **harmônica** | melódica | dórico |
|---|---|---|---|---|
| Mountain (G) | 74,0% | **68,9%** | 77,5% | 82,6% |
| Redemption (D) | 82,4% | **67,2%** | 71,7% | 86,8% |

**A harmônica é a que menos cobre** — e, ao mesmo tempo, é a que **explica o
dominante**. No campo harmônico de G menor harmônica, os acordes do *Mountain*:

| acorde detectado | tempo | no campo harmônico |
|---|---|---|
| **`D`** | **45,6%** | **`V`** ✓ (o dominante com a sensível `F#`) |
| `G` | 21,0% | `i` — mas o detectado é `G5` (potência), não `Gm` |
| `C` | 11,7% | não: o `iv` é `Cm`, e o detectado é `C` maior |
| `A` | 10,2% | não: o `ii°` é `Adim`, e o detectado é `A` maior |
| `Bb` | 7,2% | não: o `III+` é `Bb` **aumentado**, e o detectado é potência |
| `F` | 2,2% | fora — é o `VII` da **natural** |
| `E` | 1,4% | fora — é o `6` do **dórico** |

A mesma leitura no *Redemption* (D menor): a harmônica explica o **`A` maior**
(o `V`, com o `C#`), e não o `F` nem o `C` (naturais) nem o `G` maior (dórico).

**Conclusão:** neste repertório o "menor" é **mistura das três**:

- **natural** dá o `bVII` (`C`) e o `bIII` (`Bb`/`F`);
- **harmônica** dá o **`V` maior** com a sensível (`D` no Mountain, `A` no Redemption);
- **dórico** dá o **`IV` maior** (`G`) e o `6` natural (`B`).

A harmônica sozinha não é a escala da peça — é a escala **do dominante**. Quem
publica uma escala só está escolhendo qual das três vai mentir.
