# Tonalidade contra a verdade confirmada (8 obras, 2026-12-03)

**Data:** 2026-12-03
**Origem:** o dono enviou tom e cifra de 8 obras do acervo. Até aqui os números
eram **concordância** entre métodos; agora são **acerto**.
**Script:** `tools/bench/medir_verdade.py` (a verdade fica no arquivo).
**Métrica:** MIREX — 1,0 exato · 0,5 quinta · 0,3 relativa · 0,2 paralela.

---

## A verdade

| obra | tom | fonte |
|---|---|---|
| Faz Chover | **D** | dono: intro `Bm–G–D–A`, `G9` antes da voz |
| When She Dances | **C** (Am aceitável) | cifra: `C G Am F`; o dono aceita a dualidade de blues |
| Rendido Estou | **D** | cifra: `D Bm A G` |
| I Love You More… | **Cm** | cifra: `Cm7 Gm7 Ab7 G7` |
| Close To My Fire | **Gm** | cifra: `Gm Dm Cm` |
| Agnus Dei | **C** | cifra: `C F9 Am7 G Dm G11/B F` |
| Mountain Climbing | **Gm** | cifra: `Dm F Gm`, guitarra em drop D |
| Still Water | **G** | cifra: `G C Em Am B` |

## O placar

| método | MIREX | acertos exatos |
|---|---|---|
| **Ciclo (I/IV/V)** | **0,838** | 6 de 8 (mais 0,5 e 0,2) |
| **Cadência** | 0,812 | 6 de 8 (mais 2×0,5) |
| **Voto** (0,30/0,30/0,25/0,15) | 0,812 | 6 de 8 |
| **Motor (Krumhansl)** | 0,688 | 4 de 8 |
| Diatônico | 0,675 | 4 de 8 |

**O ciclo é o melhor método isolado; o motor é o pior dos quatro.** E o voto não
supera o ciclo — porque o motor erra em 3 dos 4 casos que o ciclo acerta e o
arrasta.

## Onde cada um erra

| obra | verdade | motor | ciclo | cadência | diaton |
|---|---|---|---|---|---|
| Faz Chover | D | **A** | **D** | **D** | Bm |
| When She Dances | C | C | C | C | Am |
| Rendido Estou | D | D | D | **A** | D |
| I Love You More | Cm | **Gm** | **Gm** | **Cm** | Cm |
| Close To My Fire | Gm | **Dm** | Gm | Gm | Gm |
| Agnus Dei | C | C | C | C | C |
| Mountain Climbing | Gm | **D** | **G** | **D** | Dm |
| Still Water | G | G | G | G | Em |

**Os erros são de dois tipos, e só dois:** **quinta** (motor: `Dm`×`Gm`,
`Gm`×`Cm`, `A`×`D`, `D`×`Gm`) e **modo/relativa** (`G`×`Gm`, `Am`×`C`,
`Em`×`G`). Nenhum erro de tônica "aleatória". É o mesmo par que a ADR-0030 já
manda declarar.

**When She Dances:** o MIREX dá 0,3 para a relativa, mas o dono diz que `C` e
`Am` são **ambos aceitáveis** (dualidade de blues). A métrica é mais rígida que a
verdade — para essa obra, o placar real é melhor que o número.

## A calibração dos pesos — e por que eu não adoto o ótimo

Busca em grade nos 8 casos achou `(motor 0, ciclo 0,1, cadência 0,4, diatônico 0,5)`
com **0,9375** — melhor que o ciclo sozinho. **Não vou adotar:** com 8 casos, o
ótimo é decidido por **empates** (Faz Chover e When She Dances empatam 0,5 a 0,5
entre dois candidatos, e o desempate é a ordem de inserção). É **overfitting de 8
amostras**, não calibração.

**O que dá para afirmar com 8 casos:** o ciclo deve pesar mais que o motor; o
diatônico não decide modo; e a cadência é o desempate quando o ciclo empata
(`I Love You More`: cadência `Cm`, ciclo `Gm` — a cadência acertou).

## O Agnus Dei e o mapa de modulação

A verdade é **C do começo ao fim**. O módulo de modulação achou **7 seções**
(C → Am → C → G → C → F → F lídio → C) — **todas falsas**, e a seção "F" é o
**IV**, não uma modulação. Confirma o diagnóstico da rodada anterior: falta o
**portão de persistência** (≥ 8 compassos sem voltar) para o mapa parar de ler o
campo harmônico como mudança de tom.

## O que muda

1. **O ciclo (presença de I/IV/V) é o método primário**, não o Krumhansl. Isso
   contraria o desenho atual do motor — que publica o Krumhansl e a margem.
2. **A cadência é o desempate**, não o juiz: acerta o caso de quinta (`I Love You
   More`) e erra o de modo (`Mountain`).
3. **A calibração de pesos precisa de mais verdade** — 8 casos não sustentam um
   grid search; com ~30, sim.
4. **Quando She Dances** mostra que a relativa não é erro em blues: a métrica
   deve tratar a dualidade como aceitável, e o app mostrar as duas.
