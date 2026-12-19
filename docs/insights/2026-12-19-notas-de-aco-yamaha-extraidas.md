# Notas de violão de aço (Yamaha) extraídas e experimento de calibração (2026-12-19)

**Status:** material extraído (1.919 notas de 41 gravações Yamaha); **o experimento não resolveu** a separação nylon×aço nem a calibração sem falsos positivos. Modelos/limiar 0,45 do app mantidos.

## Material (fora do repositório)

- Fontes: **41 gravações solo de violão de aço Yamaha** em `~/Music/kentron-amostras/validacao-violaos/violao_aco/` (demos L/FG/CSF/TransAcoustic). As 16 capturas `violao_capturas` não entraram neste lote (não são identificadas como Yamaha; o lote pedido é Yamaha).
- Extração na mesma linha do nylon (`extrair_aco.py`, `/private/tmp/extrair_aco.py` copiado para a saída): 22.050 Hz mono, onsets `librosa.onset_detect` (backtrack, ≥0,12 s), YIN 65,4–1568 Hz a ≤55 cents, gate harmônico ≥0,25, D2–C6, fade 5 ms + 0,40 s de silêncio, máximo 160 notas/fonte.
- Saída em `~/Music/kentron-amostras/aco_notas/`: **1.919 WAVs** `aco_<NOTA>_<seq>.wav` (31 notas distintas), `tabela.tsv` (nota, MIDI, fonte, origem, início, duração, pico, confiança), `resumo_notas.tsv`, `manifest_cortes.tsv`, `features_cortes.tsv` (1.968 notas pelo `tabela_residuo`, `pico` da fonte no manifesto) e `features_onsets_originais.tsv` (1.919 notas com features calculadas **no contexto do arquivo original** nos onsets extraídos, via `tabela_onsets` temporário, removido do repo). Scripts dos experimentos também estão em `aco_notas/`.

## Feature de corte não é feature do app

Medianas comparadas: `orig_aco` b0 **−611**, b10 **2,5**, b40 **1.268**; `orig_nylon` b0 −689, b10 3,5, b40 901; **cortes de aço** b0 **−955**, b10 **−0,3**, b40 **339**; **onsets no arquivo original** b0 **−472**, b10 **−0,8**, b40 **1.243**. Os cortes repetem o desvio de distribuição já visto no nylon; mesmo com pico da fonte, b0/b10/b40 ficam fora da distribuição do pipeline real.

## Experimento (detalhe binário aço×nylon, GB 200/depth3/lr0.05, 50 features)

Treino OOF por grupo, 5 partições independentes de grupos; avaliação nas **gravações originais** dos grupos deixados de fora; Ana externa (treino sem os 15). Base = `tabela_e002_originais.tsv`.

| treino | agregação | pior máx. aço nas 5 partições | nylon OOF ≥0,45/≥0,50 (faixa) | Ana externa ≥0,45/≥0,50 |
|---|---|---:|---|---|
| base (original) | q25 | **0,706** | 23–26 / 22–26 | **9/15** / 7/15 |
| base | median | 0,903 | 28–30 / 28–29 | 13/15 / 13/15 |
| base | mean | 0,756 | 28–30 / 27–29 | 13/15 / 13/15 |
| + cortes de aço | q25 | **0,765** (pior) | 25–27 / 24–26 | 10/15 / 9/15 |
| + cortes de aço | median | 0,925 (pior) | 29–30 / 28–30 | 14/15 / 13/15 |
| + onsets no original | q25 | **0,493** (melhor) | 22–25 / 22–24 | **4/15** / 4/15 |
| + onsets no original | median | 0,844 | 26–29 / 26–28 | 13/15 / 9/15 |
| + onsets no original | mean | 0,683 | 27–30 / 26–28 | 12/15 / 11/15 |

Os cortes de aço pioraram o limiar de zero FP em aço (pior máximo 0,765 × 0,706) e não melhoraram a Ana de forma robusta. Os onsets no contexto original reduziram o pior máximo de aço para 0,493 (q25), mas a Ana externa caiu para **4/15** (os escores de nylon/aço deslocam); com fatores de peso 0,1/0,25/0,5/1,0/2,0 para as linhas extras, nenhuma combinação manteve zero FP robusto e recall externo ≥ base (q25 Ana 3–6/15; median Ana 8–12/15 com máximo de aço ainda 0,7–0,83). O mesmo vale para `mean`: não há regra que separe com margem sem sacrificar a Ana.

**Conclusão:** a ideia de extrair notas de aço da Yamaha não resolve o problema. O limite continua sendo a sobreposição de features aço×nylon no pipeline do arquivo inteiro, não a falta de notas isoladas de aço; o material extraído fica como corpus de análise externo, sem entrar nos modelos do app. **Mantidos limiar 0,45 e assets.**
