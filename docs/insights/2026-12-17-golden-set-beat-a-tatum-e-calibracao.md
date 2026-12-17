# Golden set beat-a-tatum e calibração da confiança (2026-12-17)

**Origem:** pendências abertas da [ADR-0042](../adr/0042-tempo-expressivo-e-repertorio-popular.md)
depois de F1–F4 parcial: golden set beat-a-tatum por performance, calibração
probabilística da `GradeRitmica`, `Compasso` de notação e perfil clássico.

**O que entrou:** `tools/fixtures/harmonix/grade_golden.json` — as anotações
humanas de batida/downbeat do **Harmonix Set** (© 2019 Oriol Nieto, **MIT**)
para as **30 faixas** da seleção estratificada de `selecao.tsv` — e
`tools/regua_grade.py`, que compara `report.grade_ritmica` com essa verdade
externa e roda em `--autoteste` (17 checagens, nos dois sentidos) no
`ci-local.sh`. O áudio continua fora do repositório (regra do projeto: mede,
não embarca); nesta medição, **26 das 30** têm arquivo local e relatório
`mir --json` gerado com corte na duração anotada (`scripts/medir-harmonix.sh`).

## Correção metodológica: o download cru não está alinhado ao original

O primeiro cálculo (2026-12-17, antes de corrigir o alinhamento) deu batida
F **0,30**, downbeat **0,14** e parecia mostrar erros de fase do detector. A
audição do sinal mostrou **outra causa**: os arquivos do YouTube têm
silêncio/quadro de entrada diferente do áudio original que o Harmonix anotou
(até ~4 s; `0113_giveituptome` tem 4,01 s de silêncio antes do som). Uma
batida do motor deslocada junto com o áudio parecia errada só porque a
referência continuava no tempo zero do original. O acerto de fase medido no
cru **não** é confiável.

A correção de bancada é `tools/fixtures/harmonix/grade_alinhamento_croma.json`
(gerado por `tools/bench/alinhar_harmonix_croma.py`, que precisa de
numpy+librosa no Python de bancada): procura o `tau` em `[0, barra)` que
maximiza a inovação de croma (mudança harmônica) nos downbeats anotados.
**O que corrige:** fase relativa à barra (offset do download). **O que não
corrige:** nível de beat (oitava/4:3 continua sendo erro do detector),
diferenças de edição entre YouTube e original, e não é o DTW oficial do
conjunto. A régua aplica esse alinhamento por padrão e `--sem-alinhamento`
mostra o cru para comparação.

**Retratação do que o cru dizia:** `0651_doyouremember` não tem "batida 0,00
× tatum 0,99"; com alinhamento tem **batida 0,95 / downbeat 0,00** (o beat
está certo, a fase de compasso não). `0330_50waystosaygoodbye` não tem
downbeat 0,01; tem **0,84**. `0344_beautifullife` não é caso de fase por
acaso; tem **0,96 / 0,94**. O problema de **6|8** de `0362_crazygirl`
permanece (batida 0,85 / downbeat 0,32 — a grade lê 3 tempos por ciclo contra
6 batidas por compasso da anotação).

## Números corrigidos (26 faixas com áudio; ±70 ms)

| medida | cru (sem alinhamento) | alinhado por croma (padrão) |
|---|---:|---:|
| batida F | 0,30 | **0,61** |
| downbeat F | 0,14 | **0,25** |
| tatum 1/2 derivado F | 0,60 | **0,83** |

O corte `confiável` da `GradeRitmica` (margem de compasso ≥ 0,06) seleciona
**15/26**; no alinhado: batida **0,59**, downbeat **0,28**, tatum **0,86**.
Nas **11** marcadas `fraca`: batida **0,64**, downbeat **0,20**, tatum 0,79.
**15/26** têm batida F ≥ 0,50, mas só 8 delas são marcadas confiáveis — o
corte **não separa batida** e está invertido nela.

**Calibração do escore bruto (alinhado):** 11.233 batidas previstas,
taxa-base 0,61; `confianca` dá **Brier 0,550** contra **0,239 da taxa-base**
(skill **−1,31**), **ECE 0,559** e **AUC 0,519** (praticamente moeda). No cru
os números foram Brier 0,285 × 0,215, ECE 0,266 e AUC 0,476 — a conclusão é a
mesma nos dois: **o escore bruto não tem skill preditivo**. Nenhum mapeamento
calibrado (Platt/isotônica) o transforma em probabilidade confiável sem
inventar informação; a calibração probabilística fica **bloqueada** até existir
um novo sinal de confiança (ou um rastreador de batida que acerte mais).

**Comparativo legado (`Compasso`) alinhado:** gate `grade_confiavel()` aceita
6/26, com batida F **0,44** e downbeat F **0,22** nelas; médias gerais batida
0,53 e downbeat 0,30. O gate legado segue mais restritivo e com downbeat
melhor que a `GradeRitmica` alinhada (0,30 × 0,25); a decisão de **não migrar
`notacao::transcrever`** agora permanece pelo dado corrigido, não pelo erro do
áudio cru.

## O que ainda se sustenta sobre o detector

1. **Erros de tempo/nível:** cinco faixas têm BPM de grade fora do anotado:
   `0067` 83,4 × 165 (metade), `0113` 129,2 × 96 (4/:3), `0038` 126,0 × 95
   (4:3), `0868` 92,3 × 137 (2:3) e `0276` 172,3 × 87 (dobro). Esses casos
   derrubam a batida F independentemente de fase.
2. **Fase de compasso:** beat alto com downbeat baixo em `0340` (0,94 / 0,00),
   `0342` (0,90 / 0,00), `0651` (0,95 / 0,00), `0368` (0,62 / 0,02),
   `0399` (0,92 / 0,30), `0362` (0,85 / 0,32): em parte das faixas a grade
   acerta a batida e erra qual delas é o tempo 1 (fase de compasso).
3. **6|8:** `0362_crazygirl` continua com `batidas_por_compasso = 3` contra 6
   batidas por barra da anotação; o downbeat é punido por isso.
4. **Notação e perfil clássico:** `notacao::transcrever` fica no gate legado
   (decisão medida); `PerfilRepertorio::Classico` foi explicitado
   (`Report.perfil`, `usa_priors_populares()`, teste
   `classico_e_explicito_sem_grade_expressiva_nem_abstencao`), sem virar
   analisador de partitura erudita.

**Limites:** o golden set é pop ocidental do Harmonix (não gospel/CCM/free
worship); a tolerância é ±70 ms; o tatum é derivado (não anotado); o ajuste de
alinhamento é de fase mod barra por croma e não substitui o DTW oficial;
4 faixas da seleção ainda não têm áudio local. O próximo ataque ao motor deve
usar o número **alinhado** (0,61) e começar por tempo/nível, fase de compasso e
6|8 — não pelo corte de confiança.

## Tabela por faixa (26 com áudio, alinhadas por croma)

| faixa | tau (s) | compasso anotado | batida F | downbeat F | tatum F | `confianca` | margem | confiável |
|---|---:|---:|---:|---:|---:|---:|---:|---|
| `0001_12step` | +1,10 | 4\|4 | 0,20 | 0,01 | 0,84 | 0,050 | 0,131 | sim |
| `0038_bringmetolife` | +1,36 | 4\|4 | 0,29 | 0,08 | 0,49 | 0,020 | 0,044 | não |
| `0067_deep` | +0,39 | 3\|4 | 0,27 | 0,09 | 0,51 | 0,003 | 0,013 | não |
| `0071_dirtypool` | +0,53 | 3\|4 | 0,45 | 0,00 | 0,71 | 0,017 | 0,060 | sim |
| `0091_fellonblackdays` | +2,30 | 6\|4 | 0,20 | 0,10 | 0,57 | 0,001 | 0,004 | não |
| `0113_giveituptome` | +2,24 | 4\|4 | 0,25 | 0,07 | 0,54 | 0,029 | 0,057 | não |
| `0116_goodies` | +1,35 | 4\|4 | 0,74 | 0,17 | 0,86 | 0,183 | 0,500 | sim |
| `0276_texasflood` | +1,83 | 6\|4 | 0,44 | 0,12 | 0,82 | 0,088 | 0,308 | sim |
| `0328_youmakemefeeldc` | +0,32 | 4\|4 | 0,85 | 0,05 | 0,93 | 0,033 | 0,042 | não |
| `0330_50waystosaygoodbye` | +1,27 | 4\|4 | 0,86 | 0,84 | 0,95 | 0,016 | 0,025 | não |
| `0340_backintime` | +1,63 | 4\|4 | 0,94 | 0,00 | 0,96 | 0,029 | 0,037 | não |
| `0342_bangpop` | +1,41 | 4\|4 | 0,90 | 0,00 | 0,91 | 0,060 | 0,209 | sim |
| `0344_beautifullife` | +1,73 | 4\|4 | 0,96 | 0,94 | 0,99 | 0,174 | 0,210 | sim |
| `0348_blackout` | +1,47 | 4\|4 | 0,57 | 0,16 | 0,90 | 0,029 | 0,048 | não |
| `0362_crazygirl` | +1,72 | 6\|8 | 0,85 | 0,32 | 0,90 | 0,028 | 0,117 | sim |
| `0368_dontwakemeup` | +1,32 | 4\|4 | 0,62 | 0,02 | 0,85 | 0,019 | 0,067 | sim |
| `0383_feelsoclose` | +1,03 | 4\|4 | 0,91 | 0,84 | 0,93 | 0,057 | 0,071 | sim |
| `0399_gotmygirls` | +0,12 | 4\|4 | 0,92 | 0,30 | 0,94 | 0,087 | 0,127 | sim |
| `0538_you` | +0,35 | 4\|4 | 0,00 | 0,00 | 0,95 | 0,095 | 0,376 | sim |
| `0565_americanhoney` | +0,56 | 4\|4 | 0,39 | 0,35 | 0,87 | 0,115 | 0,334 | sim |
| `0651_doyouremember` | +0,16 | 4\|4 | 0,95 | 0,00 | 0,95 | 0,025 | 0,038 | não |
| `0711_heartheartheartbreak` | +0,05 | 4\|4 | 1,00 | 1,00 | 1,00 | 0,052 | 0,150 | sim |
| `0751_inlovewithagirl` | +0,77 | 4\|4 | 0,94 | 0,27 | 0,95 | 0,007 | 0,018 | não |
| `0827_needyounow` | +1,91 | 4\|4 | 0,89 | 0,51 | 0,95 | 0,013 | 0,023 | não |
| `0834_nosurprise` | +1,88 | 4\|4 | 0,10 | 0,09 | 0,90 | 0,046 | 0,113 | sim |
| `0868_puton` | +0,65 | 4\|4 | 0,34 | 0,11 | 0,49 | 0,034 | 0,073 | sim |
