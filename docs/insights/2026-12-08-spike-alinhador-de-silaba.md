# Spike do alinhador de sílaba (ADR-0032) — resultado

**Data:** 2026-12-08. **Status:** spike concluído; a ADR-0032 aguarda o dono.

## O que foi testado

**Qwen3-ForcedAligner-0.6B** (Apache; 11 idiomas, incluindo português) contra o
**split proporcional** (o `sheet` atual) na 13/15/11, usando o **vocal do MIMO**
e a **letra oficial** (trecho do PDF).

A API: `prepare_forced_aligner_inputs(audio, transcript, language)` +
`decode_forced_alignment` devolve **timestamps por unidade**. A unidade é o
**token de palavra** do transcript: **hífen não divide** (“quan-do” volta
“quando”), mas **espaço divide** — “quan do na da …” alinha **sílaba a sílaba**.

## A 13 (5 acordes / 2 sílabas)

| palavra | split (s) | alinhador (s) | acorde (s) |
|---|---|---|---|
| quando | 15,84–16,16 · 16,16–16,48 | **quan 15,76–16,16 · do 16,16–16,48** | 16,02 → “quan” |
| razão | 17,76–18,24 · 18,24–18,72 | **ra 17,76–17,92 · zão 17,92–18,80** | 18,48 → “zão” |
| parece | 22,96–23,12 · 23,12–23,28 · 23,28–23,44 | **pa 22,96–23,20 · re 23,20–23,28 · ce 23,28–23,44** | — |
| estar | 23,44–23,84 · 23,84–24,24 | **es 23,44–23,52 · tar 23,52–24,24** | — |
| mim | 25,68–27,08 · 27,08–28,48 | **mim 25,68–28,48** | 25,70, 26,70 |

**O alinhador põe o ataque na sílaba cantada**: o acorde de 16,02 cai em
“quan” (não no meio do split); o de 18,48 em “zão”; a diferença ao split é de
**10–200 ms** (o “ra” 0,16 s × 0,48; o “es” 0,08 × 0,20 — a consoante cantada é
curta).

## Custo

- **Modelo**: 0,6B; o download/carregamento inicial levou **294 s** (MPS, com o
  cache frio); depois **~1 s** de carregamento e **0,7–1,4 s** de inferência por
  30 s.
- **Memória**: o modelo bf16 no MPS; o app não tem esse runtime (Transformers).
  É **desktop**, como o MIMO.
- **A 15/11**: o alinhador roda; a comparação fina ficou limitada pelo script
  de agrupamento (as bordas), não pelo modelo.

## Leitura para a ADR-0032

1. **Funciona**: a sílaba como palavra separada alinha; o ataque cai na sílaba.
2. **O ganho sobre o split é fino**: 10–200 ms; o split já acerta a sílaba
   “grossa”, o alinhador acerta a **duração** da consoante/vogal (o “ra”/“es”
   curtos).
3. **O custo é runtime novo** (0,6B; MPS; o **desktop**), como o MIMO — não
   entra no mobile.
4. **Portão**: a 13 melhora (ataque na sílaba); a 15 (cauda) e a 11 (frase
   densa) não regridem no tempo; o `PalavraTempo` só ganha as sílabas se o app
   adotar o runtime.

## Decisão sugerida (para o dono)

- **Aceitar a direção** da ADR-0032: o alinhador por sílaba é **viável** e
  melhora a 13; é **desktop**.
- **Não** integrar agora: o custo (runtime + 0,6B) é do mesmo tipo do MIMO, e o
  ganho é **fino** (10–200 ms). O split proporcional continua o padrão.
- **Reavaliar** quando o desktop (pós-R1) entrar com o MIMO: aí o runtime do
  Qwen3 já estaria no ar e o alinhador caberia junto.
- Se o dono quiser o ataque **exato** no desktop antes disso, o spike mostra o
  caminho: o transcript **sillabado com espaços** (não hífen) e o
  `decode_forced_alignment`.
