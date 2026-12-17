# Golden set beat-a-tatum e calibração da confiança (2026-12-17)

**Origem:** pendências abertas da [ADR-0042](../adr/0042-tempo-expressivo-e-repertorio-popular.md)
depois de F1–F4 parcial: golden set beat-a-tatum por performance, calibração
probabilística da `GradeRitmica`, `Compasso` de notação e perfil clássico.

**O que entrou:** `tools/fixtures/harmonix/grade_golden.json` — as anotações
humanas de batida/downbeat do **Harmonix Set** (© 2019 Oriol Nieto, **MIT**)
para as **30 faixas** da seleção estratificada de `selecao.tsv` — e
`tools/regua_grade.py`, que compara `report.grade_ritmica` com essa verdade
externa e roda em `--autoteste` (15 checagens, nos dois sentidos) no
`ci-local.sh`. O áudio continua fora do repositório (regra do projeto: mede,
não embarca); nesta medição, **26 das 30** têm arquivo local e relatório
`mir --json` gerado com corte na duração anotada (`scripts/medir-harmonix.sh`).

**Definições medidas (tolerância ±70 ms, a janela padrão de batida):**

- **batida** — F-medida de `grade_ritmica.batidas_s` contra as batidas anotadas;
- **downbeat** — F-medida dos downbeats derivados do próprio
  `batidas_por_compasso`/`fase_compasso` contra as anotações `pos == 1`;
- **tatum** — a grade de subdivisão 1/2 (`batidas_s` + pontos médios) contra o
  tatum **derivado** das batidas anotadas (metade do intervalo até a próxima).
  É uma grandeza derivada do humano, não uma anotação independente; o número
  mede coerência da subdivisão, não uma segunda verdade;
- **calibração** — o evento por batida prevista é "existe batida anotada a
  ≤70 ms"; `confianca` (por faixa) é comparada com a taxa observada em faixas de
  confiança (ECE, Brier, ganho sobre a taxa-base).

## Números (26 faixas com áudio)

**Médias por performance:** batida **0,30** · downbeat **0,14** · tatum 1/2
derivado **0,60**.

O corte `confiável` da `GradeRitmica` (margem de compasso ≥ 0,06) seleciona
**15/26**; nestas, batida 0,29, downbeat 0,19, tatum 0,51. Nas **11** marcadas
`fraca`: batida 0,31, downbeat 0,06, tatum 0,71. Só **6** faixas têm batida
F ≥ 0,50 e, entre elas, apenas **3** foram marcadas confiáveis. O corte
separa um pouco o downbeat, mas **não separa batida** — e está invertido no
tatum.

**O comparativo do caminho legado do `Compasso`** (usado hoje pela notação):
apenas **6/26** passam em `grade_confiavel()`; nelas, batida F **0,22** e
downbeat F **0,01** (médias gerais: batida 0,32, downbeat 0,14). Ou seja, o
gate legado é mais restritivo e, nas faixas que aceita, os downbeats estão
quase todos deslocados.

**Calibração do escore bruto:** 11.233 batidas previstas, taxa-base 0,31;
`confianca` dá **Brier 0,285** contra **0,215 da taxa-base** (skill **−0,32**)
e **ECE 0,266**. A AUC por batida ponderada é **0,475** (< 0,50; sem
discriminação). As faixas de confiança não são monotônicas:

| faixa de `confianca` | n batidas | conf média | observado |
|---|---:|---:|---:|
| [0,00, 0,02) | 3.828 | 0,013 | 0,406 |
| [0,02, 0,05) | 3.584 | 0,033 | 0,177 |
| [0,05, 0,10) | 2.792 | 0,075 | 0,304 |
| [0,10, 0,20) | 1.029 | 0,157 | 0,473 |
| [0,20, 1,00) | 0 | — | — |

A conclusão honesta é que **o escore bruto atual não tem skill preditivo** para
acerto de batida humana; nenhum mapeamento calibrado (Platt/isotônica) o
transforma em probabilidade confiável sem inventar informação. A calibração
probabilística fica **bloqueada** até existir um novo sinal de confiança (ou
um rastreador de batida que acerte mais): o próximo passo é construir esse
sinal e revalidar neste golden set, não publicar uma probabilidade artificial.

## O que o golden set revelou do detector

1. **Fase/tempo local:** várias faixas erram por deslocamento constante ou
   meio-compasso (ex.: `0651_doyouremember` tem batida F 0,00 mas tatum
   derivado 0,99; o grid de subdivisão está certo e a fase não; `0330` tem
   batida 0,86 e downbeat 0,01). Concentrar esforço em fase/meter vale mais que
   mexer no limiar de confiança.
2. **6/8:** em `0362_crazygirl`, a `GradeRitmica` lê 3 tempos por ciclo
   enquanto a anotação tem 6 batidas por compasso (a barra do 6/8 vira metade
   da barra real); o downbeat é punido por isso. O compasso da grade precisa
   tratar o composto antes de a notação depender dela.
3. **`Compasso` de notação:** não migrar `notacao::transcrever` para a
   `GradeRitmica` agora. O gate legado aceita 6/26 com downbeat F 0,01; a
   `GradeRitmica` aceita 15/26 com downbeat F 0,19 — mais cobertura, mas ainda
   baixa, e com os problemas de fase/6-8 acima. A decisão registrada é manter a
   notação sob o gate estrito atual até a grade melhorar fase/meter; a régua
   fica pronta para medir a migração quando ela acontecer.
4. **Perfil clássico:** deixou de ser "fallback não declarado" e passou a ser um
   contrato explícito: `Report.perfil` publica o perfil, `PerfilRepertorio` tem
   `usa_priors_populares()`, e o teste
   `classico_e_explicito_sem_grade_expressiva_nem_abstencao` prova que
   `Classico` mantém o detector por template/tom, sem grade expressiva, sem
   posição/offset de tatum e sem o portão de abstenção do popular. A análise por
   partitura erudita (compasso formal, rubato alinhado à notação, polifonia)
   continua **fora de escopo** da ADR-0042 — o perfil não finge ser isso.

## Tabela por faixa (26 com áudio)

| faixa | compasso anotado | batida F | downbeat F | tatum F | `confianca` | margem | confiável |
|---|---:|---:|---:|---:|---:|---:|---|
| `0001_12step` | 4\|4 | 0,12 | 0,01 | 0,39 | 0,050 | 0,131 | sim |
| `0038_bringmetolife` | 4\|4 | 0,21 | 0,08 | 0,53 | 0,020 | 0,044 | não |
| `0067_deep` | 3\|4 | 0,27 | 0,06 | 0,53 | 0,003 | 0,013 | não |
| `0071_dirtypool` | 3\|4 | 0,28 | 0,19 | 0,75 | 0,017 | 0,060 | sim |
| `0091_fellonblackdays` | 6\|4 | 0,22 | 0,09 | 0,49 | 0,001 | 0,004 | não |
| `0113_giveituptome` | 4\|4 | 0,22 | 0,06 | 0,51 | 0,029 | 0,057 | não |
| `0116_goodies` | 4\|4 | 0,03 | 0,02 | 0,12 | 0,183 | 0,500 | sim |
| `0276_texasflood` | 6\|4 | 0,33 | 0,05 | 0,80 | 0,088 | 0,308 | sim |
| `0328_youmakemefeeldc` | 4\|4 | 0,08 | 0,00 | 0,15 | 0,033 | 0,042 | não |
| `0330_50waystosaygoodbye` | 4\|4 | 0,86 | 0,01 | 0,95 | 0,016 | 0,025 | não |
| `0340_backintime` | 4\|4 | 0,03 | 0,01 | 0,97 | 0,029 | 0,037 | não |
| `0342_bangpop` | 4\|4 | 0,03 | 0,02 | 0,05 | 0,060 | 0,209 | sim |
| `0344_beautifullife` | 4\|4 | 0,96 | 0,93 | 0,98 | 0,174 | 0,210 | sim |
| `0348_blackout` | 4\|4 | 0,57 | 0,16 | 0,90 | 0,029 | 0,048 | não |
| `0362_crazygirl` | 6\|8 | 0,07 | 0,00 | 0,89 | 0,028 | 0,117 | sim |
| `0368_dontwakemeup` | 4\|4 | 0,59 | 0,58 | 0,77 | 0,019 | 0,067 | sim |
| `0383_feelsoclose` | 4\|4 | 0,03 | 0,01 | 0,08 | 0,057 | 0,071 | sim |
| `0399_gotmygirls` | 4\|4 | 0,03 | 0,01 | 0,05 | 0,087 | 0,127 | sim |
| `0538_you` | 4\|4 | 0,41 | 0,00 | 0,41 | 0,095 | 0,376 | sim |
| `0565_americanhoney` | 4\|4 | 0,05 | 0,00 | 0,11 | 0,115 | 0,334 | sim |
| `0651_doyouremember` | 4\|4 | 0,00 | 0,00 | 0,99 | 0,025 | 0,038 | não |
| `0711_heartheartheartbreak` | 4\|4 | 0,92 | 0,90 | 0,92 | 0,052 | 0,150 | sim |
| `0751_inlovewithagirl` | 4\|4 | 0,83 | 0,22 | 0,84 | 0,007 | 0,018 | não |
| `0827_needyounow` | 4\|4 | 0,06 | 0,00 | 0,96 | 0,013 | 0,023 | não |
| `0834_nosurprise` | 4\|4 | 0,10 | 0,00 | 0,89 | 0,046 | 0,113 | sim |
| `0868_puton` | 4\|4 | 0,36 | 0,12 | 0,47 | 0,034 | 0,073 | sim |

**Leitura e limites:** o golden set é pop ocidental do Harmonix (não
gospel/CCM/free worship); a tolerância é ±70 ms e o tatum é derivado, não
anotado; 4 faixas da seleção ainda não têm áudio local. O número de 26/corte
mede o detector atual, não uma probabilidade do produto. A próxima medição
necessária é um golden set gospel/worship com anotação própria (ou o ouvido do
dono como verdade) e um sinal de confiança que separe fase/tempo corretos dos
deslocados.
