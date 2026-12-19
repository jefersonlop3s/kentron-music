# ADR-0032 — Alinhador de sílaba cantada (proposta)

Status: **Aceito pelo dono em 2026-12-08** (a **direção**: o alinhador por sílaba é viável; **não integrar agora**; reavaliar com o desktop pós-R1. O split proporcional continua o padrão).
Repositórios/contratos afetados: `crates/mir_engine` (`lyrics::silabas`,
`sheet`), `crates/kentron_ffi` (ponte do `PalavraTempo`/tempos), o app
(`CifraRenderizada`), e o pipeline de ASR (Whisper/Qwen3-ForcedAligner).

## Contexto

O `sheet` posiciona o acorde na **sílaba escrita** (`silabas(&linha.texto)`) —
`na[D5]da`, `pas[Fsus2]sa`, `pare[E5]ce`, `con[E5]tra` — e isso está certo para o
músico. O ataque **cantado** pode diferir: a 13 tem **5 acordes num token**
(“quando”) e **2 sílabas escritas**; a medição de 2026-12-08 mostrou **39%**
(89/231) de diferença entre a contagem de **sílabas escritas** e os
**subtokens do ASR**. Os subtokens do whisper são **BPE/fonéticos**, não sílabas.

O dono pediu o “orchestra attack”: o acorde no **ataque cantado** (a sílaba
real), não só na sílaba escrita. Hoje o renderer não quebra e a cifra é legível;
o que falta é a **grade cantada**.

## Opções

1. **Split proporcional (atual).** O tempo da palavra dividido pelo número de
   sílabas escritas. Barato, sem dependência; não conhece o canto (a 13: 5
   ataques em 2 sílabas). **Baseline**.
2. **Subtokens do whisper (BPE).** 39% de diferença; “Quando” 1 × 2,
   “Parece” 1 × 3. **Não é sílaba**; reprovado como grade.
3. **Qwen3-ForcedAligner-0.6B (Apache).** Alinhamento forçado de unidades
   arbitrárias, 11 idiomas, até 5 min; o Qwen3-ASR tem pt/canto/BGM. É o
   candidato **direto**; o custo é um runtime novo (Transformers/MLX, ~1,2 GB +
   0,6 GB) e o mesmo risco do Qwen3-ASR no texto. **Testar primeiro.**
4. **Alinhador fonético próprio.** Mapear a sílaba escrita ao F0/energia da voz
   separada (o `melody` já extrai F0). Sem runtime novo; é o caminho se o Qwen3
   não pagar. **Reserva.**

## Decisão proposta

1. **Spike do Qwen3-ForcedAligner-0.6B** no português cantado, com o **13** (5
   ataques/2 sílabas), a **15** (cauda cantada) e a **11** (frase de 11 ataques),
   comparando com o **split proporcional** (o baseline) e com os **subtokens**.
2. **Portão**: o alinhador tem de colocar o ataque na **sílaba cantada** sem
   piorar o `sheet` atual; a **13** é o caso de aceite; a **15** (não cortar a
   cauda) e a **11** (frase densa) são o de regressão.
3. **Se o Qwen3 não pagar** (runtime, memória, pt cantado), fica o **split
   proporcional** + o F0 (a opção 4) como spike seguinte — e a **grade escrita**
   continua a verdade do músico.
4. **Nada entra no app** antes do número; o `PalavraTempo` só ganha as sílabas
   se o alinhador provar o ganho.

## Consequências

- **Ganho esperado**: o acorde no ataque cantado (o “orchestra attack” da 13).
- **Custo**: um runtime novo (o Qwen3) ou um alinhador de F0 (o próprio motor);
  o app já tem o F0 da melodia.
- **Risco**: o Qwen3-ASR foi pior que o Whisper no texto (1.7B 0,250 / 0.6B
  0,393 × 0,107); o **aligner** é outro modelo, mas o runtime/memória pesam.
- **Limite**: 3 faixas; a generalização exige holdout (a mesma disciplina do
  WER/IC).

## Critério de aceite (medido)

| caso | hoje | aceite |
|---|---|---|
| 13 (5 ataques/2 sílabas) | 5 no token, 2 escritas | ataque na sílaba cantada; sem perder a letra |
| 15 (cauda cantada) | “Mandaste Jesus” ok | não cortar/deslocar a cauda |
| 11 (frase de 11 ataques) | linha de 271 chars | ataques legíveis, sem colisão |

## O que não é esta ADR

Não é o **separador** (ADR-0031); não é o **gate vocal** (a razão vocal/mix);
não é o **idioma por p_min**. É só a **grade cantada** da sílaba.

## Spike 2026-12-08 — o que o Qwen3-ForcedAligner provou

- **Funciona por sílaba**: o transcript com **espaços** (“quan do na da …”)
  alinha sílaba a sílaba; o **hífen** é juntado como palavra.
- Na 13, o acorde cai na sílaba cantada: 16,02 em “quan” (não no meio do split);
  18,48 em “zão”; a diferença ao split é de **10–200 ms** (o “ra” 0,16 × 0,48; o
  “es” 0,08 × 0,20).
- **Custo**: 0,6B; **294 s** de carregamento inicial (MPS, cache frio), depois
  **~1 s** + **0,7–1,4 s** de inferência por 30 s; runtime **Transformers** —
  **desktop**, como o MIMO.
- **Veredito**: a direção é viável e melhora a 13; o ganho sobre o split é
  **fino**. **Não integrar agora**: o runtime é do mesmo tipo do MIMO; reavaliar
  quando o desktop (pós-R1) entrar. O split proporcional continua o padrão.

## Referências

- [E-008 — Transcrição de letra cantada (ASR)](../epics/E-008-transcricao-de-letra-cantada-asr.md) — vínculo criado na triagem do PENDING de 2026-12-19.
