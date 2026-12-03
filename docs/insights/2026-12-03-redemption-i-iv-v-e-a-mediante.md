# `Redemption`: o I/IV/V existe — e não é ele que decide o modo (2026-12-03)

**Data:** 2026-12-03
**Origem:** pergunta do dono: *"dizer que é D precisaria afirmar o I, IV, V. A
música tem isso?"*
**Status:** medição; regra proposta.

---

## A resposta: tem — e é por isso que o "D" parece certo

No *Redemption*, medido nos acordes detectados (% do tempo):

| grau em D | acorde | tempo |
|---|---|---|
| **I** | D (D5/Dm) | **4%** |
| **IV** | G | **8%** |
| **V** | A | **2%** |
| III | F | **7%** |
| iii | F#m | **0%** |

**O `I/IV/V` existe: `D`, `G`, `A`.** É exatamente por isso que o motor diz `D` —
o centro está lá. O que o `I/IV/V` **não** diz é o **modo**: `D` maior e `D` menor
(dórico) têm **os mesmos** `I`, `IV` e `V`, porque o `IV` é `G` maior nos dois.

**A peça que separa é a III:**

- `D` **menor** → `III` = **`F` maior** (a terça menor sobre D) — **presente: 7%**;
- `D` **maior** → `iii` = **`F#m`** — **ausente: 0%**.

Logo: **`Dm`**. O `Bb` (o `VI`, 7,4% no total) reforça o eólio; o `B` natural (o
`6`, ~7%) é a mistura dórica. A música é **D menor com a sexta misturada**, não
`D` maior.

## A regra, medida nas 9 obras

| obra | verdade | III (menor) | iii (maior) | quem ganha |
|---|---|---|---|---|
| Redemption | Dm | **7%** | 0% | **menor** ✓ |
| I Love You More | Cm | **6%** | 0% | **menor** ✓ |
| Close To My Fire | Gm | **2%** | 0% | menor (fraco) ✓ |
| Mountain Climbing | Gm | **2%** | 0% | menor (fraco) ✓ |
| Rendido Estou | D | 0% | **3%** | **maior** ✓ |
| Still Water | G | 0% | **8%** | **maior** ✓ |
| Agnus Dei | C | 0% | 0% | silêncio |
| Faz Chover | D | 0% | 0% | silêncio |
| When She Dances | C | 0% | 0% | silêncio |

**A III dispara em 6 de 9 e acerta em todas as 6**; fica silenciosa onde o acorde
de mediante não aparece (3). É um **desempate de modo**, não um estimador de
tônica.

## O que isso muda

1. **O `I/IV/V` não decide major × minor** quando o `IV` é maior (dórico). O teste
   tem de incluir a **mediante**: `iii` (menor) → maior; `III` (maior) → menor.
2. **É barato**: é a mesma varredura de presença, um grau a mais, com a qualidade
   esperada invertida.
3. **Silêncio é resposta**: sem `III`/`iii`, o modo continua vindo dos outros
   sinais — e o app mostra a ambiguidade (`D` × `Dm`), como a margem 0 já indica.

## Implementado (2026-12-03): a mediante no núcleo — e o `Redemption` fecha

**No `ciclo::estimar`:**
- A tríade passou a pesar o **centro** (`I` 3,0 · `V` 2,0 · `IV` 1,8): é o que faz
  o pedal (`D5`, 47%) vencer o `V` — antes o `C5` desempatava para `G`.
- A **mediante** decide o modo: `III` maior → menor; `iii` menor → maior. O campo
  `mediante: Option<bool>` publica se ela falou (e o quê).
- A **margem** agora é contra **outra tônica** — a ambiguidade que interessa ao
  app, não a briga entre maior e menor do mesmo centro.
- Potência/`sus` contam **meia**: confirmam a raiz, não a qualidade.

**Resultado no *Redemption* (acordes detectados):**

| estimador | antes | agora |
|---|---|---|
| Perfil (Krumhansl) | `D` | `D` |
| **Ciclo** | `G` (0,016) | **`Dm`** (0,975, mediante `true`) |
| **Cadência** | `D` (margem 0,0) | **`Dm`** (0,167, mediante `true`) |

**A cifra do Estudo passa a usar o ciclo** (`sheet::tom_da_cifra`): com `Dm`, o
`D5` de 47% vira **`Dm`** — a cadeia inteira fecha: centro pela tríade, modo pela
mediante, nome pelo grau.

**Falta:** o `ResumoAnalise` (a cifra salva na obra) ainda carrega só o perfil —
o próximo passo é acrescentar o ciclo lá.
