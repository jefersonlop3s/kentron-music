# Validação do retreino de nylon nos arquivos originais (2026-12-18)

**Status:** validação concluída — **o retreino treinado nos cortes NÃO transfere para os arquivos originais** (nylon 4/30 grupos; 80,00% 4-class); **não adotar** esses modelos. Se houver retreino futuro, as features têm de sair do **pipeline do app aplicado ao arquivo inteiro** (tabela `tabela_e002_originais.tsv` já extraída), não dos cortes.

## Material extraído (fora do repositório)

- Manifesto dos 140 grupos → arquivos originais: `~/Music/kentron-amostras/validacao-originais/e002_orig_manifest.tsv` (57 aço, 30 electric, 30 nylon, 23 piano; todos existem).
- Features pelo `tabela_residuo` (mesmo pipeline do app: `notas_isoladas` + 55 features, pico do arquivo inteiro): `~/Music/kentron-amostras/validacao-originais/tabela_e002_originais.tsv` — **5.710 notas / 140 grupos** (nylon 1.784 notas em 30 fontes; antes, nos cortes, 2.133). As 3.926 linhas de aço/electric/piano são **idênticas** às da `tabela_e002_corrigida.tsv` (sanidade do extrator); toda a diferença é o nylon (original × corte).
- Script/resultado: `validar_nylon_originais.py`, `validacao_nylon_originais.json` no mesmo diretório. Treino: RF 80 árvores, seed 42, `StandardScaler`, peso `1/(classe×oitava)`, GroupKFold(5) por grupo/gravação. A reprodução da OOF na `tabela_e002_corrigida.tsv` deu 138/140 (98,57%) no 4-class de grupo, como antes.

## Resultados (decisão por grupo/gravação)

| experimento (features) | 4-class grupo | recall por classe | binário grupo | nota 4-class |
|---|---:|---|---:|---:|
| **transferência** treino em cortes/corrigida → teste originais (50) | **80,00% (112/140)** | aço 56/57 · electric 30/30 · **nylon 4/30** · piano 22/23 | 94,29% (132/140) | 65,45% |
| **transferência** (55) | **80,00% (112/140)** | aço 56/57 · electric 30/30 · **nylon 4/30** · piano 22/23 | 96,43% (135/140) | 66,92% |
| **OOF direto nos originais** (50) | **92,14% (129/140)** | aço 49/57 · electric 30/30 · **nylon 28/30** · piano 22/23 | 97,86% (137/140) | 81,96% |
| **OOF direto nos originais** (55) | **93,57% (131/140)** | aço 50/57 · electric 30/30 · **nylon 29/30** · piano 22/23 | 97,86% (137/140) | 83,13% |
| app ONNX atual (50, sem retreino; **não é OOF desta tabela**) | 87,14% (122/140) | aço 47/57 · electric 28/30 · nylon 24/30 · piano 23/23 | 99,29% (139/140) | 92,77% |

**Nylon no teste nos originais (transferência, 50 ou 55):** `validação` 0/14, `ana_corte` 4/15, `ilona_nylon` 0/1; confusão 4 nylon, 14→aço, 12→piano. **No OOF direto nos originais (50):** `ana_corte` 15/15, `ilona` 1/1, `validação` 12/14 (1→piano, 1→aço); com 55: `validação` 13/14. Contra o aço (nylon×aço): transferência 60/87; OOF original 50 77/87, 55 79/87; ONNX atual 71/87.

## Por que a transferência falha (causa medida)

Os cortes de nylon não são a mesma distribuição do arquivo inteiro no pipeline: comparando as features dos cortes (`corrigida`) com as originais do mesmo grupo, a mediana de `b0` é **−1.000 vs −689**, `b40` **417 vs 1.069**, `r_cauda` **0,042 vs 1,355**; o pico do corte contra o pico da fonte chega a 3,3× (ex.: `violao_nylon_00_01` 0,226 vs 0,752). O modelo aprendeu atalhos do recorte/segmento isolado, e quando vê o arquivo inteiro manda nylon para aço/piano. Logo o 30/30 anterior **só valia no corpus de cortes** e não autoriza trocar modelos.

## Leitura honesta

- **Não adotar** o retreino dos cortes nem o bloco de resíduo: 55 vs 50 nos originais muda só 1 grupo (129→131, nylon 28/30→29/30; nota +1,17 p.p.) e piora o binário/notas frente ao ONNX atual; é sinal pequeno para uma única partição de 5 folds.
- O ONNX atual **não pode ser comparado como OOF** nesta tabela (pode ter visto essas fontes no treino de 2026-12-13); seus 87,14%/24-30 servem só de diagnóstico.
- O caminho correto de qualquer retreino é: usar `tabela_e002_originais.tsv` (features do pipeline do app sobre o arquivo inteiro), treinar/exportar modelo com o mesmo protocolo OOF por grupo, validar no formato do app (gate de mix/registro, `agregar_com_gate`, calibração) e só então trocar assets com auditoria. A tabela e o script ficam fora do repo.


## Candidato ONNX no pipeline do arquivo inteiro (2026-12-18)

Depois da falha de transferência, foi treinado/exportado um **candidato ONNX** com a receita do app sobre `tabela_e002_originais.tsv` (50 features): 4-class = RF 80, `max_depth=12`, `min_samples_leaf=5`, `StandardScaler` global, `sample_weight=1/(classe×oitava)`; binário piano×corda = RF 120, `min_samples_leaf=1`, mesmo scaler/peso. ONNX gerado com `Scaler → TreeEnsembleClassifier`, entrada `raw_features [None,50]`, saída `probabilities` (paridade sklearn×ONNX ~2e-7), em modelos por fold OOF (`fold0..4`), final e `sem_ana` (treinado sem os 15 grupos Ana). Arquivos/scripts/avaliações em `~/Music/kentron-amostras/candidato-nylon/`.

Validação no **formato exato do app** (`notas_isoladas` + features + gate 55 Hz + `agregar_com_gate` + pública 0,50/0,45 + caixa do DI), por grupo:

| métrica | candidato OOF (140) | ONNX atual (diagnóstico, 140) |
|---|---:|---:|
| público correto | **136/140 (97,14%)** | 134/140 (95,71%) |
| erros públicos | 1 nylon→piano · 2 piano→violão · 1 elétrica→indefinido | 2 aço→indefinido · 3 elétrica→indefinido · 1 elétrica→piano |
| detalhe nylon correto | **23/30** (7 absteve) | 22/30 (8 absteve) |
| falso detalhe nylon em aço | **5** | **0** |
| detalhe nylon por origem | validação 9/14 · Ana 13/15 · Ilona 1/1 | validação 14/14 · Ana 7/15 · Ilona 1/1 |
| 4-class grupo (Python OOF) | 92,14% (129/140; nylon 28/30) | 87,14% (122/140; nylon 24/30; não OOF) |
| binário grupo (Python) | 97,86% (137/140) | 99,29% (139/140; não OOF) |

**Teste externo estrito (Ana, 15 grupos, treino sem nenhum deles):** candidato no app **14/15 público** (1 piano) e detalhe nylon **6/15** (2→aço detalhe, 7 abstêm); ONNX atual **15/15 público** e detalhe nylon **7/15** (8 abstêm). O candidato não supera o atual no único conjunto externo limpo.

**Decisão: não adotar o candidato; assets do app inalterados.** O público sobe 2 grupos no OOF, mas ganha 5 falsos `nylon` no detalhe em aço, perde detalhe na validação (14/14 → 9/14), piora o externo Ana e o binário; a calibração pública (`W/B` fixos) não foi refeita para o candidato. Antes de qualquer troca de asset seria preciso outro candidato com detalhe nylon×aço sem falsos positivos em aço, binário ≥ atual, calibração refeita e validação externa; a tabela/ONNX ficam como material de trabalho fora do repo.


## Iteração de calibração do detalhe nylon×aço (2026-12-18, após o candidato)

O dono autorizou prosseguir se chegássemos a uma calibração boa, **sem falsos positivos principalmente**. Foram testados modelos de detalhe (só aço×nylon, features do arquivo inteiro, 50/55 features, RF/ExtraTrees/GradientBoosting/HistGradientBoosting, com agregação mean/median/quantis/logit) em OOF por grupo e em 5 partições independentes de grupos (para não escolher a partição que favorece o modelo). Scripts/resultados em `~/Music/kentron-amostras/candidato-nylon/calibracao-detalhe/`.

**Resultado principal:** um `GradientBoostingClassifier` (200 árvores, `max_depth=3`, `learning_rate=0.05`, `StandardScaler`, peso balanceado por classe) com agregação **percentil 25** (p25 das probabilidades por nota) parecia excelente na partição ordenada: limiar 0,45 → **28/30 nylon**, **0/57 falso nylon em aço**, Ana externo **9/15**. Mas em 5 partições diferentes de grupos, os grupos de aço curtos e difíceis (`violao_aco_49_63`, `30_37`, `32_39`, `34_41`, `36_43`, 13–20 notas) sobem a p25 **0,46–0,71**; no limiar 0,45 aparecem **1–4 falsos positivos em aço** por partição e, para garantir zero FP em todas as partições, o limiar teria de ser ~0,706 (recall só **16–19/30**, Ana 4/15). Com regra extra “pelo menos 20 notas no grupo” e limiar **0,50** fica **0 FP nas 5 partições** com **22–25/30** nylon OOF e **7/15** Ana — empata com o ONNX atual, sem ganho que justifique um terceiro modelo. RF/ET/55 features e mean/median não melhoraram a robustez; 55 features piorou (max aço até 0,75).

**Sensibilidade do ONNX atual (modelo em produção, diagnóstico):**

| limiar de detalhe | nylon detalhe (30) | Ana externa (15) | validação (14) | falso nylon em aço (57; máx. em aço = 0,339 nas 16 capturas externas) |
|---|---:|---:|---:|---:|
| 0,45 (atual) | 22 | 7 | 14 | 0 |
| **0,38** | **24** | **9** | 14 | **0** (margem 0,041 sobre o máx. externo) |
| 0,35 | 25 | 10 | 14 | 0 (margem 0,011 — arriscado) |

O ganho de 0,45→0,38 melhoraria a Ana externa 7→9/15 sem FP nos 57 aço observados, mas a evidência externa de aço é só **16 capturas** (0/16; margem 0,041) e a validação de nylon é in-sample; não é prova de zero FP em aço novo. **Decisão:** manter limiar 0,45 e modelos/ativos inalterados até o dono aceitar explicitamente o risco ou haver mais aço externo; a opção 0,38 fica medida e registrada como candidata de calibração mínima.
