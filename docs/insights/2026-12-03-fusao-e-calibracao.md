# A fusão e a calibração: o tom do modo simplificado (2026-12-03)

**Data:** 2026-12-03
**Origem:** itens 2 e 3 da fila — fusão ciclo × cadência no núcleo e calibração.
**Status:** implementado no núcleo e na ponte; calibração medida (sensibilidade,
não ajuste).

---

## A fusão no núcleo

`mir_engine::fusao::fundir(ciclo, cadencia)`:

- **concordam** (tônica e modo) → é o tom, `consenso: true`;
- **discordam** → vence a **margem relativa** `(1º − concorrente)/1º`;
- **sem consenso**, o resultado **nunca** é publicado como certeza.

No `Report`: `fundida` (o tom do modo simplificado) e `consenso`. Na ponte:
`ResumoAnalise.fundida` e `consenso`; a **cifra salva** e a **tela** usam o
fundido.

**No *Redemption*:** ciclo `Dm` (0,975) e cadência `Dm` (0,167) → **fundida
`Dm`, consenso `true`**.

## A calibração — sensibilidade, não ajuste

A grade de pesos do ciclo (`I`, `V`, `IV`) na verdade de 9 obras:

| pesos | MIREX |
|---|---|
| **atuais (I=3 · V=2 · IV=1,8)** | **0,889** |
| melhor da grade | 0,889 (vários) |

**O atual está no topo, e o topo é um platô** (muitos pares com `I ≥ 3`, `V ≥ 2`
dão 0,889). Mas o peso **importa**: a distribuição vai de **0,611 a 0,889**,
mediana 0,778 — ou seja, escolher mal custa até 0,28 de MIREX.

**Não é overfitting do ótimo** (o ótimo é largo), mas também **não é calibração
estatística**: 9 casos não estimam peso com confiança. O que se pode afirmar: os
pesos atuais estão no platô alto e a escolha não é sensível ao número exato.

## O que continua aberto

- **A verdade é pequena** (9): a calibração real precisa de 20–30 tons.
- **O `V` como tônica** (GAP [2026-12-03-v-como-tonica](../gaps/2026-12-03-v-como-tonica.md)) continua: é o único
  erro do 8/9, e a margem não o detecta (o `V` tem margem **maior** que a tônica).
- **A UI das duas leituras** e a **regeneração das cifras antigas** ficam para
  depois, como decidido.
