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
