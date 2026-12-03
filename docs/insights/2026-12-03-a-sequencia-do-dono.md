# A sequência do dono: o que o motor diz, e o confronto com a quinta e a quarta (2026-12-03)

**Data:** 2026-12-03
**Origem:** o dono propôs a lógica — quando há ambiguidade, **confrontar os
desenhos de acordes identificados** contra a tônica afirmada, e o mesmo contra a
**quinta** e a **quarta** dela, "onde pode morar a verdade"; menor melódica e
harmônica **ajudam no processo, não definem**. A sequência:

```text
Am7 · G9add4/7 · D9/F# · Fmaj7 · Esus479
```

**Notação:** o `/` é "e" nas extensões (`add4/7` = 4ª e 7ª; `sus479` = sus4 + 7
+ 9) e é **baixo** no `D9/F#`. O parser do motor rejeitava `G9add4/7` e não
entendia `Esus479` — a normalização usada foi `Am7 · G9 · D9/F# · Fmaj7 · Esus4`.

---

## O que os motores dizem (medido)

| motor | resposta |
|---|---|
| **motor do dono** (6 métodos, `generic`) | **A menor natural** (0,31, margem 0,20) |
| ciclo (núcleo, presença I/IV/V) | **G** (empate G/D/C em 0,40) |
| cadência | **Am** (0,25) — mas no núcleo caiu em **Em** (o último acorde) |
| diatônico | **G** (0,90) |
| fusão (núcleo) | **Em** — o último acorde virou tônica |

## A defesa: é A menor

A sequência é o laço **`i–VII–IV–VI–V`** em A:

| acorde | grau em Am | observação |
|---|---|---|
| `Am7` | `i` | a tônica, com a 7ª |
| `G9add4/7` | `VII` | o `G` com 9ª, 4ª e 7ª |
| `D9/F#` | `IV` | **`IV` maior** (dórico), com o `F#` no baixo |
| `Fmaj7` | `VI` | |
| `Esus479` | `V` | **meia cadência**: a frase termina no `V` |

O `D9` é o **`IV` dórico** (D maior num tom menor); o `E` é o **`V`** — a
sequência **termina no `V`**, e é isso que engana o motor (o último acorde como
tônica).

## O confronto que o dono propôs

Se o motor afirma **`Em`** (o último acorde), confronte:

| candidato | relação | o que os acordes dizem |
|---|---|---|
| `Em` | a própria | o `Am7` (o `iv`? não: `Am` é o `iv` de Em ✓), o `D9` (o `VII`), o `F` (o `bII`) — o `F` **fora** |
| `B` | a **quinta** de E | o `Am7` (o `VII`), o `G9` (o `VI`), o `D9` (o `III`), o `F` (o `bV`) — fora |
| **`A`** | a **quarta** de E | `Am7` (`i`), `G9` (`VII`), `D9` (`IV`), `Fmaj7` (`VI`), `Esus` (`V`) — **todos no lugar** |

**A quarta do último acorde é a verdade.** É exatamente o caso da meia cadência:
fim de frase no `V` → a tônica está uma **quarta acima** (ou uma quinta abaixo).

## O defeito que a sequência achou

O ciclo comparava a **qualidade exata**: `Am7` (`MenorSete`) ≠ `Menor` → o `i` não
contava; `Fmaj7` ≠ `Maior` → o `IV`/`VI` não contava. **Corrigido**: a comparação
é pela **qualidade de base** (a extensão não esconde a tríade), com teste
`a_extensao_nao_esconde_a_triade`. Sem a correção, o ciclo nem via a tônica.

## O que continua aberto

A fusão ainda **não faz o confronto**: cai no último acorde (`Em`). O teste da
sequência ficou `#[ignore]` com a verdade (`Am`) — é o próximo passo do produto:
quando a cadência aponta o último acorde, testar **tônica, quinta e quarta**
contra os acordes (com as escalas como auxílio) antes de afirmar.

## As três menores na sequência (2026-12-03)

O dono fechou a leitura: é um groove de **gospel/R&B/blues/jazz** em **Am**, e o
detalhe é que a sequência tem **as três menores** — cada uma entrando por uma
**função**:

| acorde | grau em Am | natural | harmônica | melódica |
|---|---|---|---|---|
| `Am7` | `i` | ✓ | ✓ | ✓ |
| `G9add4/7` | `VII` | ✓ (o `G`) | ✗ (a harmônica tem `G#`) | ✗ (idem) |
| `D9/F#` | `IV` | ✗ (o `F#`) | ✗ (o `F#`) | **✓** (o `F#` = 6ª aumentada) |
| `Fmaj7` | `VI` | ✓ (o `F`) | ✓ (o `F`) | ✗ (a melódica tem `F#`) |
| `Esus479` | `V` | ✗ (o `F#`) | ✗ (o `F#`) | **✓** |

**Cobertura:** natural **3** (`i`, `VII`, `VI`), melódica **3** (`i`, `IV`,
`V`-9), harmônica **2** — e a assinatura dela, o **`G#`**, **não aparece em
acorde nenhum**: o `Esus479` traz o `A` no lugar da terça.

- **Natural** → o `bVII` (`G`) e o `bVI` (`F`) — o som "gospel menor" com o `G9`.
- **Melódica** → a **6ª aumentada** (`F#`): é ela que faz o `IV` ser **maior**
  (`D9/F#`) e o `V` ter a 9ª. É a nota que separa "menor de igreja" de "menor de
  escola".
- **Harmônica** → presente **como função** (o `V`, o `E` que não resolve), mas
  **sem a sensível** — o `sus4` evita o `G#`. Usa-se o **dominante** da
  harmônica, não a escala dela.

**A tônica é uma; a escala, três** — e cada variante entra por um **grau
diferente**. É a prova de que "qual escala" não tem resposta única: quem diz de
qual variante o grau vem é a **função**.
