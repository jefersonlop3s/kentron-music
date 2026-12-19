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
