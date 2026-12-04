# Órgão: o wheel em zero / centro / máximo — o que ele modula, medido

**Data:** 2026-12-04 · **Material:** próprio (SampleTank, 4 patches `Classic Tonewheel
Organ`) · **Ferramenta:** `tools/bench/modulacao_da_nota.py`

O E-002 tinha uma pista em aberto — **vibrato** — que caiu porque o estimador
antigo (energia 4–8 Hz) media o sintético 7× e o real 1,3×. O dono não consegue
posicionar a roda em percentual exato; então o teste usa os **três pontos que dão
para repetir**: zero, centro e máximo.

## O que foi medido

Mesma nota (C4, F0 261,7 Hz), quatro patches (`Organ`, `2nd`, `3rd`, `OD`), três
posições do wheel. Captura digital, uma nota por take.

| wheel | vibrato (desvio, cents) | taxa | tremolo (profundidade) | taxa |
|---|---|---|---|---|
| **zero** | 1,8–2,0 | — | **0,35–0,42** | 0,9–4,4 Hz |
| **centro** | **0,1–0,4** | — | **0,02–0,06** | — |
| **máximo** | **14,0–14,9** | **6,0 Hz** | 0,16–0,23 | 6,0 Hz |

**Leitura:** no centro a modulação está **desligada** (vibrato de 0,1–0,4 cents é
o piso do medidor; tremolo ≤0,06). No **máximo** o wheel modula **altura** (14–15
cents a **6 Hz**), com um resíduo de amplitude na mesma taxa. No **zero** ele
modula **amplitude** (tremolo 0,35–0,42 — leslie), e o vibrato de 1,8–2,0 cents é
o Doppler da rotação, não um vibrato de altura. **O patch não muda o padrão** — a
posição do wheel muda; a mediana dos quatro órgãos fica na mesma faixa nas três
posições.

## Dois defeitos do medidor, achados e corrigidos

1. **Travou no 4º harmônico.** Nos takes de centro, a F0 saiu **1046,6 Hz**
   (4 × 261,7): o órgão tem fundamental fraca e o pico espectral é um drawbar
   agudo. Corrigido com checagem de subharmônicos.
2. **A checagem por quadro era instável.** Decidir o subharmônico a cada quadro
   fazia o rastreador pular entre `f` e `f/2` — e o sintético **sem vibrato**
   passou a dar **62,5 cents falsos**. Corrigido decidindo a fundamental **uma
   vez**, no **espectro médio** (subharmônico com ≥15% do pico), e só então
   rastreando em torno dela.

## Prova do medidor (sintéticos de resposta conhecida)

| sinal | vibrato | taxa | tremolo |
|---|---|---|---|
| estável | **0,0 cents** | — | 0,01 |
| vibrato 30 cents @5,5 Hz | **20,5** (30/√2 = 21,2) | **5,6 Hz** | 0,01 |
| tremolo 20% @6 Hz | 0,0 | — | **0,16** |
| ambos (40 cents @6 Hz + 15% @5 Hz) | **27,5** (28,3) | 6,1 Hz | 0,13 |
| fundamental fraca (h4 dominante) | **0,2 cents** | — | 0,01 |

Viés declarado: o tremolo **subestima ~20%** (20% → 16%) por causa do corte das
bordas do trecho.

## Limites

- As posições são **grosseiras** (zero/centro/máximo), não percentuais — é o que
  se consegue repetir com a roda.
- **Um patch de cada vez, uma nota, um registro.** O teste mede o **órgão do
  sampler**, não um Hammond; e os efeitos do patch não foram desligados.
- A taxa de tremolo no zero variou entre patches (0,9 e 3,3–4,4 Hz): pode ser
  velocidade de leslie diferente por patch ou batimento — fica registrado, não
  explicado.

## O que isto muda

A pista de **vibrato** do E-002 deixa de estar bloqueada por estimador: agora há
um medidor que recupera 30 cents no sintético e **14,5 cents a 6 Hz** no material
real. O que identifica não é "ter energia em 4–8 Hz", é **o que** modula (altura ×
amplitude) e **em que taxa** — um pad não tem roda, um órgão tem leslie, e um
instrumento de arco tem vibrato de altura sem tremolo de 0,4.

## Metal (`Hot Horn Section`): o mesmo protocolo, três posições

**Correção do dono:** `Brass` e `Hot Horn Section` são o **mesmo patch** — mediu-se
um só, com as três posições do wheel, nota por nota (C3/C4/C5 soando).

| wheel | C3 | C4 | C5 |
|---|---|---|---|
| **centro** | 0,3 cents · trm 0,05 | 0,4 · 0,05 | 7,3* · 0,08 |
| **máximo** | 3,0 cents @6,2 Hz | **14,3 cents @6,2 Hz** | **19,4 cents @6,2 Hz** |
| **zero** | trm 0,24 @1,0 Hz | trm 0,38 @2,3 Hz | trm 0,57 @0,6 Hz |

\* outlier do medidor no C5 (fundamental fraca); o C4, que é o caso limpo, dá 0,4.

**Leitura:** no **centro** a modulação está desligada (0,3–0,4 cents no C3/C4); no
**máximo** há **vibrato de altura a 6,2 Hz** (14,3 cents no C4 e 19,4 no C5 — mais
fundo que o órgão, que dá 14,9 a 6,0); no **zero** o que aparece é **envelope**
(0,24–0,57 a **0,6–2,3 Hz**), não modulação periódica — a taxa é baixa demais e se
confunde com o *swell* do naipe, então **não** se atribui a leslie.

**Timbre do patch:** centroide **1192 Hz** no C4 (entre o órgão, 1062, e o violão,
2257), ataque **10–12 ms** (rápido, de língua) contra **579 ms** do órgão. Com o
wheel no máximo o ataque medido sobe para 216 ms, porque o vibrato mexe no
envelope — **limite do medidor**, não do instrumento.

## Terceiro defeito do medidor: a fundamental fraca do metal

No C5 desse patch a fundamental está **−21,8 dB** e o pico é o **4º harmônico**
(2091 Hz): o rastreador travou em **1567 Hz = 3 × 523** e escreveu `G6`. Correção:
a referência da altura passa a vir do **`pyin`** (robusto a fundamental fraca) e o
rastreador espectral mede só o **desvio em torno dela** (±6%). Com isso o C5 volta
a **522,9 Hz** e o vibrato do máximo aparece (19,4 cents @6,2 Hz).

**Registro do take:** o C5 estourava **um canal** no estéreo (a soma mono cai a
0,35) — o pico 1,0 do corte era isso, não o arquivo inteiro.

## Vozes: um **coro de 12 vozes** — o vibrato medido era batimento

O patch de vozes da biblioteca é um **coro de 12 vozes** ("12-voice ensemble",
com macro de `Portamento` para ataque reto ou deslizado). Não há patch de voz solo.

**O rastreador de F0 única não se aplica a naipe.** No C4 o espectro mostra **duas
fundamentais próximas** — **261,0 e 270,0 Hz** (−9,6 dB) — e pares em 504/510/519/530.
A separação de ~9 Hz é **exatamente** a "taxa de vibrato" que o medidor devolveu
(4,8–9,0 Hz) e a "profundidade" de 28–52 cents: **é batimento entre vozes, não
vibrato**. O "tremolo" de 0,53–0,73 (1,4–3,8 Hz) é o coro respirando.

**O que se mede de verdade nesse patch:**

| feature | valor |
|---|---|
| centroide (C3–C6) | 1049–2412 Hz |
| HNR | 0,94–0,98 |
| ataque `straight` | **132 ms** (p1 e p3) |
| ataque `glide` | **300–1048 ms** (p4, p2, p5) |

O macro `Portamento` muda o ataque por **5–8×** — e o ataque é medível mesmo com o
coro, porque não depende de F0 única. **Ressalva de atribuição:** foram 5 tomadas
sem registro da ordem; straight/glide vêm do agrupamento (132 × 300–1048), não do
relato do dono.

**Consequência para o E-002:** voz de naipe é **seção**, não instrumento; a pista
de vibrato **não** vale para coro (o estimador mede batimento). Para a classe
`vocals` do app, o coro é o caso de backing vocal — e o limite fica declarado: sem
voz solo no material, não se mede vibrato de cantor.
