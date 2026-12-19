# Experimento: notas de violão de aço extraídas e calibração do detalhe nylon×aço (2026-12-19)

**Status:** material extraído (1.919 notas de um lote local de 41 gravações solo de violão de aço); **o experimento não resolveu** a separação nylon×aço nem a calibração sem falsos positivos. **Decisão do dono:** sem alterações — motor, modelos, limiar 0,45 e assets mantidos; nylon e aço seguem como **violão** na taxonomia pública (ADR-0019).

## Material (fora do repositório, não versionado)

- Lote local de **41 gravações solo de violão de aço** (material próprio); nenhuma gravação, obra ou artista é identificada neste documento.
- Extração na linha do nylon: 22.050 Hz mono, onsets `librosa.onset_detect` (backtrack, ≥0,12 s), YIN 65,4–1568 Hz a ≤55 cents, gate harmônico ≥0,25, D2–C6, fade 5 ms + 0,40 s de silêncio, máximo 160 notas por gravação.
- **1.919 WAVs** `aco_<NOTA>_<seq>.wav` (31 notas distintas), com tabela/resumo e dois conjuntos de features: **cortes** (1.968 notas pelo `tabela_residuo`, com o pico da gravação no manifesto) e **onsets no original** (1.919 notas no contexto do arquivo completo, pelo `tabela_onsets` temporário, removido do repo). Material derivado arquivado fora do repositório.

## Característica medida

Medianas das features: aço original b0 **−611**, b10 **2,5**, b40 **1.268**; nylon original b0 **−689**, b10 **3,5**, b40 **901**; cortes de aço b0 **−955**, b10 **−0,3**, b40 **339**; onsets no original b0 **−472**, b10 **−0,8**, b40 **1.243**. Os cortes repetem o desvio de distribuição já observado no nylon; nem o pico da fonte os coloca na distribuição do pipeline real.

## Experimento (detalhe binário aço×nylon, GB 200/depth3/lr0.05, 50 features)

Treino OOF por grupo, 5 partições independentes de grupos; avaliação nas gravações originais dos grupos deixados de fora; **conjunto externo de 15 grupos** (treino sem eles). Base = tabela de features dos originais.

| treino | agregação | pior máx. aço (5 partições) | nylon OOF ≥0,45/≥0,50 | externo ≥0,45/≥0,50 |
|---|---|---:|---|---|
| base (original) | q25 | **0,706** | 23–26/30 / 22–26/30 | **9/15** / 7/15 |
| base | median | 0,903 | 28–30/30 / 28–29/30 | 13/15 / 13/15 |
| base | mean | 0,756 | 28–30/30 / 27–29/30 | 13/15 / 13/15 |
| + cortes de aço | q25 | **0,765** (pior) | 25–27/30 / 24–26/30 | 10/15 / 9/15 |
| + cortes de aço | median | 0,925 (pior) | 29–30/30 / 28–30/30 | 14/15 / 13/15 |
| + onsets no original | q25 | **0,493** (melhor) | 22–25/30 / 22–24/30 | **4/15** / 4/15 |
| + onsets no original | median | 0,844 | 26–29/30 / 26–28/30 | 13/15 / 9/15 |
| + onsets no original | mean | 0,683 | 27–30/30 / 26–28/30 | 12/15 / 11/15 |

Os cortes de aço pioraram o limiar de zero FP em aço (pior máximo 0,765 × 0,706) e não melhoraram o conjunto externo de forma robusta. Os onsets no contexto original reduziram o pior máximo de aço para 0,493 (q25), mas o conjunto externo caiu para **4/15**; com fatores de peso 0,1/0,25/0,5/1,0/2,0 para as linhas extras, nenhuma combinação manteve zero FP robusto com recall externo ≥ base (q25 externo 3–6/15; median 8–12/15 com máximo de aço ainda 0,7–0,83). O mesmo vale para mean.

**Conclusão técnica:** extrair notas de aço do lote local não resolve o problema. O limite é a sobreposição de features aço×nylon no pipeline do arquivo inteiro, não a falta de notas isoladas de aço; o material extraído fica arquivado fora do repositório, sem entrar nos modelos do app.

## Decisão (2026-12-19)

O dono decidiu **encerrar o assunto sem alterações**: o motor permanece o mesmo, limiar de detalhe **0,45** e assets inalterados; nylon e aço são identificados como **violão** na taxonomia pública (ADR-0019). O assunto de calibração/detalhe aço×nylon não é mais frente aberta.
