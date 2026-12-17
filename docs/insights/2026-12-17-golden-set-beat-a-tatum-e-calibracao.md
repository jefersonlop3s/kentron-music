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
| downbeat F | 0,14 | **0,29** |
| tatum 1/2 derivado F | 0,60 | **0,83** |

O corte `confiável` da `GradeRitmica` (margem de compasso ≥ 0,06) seleciona
**16/26**; no alinhado: batida **0,58**, downbeat **0,31**, tatum **0,84**.
Nas **10** marcadas `fraca`: batida **0,67**, downbeat **0,27**, tatum 0,82.
**15/26** têm batida F ≥ 0,50, mas só 8 delas são marcadas confiáveis — o
corte **não separa batida** e está invertido nela.

**Calibração do escore bruto (alinhado, após a rodada 2):** 11.165 batidas
previstas, taxa-base 0,61; `confianca` dá **Brier 0,556** contra **0,237 da
taxa-base** (skill **−1,35**), **ECE 0,565** e **AUC 0,497** (moeda). No cru os
números foram Brier 0,285 × 0,215, ECE 0,266 e AUC 0,476 — a conclusão é a
mesma: **o escore bruto não tem skill preditivo**. Nenhum mapeamento calibrado
(Platt/isotônica) o transforma em probabilidade confiável sem inventar
informação; a calibração probabilística fica **bloqueada** até existir um novo
sinal de confiança (ou um rastreador de batida que acerte mais).

**Comparativo legado (`Compasso`) alinhado:** gate `grade_confiavel()` aceita
6/26, com batida F **0,44** e downbeat F **0,22** nelas; médias gerais batida
0,53 e downbeat 0,30. O gate legado segue mais restritivo; no downbeat, a
`GradeRitmica` alinhada agora empata (0,30 × 0,29). A decisão de **não migrar
`notacao::transcrever`** permanece pelo dado corrigido, não pelo erro do áudio
cru.

## Rodada 2 — tempo/nível e fase pelo bumbo (2026-12-17)

**Mudanças em `crates/mir_engine/src/compasso.rs`:**

1. **Candidato do BPM de entrada por combinação:** o pico de autocorrelação
   pode cair num harmônico errado (ex.: 4:3) mesmo quando o BPM de entrada
   estava certo. `grade_ritmica` refina o período do próprio `p0` e o do pico
   de autocorrelação, pontua os dois pela média do envelope nos ataques da
   grade; se o `p0` explicar ≥5% mais, vence — e a curva local é ancorada nele
   (faixa ±20% em vez de ±38%), sem a janela curta voltar ao harmônico errado.
   Corrige `0038_bringmetolife` (126,0 → 97,5 BPM; batida 0,29 → 0,42,
   downbeat 0,08 → 0,27). Continua sem resolver os erros de nível em que o
   próprio BPM de entrada já está errado (`0067`, `0113`, `0868`, `0276`).
2. **Fase do tempo 1 pelo bumbo:** o compasso (k, margem) continua decidido
   pelo fluxo combinado, mas a fase do tempo 1 dentro do compasso escolhido
   usa o acento da banda grave (bumbo 30–120 Hz) em vez do fluxo combinado que
   soma a caixa. A caixa marca o contratempo e podia roubar a fase: `0340`
   downbeat 0,00 → 0,85, `0651` 0,00 → 0,93, `0116` 0,17 → 0,57. **Trade-off
   declarado:** `0330` (0,84 → 0,01) e `0827` (0,51 → 0,20); o downbeat médio
   sobe de 0,247 para **0,292** (~18% relativo), com batida **0,614** e tatum
   **0,835**.
3. **Teste novo:** `grade_ritmica_escolhe_tempo_1_pelo_bumbo_no_4_4` (bumbo no
   tempo 1, caixa no 2/4 → downbeats no tempo 1 da barra) e os testes de
   cozinha/aceleração local seguem verdes.

**Como ler o downbeat F:** o alinhamento de croma ancora a fase de batida,
mas não diz qual tempo da barra é o 1 quando a harmonia muda em toda batida;
o downbeat F por faixa ainda carrega essa ambiguidade (por isso `0330`/`0827`
caem mesmo com a fase pelo bumbo). A melhora agregada é o sinal usado; cada
faixa isolada não vira diagnóstico sem outra âncora de barra.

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

## Tabela por faixa (26 com áudio, alinhadas por croma — após a rodada 2)

| faixa | tau (s) | compasso anotado | batida F | downbeat F | tatum F | `confianca` | margem | confiável |
|---|---:|---:|---:|---:|---:|---:|---:|---|
| `0001_12step` | +1.10 | 4|4 | 0.20 | 0.01 | 0.84 | 0.050 | 0.131 | sim |
| `0038_bringmetolife` | +1.36 | 4|4 | 0.42 | 0.27 | 0.54 | 0.042 | 0.092 | sim |
| `0067_deep` | +0.39 | 3|4 | 0.27 | 0.09 | 0.51 | 0.002 | 0.008 | não |
| `0071_dirtypool` | +0.53 | 3|4 | 0.45 | 0.00 | 0.71 | 0.017 | 0.060 | sim |
| `0091_fellonblackdays` | +2.30 | 6|4 | 0.20 | 0.04 | 0.57 | 0.012 | 0.043 | não |
| `0113_giveituptome` | +2.24 | 4|4 | 0.25 | 0.07 | 0.54 | 0.029 | 0.057 | não |
| `0116_goodies` | +1.35 | 4|4 | 0.74 | 0.57 | 0.86 | 0.183 | 0.500 | sim |
| `0276_texasflood` | +1.83 | 6|4 | 0.44 | 0.12 | 0.82 | 0.088 | 0.308 | sim |
| `0328_youmakemefeeldc` | +0.32 | 4|4 | 0.85 | 0.05 | 0.93 | 0.033 | 0.042 | não |
| `0330_50waystosaygoodbye` | +1.27 | 4|4 | 0.86 | 0.01 | 0.95 | 0.016 | 0.025 | não |
| `0340_backintime` | +1.63 | 4|4 | 0.94 | 0.85 | 0.96 | 0.031 | 0.040 | não |
| `0342_bangpop` | +1.41 | 4|4 | 0.90 | 0.00 | 0.91 | 0.060 | 0.209 | sim |
| `0344_beautifullife` | +1.73 | 4|4 | 0.96 | 0.94 | 0.98 | 0.174 | 0.210 | sim |
| `0348_blackout` | +1.47 | 4|4 | 0.57 | 0.16 | 0.90 | 0.029 | 0.048 | não |
| `0362_crazygirl` | +1.72 | 6|8 | 0.85 | 0.32 | 0.90 | 0.028 | 0.117 | sim |
| `0368_dontwakemeup` | +1.32 | 4|4 | 0.62 | 0.01 | 0.85 | 0.019 | 0.067 | sim |
| `0383_feelsoclose` | +1.03 | 4|4 | 0.91 | 0.84 | 0.93 | 0.057 | 0.071 | sim |
| `0399_gotmygirls` | +0.12 | 4|4 | 0.92 | 0.30 | 0.94 | 0.087 | 0.127 | sim |
| `0538_you` | +0.35 | 4|4 | 0.00 | 0.00 | 0.95 | 0.095 | 0.376 | sim |
| `0565_americanhoney` | +0.56 | 4|4 | 0.39 | 0.35 | 0.87 | 0.115 | 0.334 | sim |
| `0651_doyouremember` | +0.16 | 4|4 | 0.95 | 0.93 | 0.95 | 0.025 | 0.038 | não |
| `0711_heartheartheartbreak` | +0.05 | 4|4 | 1.00 | 1.00 | 1.00 | 0.052 | 0.150 | sim |
| `0751_inlovewithagirl` | +0.77 | 4|4 | 0.94 | 0.27 | 0.95 | 0.007 | 0.018 | não |
| `0827_needyounow` | +1.91 | 4|4 | 0.89 | 0.20 | 0.95 | 0.013 | 0.023 | não |
| `0834_nosurprise` | +1.88 | 4|4 | 0.10 | 0.09 | 0.90 | 0.046 | 0.112 | sim |
| `0868_puton` | +0.65 | 4|4 | 0.35 | 0.12 | 0.49 | 0.034 | 0.072 | sim |

## Nota de atualização — rodada 3 e novo sinal de confiança (2026-12-17)

A rodada 3 da ADR-0042 corrigiu o nível do tempo por razões (BPM mediano dentro
de ±5% do anotado: **23/26 → 26/26**) e acrescentou 6 batidas
(`COMPASSOS_GRADE`). No golden alinhado pelo croma os números finais ficam
batida F **0,60**, downbeat F **0,29**, tatum derivado **0,84** (as tabelas
acima são a rodada 2, mantidas como histórico): o alinhamento de croma tem
erro residual de fase de ~0,1–0,2 s em `0113`/`0868`; o diagnóstico com
defasagem residual ótima de ±0,25 s por faixa dá batida **0,715 → 0,768**
(v2 → v7), sem realinhar a referência ao detector. O escore `confianca`
antigo (`forca × margem`) foi **retratado** na rodada 3 (AUC 0,416; Brier
0,528 × 0,243; skill −1,17; ECE 0,528) e substituído por `forca_pulso`
(AUC 0,668; Brier 0,234 × 0,243, skill +0,04; ECE 0,126; LOO por faixa AUC
0,639/skill +0,063); a calibração probabilística segue bloqueada. Detalhe
completo, 6/8, trade-offs e confiança por nota em
[2026-12-17 — nível, 6 batidas, confiança e partitura polifônica](2026-12-17-grade-nivel-seis-oito-confianca-e-partitura-polifonica.md).
