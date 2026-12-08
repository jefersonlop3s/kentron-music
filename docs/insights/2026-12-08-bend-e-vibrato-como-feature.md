# Bend e vibrato como identidade: a ideia é de mão única (2026-12-08)

**Origem:** o dono: *"Piano, as notas são contínuas, mesmo em solo.. nylon tem
bend e vibrato"*. É uma observação de física: o martelo não dobra a corda; a mão
do guitarrista dobra e vibra. Diferente do ataque (que media a mão **e** a
produção), a modulação de altura é **imune a ruído, sala e microfone**.

## Por que ela é estruturalmente **de mão única**

- **Presença de bend/vibrato** ⇒ é instrumento de corda (o piano não tem como).
- **Ausência** ⇒ **não conclui nada**: um piano e uma guitarra sem vibrato são
  indistinguíveis por esta feature.

Isso é **especificidade alta, sensibilidade variável** — o que serve a um gate
que nunca quer chamar guitarra de piano. Não serve para afirmar "é piano".

## A primeira medição: inconclusiva, e por que

Tentativa em 2026-12-08 (desvio de F0 dentro da nota, p90 em cents, `pyin` com
`frame_length=1024`, hop 128, `vprob>0,5`):

| material | notas medidas | desvio p90 (mediana) |
|---|---|---|
| piano SampleTank `AUD` | 6 | 84,0 cents |
| piano SampleTank `Harmonia` | 12 | 13,0 cents |
| piano acústico alemão (filho) | 1 | 10,0 cents |
| piano Berlin Grand (reel) | 17 | 10,0 cents |
| violão steel (escala real) | 24 | **0,0 cents** |
| violão nylon (`8 de nov`) | **0** | — |
| guitarras/violões reais | 1 | 58,0 cents |
| guitarra `PTT` | 3 | 10,0 cents |
| guitarra ao vivo (banda) | **0** | — |

**Não serve para decidir**, por três defeitos de instrumento:

1. **`pyin` falha em material polifônico** — poucas notas passam do `vprob>0,5`,
   e as que passam são as mais confiáveis do trecho, não as representativas.
   O violão nylon e a guitarra ao vivo deram **zero** notas medidas.
2. **Resolução grosseira**: os valores saem em degraus de ~10 cents — não dá para
   separar "sem vibrato" (0–5) de "vibrato leve" (15–30).
3. **O pedal do piano** produz notas sobrepostas; o `pyin` salta entre elas (os
   84 cents do `AUD` são salto de nota, não modulação).

**O que a escala de aço mostrou, e é coerente:** 0,0 cents — uma escala sem
vibrato tem altura estável. É o comportamento esperado; não é prova de nada.

## O que validaria a feature

- **Material monofônico**: notas isoladas (uma de cada vez, sem acordes), com
  **vibrato** em algumas e **bend** em 2–3, gravadas no violão/guitarra.
- **Estimador de F0 fino**: autocorrelação com **interpolação parabólica** (ou
  cepstro) — resolução de ~1 cent, não 10; e só em quadros com F0 estável.
- **Critério**: detectar vibrato em 5 de 5 notas com vibrato e não detectar em
  5 de 5 notas sem — se detectar, "corda"; se não, **abster**.

**O nylon não pode mais ser gravado** (o dono não tem mais o instrumento). O
material que resta para a classe é o violão de aço e a guitarra — que é o caso
de banda, o do produto.
