# Tonalidade contra a verdade confirmada (9 obras, 2026-12-03)

**Data:** 2026-12-03
**Origem:** o dono enviou tom e cifra de 9 obras do acervo. Até aqui os números
eram **concordância** entre métodos; agora são **acerto**.
**Script:** `tools/bench/medir_verdade.py` (a verdade fica no arquivo).
**Métrica:** MIREX — 1,0 exato · 0,5 quinta · 0,3 relativa · 0,2 paralela.

---

## A verdade

| obra | tom | fonte |
|---|---|---|
| Faz Chover | **D** | dono: intro `Bm–G–D–A`, `G9` antes da voz |
| When She Dances | **C** (Am aceitável) | cifra: `C G Am F`; dualidade de blues |
| Rendido Estou | **D** | cifra: `D Bm A G` |
| I Love You More… | **Cm** | cifra: `Cm7 Gm7 Ab7 G7` |
| Close To My Fire | **Gm** | cifra: `Gm Dm Cm` |
| Agnus Dei | **C** | cifra: `C F9 Am7 G Dm G11/B F` |
| Mountain Climbing | **Gm** | cifra: `Dm F Gm`, guitarra em drop D |
| Redemption | **Dm** (D aceitável) | cifra: `Dm D G F`; o dono: "meio ambíguo" |
| Still Water | **G** | cifra: `G C Em Am B` |

## O placar

| método | MIREX | exatos |
|---|---|---|
| **Cadência** | **0,833** | 7 de 9 |
| **Ciclo (I/IV/V)** | 0,744 | 6 de 9 |
| Voto (0,30/0,30/0,25/0,15) | 0,722 | 6 de 9 |
| Diatônico | 0,656 | 4 de 9 |
| **Motor (Krumhansl)** | **0,633** | 4 de 9 |

**A cadência passou o ciclo quando o Redemption entrou.** Com 8 casos o ciclo
liderava (0,838 × 0,812); com 9, a cadência lidera (0,833 × 0,744). **A ordem
muda com um caso** — é o motivo pelo qual eu não congelo peso com esta amostra.

## Onde cada um erra

| obra | verdade | motor | ciclo | cadência |
|---|---|---|---|---|
| Faz Chover | D | **A** | D | D |
| When She Dances | C | C | C | C |
| Rendido Estou | D | D | D | **A** |
| I Love You More | Cm | **Gm** | **Gm** | Cm |
| Close To My Fire | Gm | **Dm** | Gm | Gm |
| Agnus Dei | C | C | C | C |
| Mountain Climbing | Gm | **D** | **G** | **D** |
| Redemption | Dm | D (0,2) | **G** | **Dm** |
| Still Water | G | G | G | G |

**Todos os erros são de dois tipos: quinta e modo/relativa.** Nenhum de tônica
aleatória. E os dois métodos **erram em casos diferentes**: o ciclo cai no
`Redemption` (`G` × `Dm`), a cadência cai no `Mountain` (`D` × `Gm`) e no
`Rendido` (`A` × `D`).

## O desempate pela margem (o melhor achado)

Nas quatro obras em que o ciclo e a cadência discordam, **a margem decide**:

| obra | ciclo (margem) | cadência (margem) | verdade | quem tem a maior margem |
|---|---|---|---|---|
| Rendido | **D** (0,134) | A (0,043) | D | ciclo ✓ |
| I Love You More | Gm (0,006) | **Cm** (0,045) | Cm | cadência ✓ |
| Redemption | G (0,007) | **Dm** (0,043) | Dm | cadência ✓ |
| Mountain | **G** (0,012) | D (0,087) | Gm | cadência ✗ |

**Desempatar por margem dá 8/9 (0,889)** — melhor que qualquer método sozinho e
que o voto fixo. O único erro é o `Mountain`: a cadência está **confiantemente
errada** (`D` = o `V` do laço). É o caso do **V como tônica** — o laço que termina
no dominante.

## O que isso muda

1. **A cadência e o ciclo são o par** — não o Krumhansl. O motor é o **pior** dos
   cinco (0,633); hoje é o que o app publica.
2. **O desempate é a margem**, não um peso fixo: 0,889 contra 0,833/0,744.
3. **O erro residual é o `V` como tônica** (Mountain): a cadência acerta a chegada
   e erra o centro. O guarda é o ciclo — mas o ciclo estava com margem 0,012
   (empate). É exatamente o caso em que o app deve dizer **ambíguo**.
4. **A métrica é mais rígida que a verdade** em duas obras: `When She Dances`
   (C/Am aceitável, MIREX 0,3) e `Redemption` (Dm/D, 0,2). O dono aceita os dois
   — o app deve mostrar a dualidade, não punir.
5. **O Agnus é `C` do começo ao fim**: as 7 seções do mapa de modulação são
   falsas (o `F` é o `IV`) — falta o portão de persistência.

## Limite

**9 casos ainda é pouco para calibrar peso.** A liderança trocou com um caso; o
desempate por margem precisa de mais verdade para não ser sorte. Com 15–20 tons
confirmados, a calibração deixa de ser opinião.
