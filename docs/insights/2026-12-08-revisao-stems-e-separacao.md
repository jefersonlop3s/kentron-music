# Stems e separação instrumental × voz — o que temos (2026-12-08)

**Status:** documento de referência. Consolida ADR-0031, as medições de
2026-12-07/08 e os spikes de 2026-12-08. Não é decisão nova; é o mapa.

## 1. Vocabulário

- **Stem**: uma faixa isolada (voz, bateria, baixo…).
- **Separação instrumental × voz**: 2 stems (voz / acompanhamento).
- **Separação de fontes** (source separation): 4–6 stems (drums/bass/other/vocals
  + guitar/piano).
- **MIMO**: separador **multi-input multi-output** que itera (2 stems).

## 2. Modelos, licença e custo (30 s)

| modelo | stems | licença | peso | tempo | memória | onde |
|---|---|---|---|---|---|---|
| **htdemucs_6s** | drums, bass, other, vocals, guitar, piano | MIT | 136 MB | ~0,8× | ~4,1 GiB | **no app** |
| **SCNet 4** | drums, bass, other, vocals | MIT | 12,9 MB | **4,2 s** | 2,5 GiB | leve/gate |
| **MIMO small2** | vocals, accomp | MIT | 68 MB | **22,7 s** (ORT CPU) | 3,7 GiB | **desktop** |
| **MIMO large3** | vocals, accomp | MIT | 290 MB | 155 s | 9,4 GiB | fallback desktop |
| **Mel-Band** | vocals, accomp | MIT | 712 MB | ~105 s | — | melhor ouvido |
| **BS viperx** | vocals, accomp | **sem licença** | 158 MB | 400–577 s | — | **fora** (local) |

**Licença é gate**: BS sem licença não entra; MIMO/Mel/SCNet MIT; o Demucs é
MIT. Pesos com NC não entram (ADR-0001/deny).

## 3. Qualidade — texto (WER) e escuta (cego)

**WER contra as 11 letras (9 válidas; 0,114 ± 0,06, IC95):**

| pipeline | WER (9) | erros/254 |
|---|---|---|
| BS viperx | **0,112** | 28 |
| MIMO small2 | 0,114 | 29 |
| Mel-Band | 0,117 | 29 |
| mix + large | 0,134 | 34 |
| SCNet 4 | 0,138 | 35 |
| htdemucs_ft | 0,145 | 41 |

BS/MIMO/Mel são **ruído** entre si; o ganho sobre o mix é fino.

**Teste cego (o dono, 3 trechos × 5, −18 LUFS):**

| média | modelo |
|---|---|
| **1,33** | **Mel** |
| **1,67** | **MIMO** |
| 3,67 | ft |
| 4,00 | mix |
| **4,33** | **SCNet** |

**O WER não previu a escuta**: o SCNet era o “melhor custo” no papel e ficou
**último**; o dono preferiu o **mix** ao isolado distorcido.

**SDR por stem (SCNet 4, MUSDB 7 s, 3 faixas):**

| faixa | drums | bass | other | vocals |
|---|---|---|---|---|
| AM Contra | 7,17 | 3,59 | −1,24 | 9,26 |
| Al James | 5,74 | 8,51 | 3,00 | 8,66 |
| Angels | 6,74 | 6,83 | 4,98 | 8,94 |

Vocal é o forte; baixo varia; **other** é o fraco (onde caem teclado/sopro/
cordas).

## 4. Decisões de produto

1. **R1 (Android/iOS/Web)**: **mix + htdemucs_ft**; **sem** modelo novo de “só
   voz”. O “só voz” de qualidade é pós-R1/desktop.
2. **SCNet**: **preview barato com aviso** e **gate** (razão vocal/mix); **não**
   é default de escuta.
3. **Mel (1º) / MIMO (2º)**: qualidade **desktop**, pós-R1; MIMO 68 MB/22,7 s,
   Mel 712 MB/105 s.
4. **BS**: sem licença → **não entra**; local-only no laboratório.
5. **UI**: “original” (mix) ao lado de “isolado”; onde o isolado distorce, o
   original é melhor.
6. **Transcrição**: o **mix** é o padrão; nenhum separador licenciado passa o
   portão “sem perder em nenhuma” (o MIMO perde na 08). O SCNet não entra no
   texto.

## 5. Gates e limites

- **Presença vocal (razão vocal/mix)**: a **03** é instrumental (fração válida
  0,002 × 0,44–0,52); o **ft já instalado** basta; o `frases_vocais` por banda
  **não** serve e o trim/máscara **piora** as 9.
- **Stems não isolam instrumento**: piano −48,7 LUFS, voz no baixo,
  guitarra↔piano; o **Demucs 6 no MUSDB 7 s saiu inválido** (vocals 0,0002;
  guitar 0,0924; piano 0,0002; SDR −17 a −38) — **stem trocado**, não “pior”.
- **Ad-lib ≠ alucinação**: o “Quanto” da 13 e o “Jesus!” da 12 são **cantados**;
  o PDF é a letra oficial; o alinhamento (`cifraComGrade`) os deixa fora.
- **Borda do separador**: o 27,7 s é **ponto**, não regra; 0,2 s troca palavra;
  a 15 prova que a cauda pode ser canto.
- **Idioma**: o app força `-l pt`; o auto/en **piora a 08** e melhora a 11; o
  `p_min` escolhe por música (implementado).
- **Memória**: a separação local exige **4 GB livres** (ADR-0028); o MIMO small2
  fica em 3,7 GiB no Mac; o mobile é desktop-only na prática.

## 6. O que está aberto

1. **Famílias** (órgão/pads/lead, sopro, cordas): **não são stems abertos**; o
   `other` é o saco. Caminho: **multi-target** (o `MultiSourceBSRoformer`/`n_src`
   do MIMO; Mel multi-target) com pesos de licença limpa — **pesquisa**.
2. **Demucs 6 inválido no MUSDB 7 s**: precisa de execução correta (modelo/
   precisão/clipe) antes de ser régua.
3. **SI-SDR** (o número do paper) no SCNet 4 e no MIMO; o SDR já medido.
4. **Holdout** com mais músicas anotadas (o IC de 9 não é o catálogo).
5. **Desktop** Mel/MIMO: integração + **hospedagem** (ADR-0027), pós-R1.
6. **Mobile**: o “só voz” de qualidade não cabe; o SCNet é preview/gate.

## 7. Onde está cada coisa

- **Decisão e WER**: [ADR-0031](../adr/0031-separador-de-vocal-bs-roformer.md);
  [WER com verdade](2026-12-07-wer-com-verdade-11-letras.md).
- **Pesquisa (MIMO/SCNet/Qwen3)**: [revisão](2026-12-07-revisao-pesquisa-mimo-scnet-qwen3asr.md);
  [plano](2026-12-07-transcricao-musical-pesquisa-e-plano.md).
- **MIMO (ONNX, borda, desktop)**: [MIMO](2026-12-08-mimo-desktop-e-borda.md).
- **Gate e ad-libs**: [gate](2026-12-08-gate-vocal-instrumental-e-adlib.md).
- **Escuta**: [teste cego](2026-12-08-teste-cego-so-voz.md).
- **Instrumentos (SDR/Demucs)**: [spike](2026-12-08-spike-separador-instrumentos.md).
- **Idioma**: [p_min](2026-12-08-idioma-por-musica-pmin.md).
- **Sessão**: [aprendizados](2026-12-08-sessao-aprendizados.md).
- **Skills**: `teste-cego-de-audio`, `gate-vocal-e-instrumental`,
  `separador-onnx-em-rust`, `captura-e-extracao-de-instrumentos`.
- **Memória/pesos/importação**: ADR-0027 (hash/origem), ADR-0028 (4 GB),
  ADR-0029 (pacote de stems).
