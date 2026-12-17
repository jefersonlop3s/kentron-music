# Grade rítmica: nível, 6 batidas, confiança e partitura polifônica (2026-12-17)

Três frentes fechadas no mesmo dia depois da rodada 2 da ADR-0042: nível
(tempo/nível) e 6 batidas na `GradeRitmica`; um sinal de confiança medido com
LOO; e a integração da notação polifônica (ADR-0041) na ponte e na
`ScorePage`, com a confiança por nota medida. O golden set continua sendo o
Harmonix pop (26 faixas com áudio local); o golden gospel/worship segue como
dependência aberta para sábado (2026-12-19).

## 1. Nível do tempo e 6 batidas na `GradeRitmica`

### Nível

`grade_ritmica` passou a testar, além do BPM de entrada e do pico de
autocorrelação, as razões racionais do período `{1/2, 2/3, 3/4, 1, 4/3, 3/2, 2}`
na faixa de BPM 70–190 (a mesma do `estimate_tempo`). O candidato é pontuado
pela média do acento na grade (depois refinado em período e fase):

- candidato **mais rápido** (BPM maior) precisa explicar ≥ **7,5%** mais que o
  BPM de entrada;
- candidato **mais lento** precisa explicar ≥ **10%** mais **e** capturar mais
  acento **no total** (`média / período`) que a base — um período lento que só
  amostra os tempos fortes e pula batidas com som não vence (foi o que derrubou
  o 6/8 sintético para 75 BPM numa rodada intermediária);
- **oitava rápida** (razão 1/2): vence mesmo com média até 5% menor se a
  autocorrelação normalizada no período rápido for ≥5% maior que no lento
  (`0067_deep`, 83,3→166,7 BPM);
- quando um candidato vence, a curva local herda o período refinado dele (janela
  local de ±20%); em `0113` a autocorrelação do pulso no período de 96 BPM é
  fraca/negativa (padrão alternado), então a curva local protegida mantém a
  referência em vez de deixar a janela curta voltar ao harmônico.

**Medido no golden (BPM mediano dentro de ±5% do período anotado):** v2
**23/26** → v7 **26/26**. Casos corrigidos: `0067_deep` 83,4→**166,7** BPM;
`0113_giveituptome` 129,2→**95,7** BPM; `0868_puton` 92,3→**136,0** BPM.
(`0276_texasflood` já tinha o nível certo; o erro dele era o compasso.)

### 6 batidas (6|4 e 6|8)

`GradeRitmica` passou a usar `COMPASSOS_GRADE = [2, 3, 4, 5, 6]`. O 5 e o 6 só
vencem com margem ≥ `MARGEM_MINIMA` sobre o melhor outro; o teste sintético
`grade_ritmica_le_seis_oito_com_seis_batidas_por_compasso` cobre um 6/8 a 150
BPM com downbeats no tempo 1 da barra de 2,4 s. Correções no golden:

- `0362_crazygirl` (6|8): 3→**6** batidas, downbeat F 0,32→**0,44** (batida
  0,85, tatum 0,90);
- `0276_texasflood` (6|4): 3→**6**, downbeat 0,12→**0,18**;
- `0091_fellonblackdays` (6|4): 4→**6**, downbeat 0,04→**0,05** (batida segue
  baixa por fase/alinhamento).

**Trade-off declarado:** o 6 também venceu em `0071_dirtypool` (3/4, downbeat
0,00→0,25 por acidente de fase) e `0751_inlovewithagirl` (4/4, downbeat
0,27→0,17). A distinção 6/4×3/4 e 6/8×3/4 exige uma âncora de barra (harmonia
ou bumbo×caixa) que a grade ainda não usa; a alternativa de forçar um limiar
absoluto de acento só para `0751` seria ajuste ao golden e foi recusada.

### Golden alinhado: o que o número fixo mostra e o que a defasagem residual esconde

Com a referência alinhada pelo croma (o instrumento independente da rodada 2):
batida F **0,60**, downbeat F **0,29**, tatum derivado **0,84** (v2:
0,61/0,29/0,83). O BPM melhorou 23→26/26, mas a batida F fixa não subiu porque
o alinhamento de croma tem erro residual de fase ~0,1–0,2 s em parte das
faixas, maior que a tolerância de ±70 ms do evento:

- em `0113`, o primeiro som do arquivo está em 3,982 s; o período anotado é
  0,625 s e a fase prevista (0,232 s) coincide com `3,982 mod 0,625`; o croma
  deslocou a referência para uma fase 0,12 s depois;
- em `0868`, após os primeiros 30 s a grade acompanha o pulso com defasagem
  constante de ~0,17–0,19 s contra a referência de croma (o primeiro som está
  em 1,206 s, fase 0,334 s do período 0,436 s), o que zera a batida F fixa.

**Diagnóstico declarado (não é a métrica principal):** procurando uma
defasagem residual ótima de ±0,25 s por faixa, a batida F média passa de
**0,715** (v2) para **0,768** (v7), com `0113` 0,31→**0,99**, `0868`
0,37→**0,92** e `0067` 0,29→**0,43**. Isso não altera o `grade_alinhamento_croma.json`:
usar o detector para alinhar a referência seria circular (regra 23 de
`medicao-sem-autoengano`). O caminho limpo é o DTW oficial do Harmonix (áudio
original não distribuído) ou uma âncora de fase independente — e o downbeat
segue limitado pela ambiguidade de qual tempo da barra o croma marca.

## 2. Confiança da grade: o sinal tem skill; a probabilidade ainda não

`GradeRitmica` ganhou campos de evidência (`forca_pulso`, `desvio_periodo_relativo`,
`estabilidade_periodo`, `margem_nivel`, `coerencia_bumbo_caixa`,
`fase_bumbo_coincide`, `margem_fase_bumbo`, `escores_por_compasso`) e
`tools/bench/avaliar_confianca_grade.py` mede cada candidato no golden v7
(26 faixas, 11.637 batidas previstas; AUC ponderada por batida e Platt 1D em
**LOO por faixa**, com coeficiente forçado à direção esperada — um sinal com
AUC invertida não vira confiança por negativar o coeficiente).

| sinal | AUC | LOO-AUC | LOO skill (Brier) | LOO ECE | leitura |
|---|---:|---:|---:|---:|---|
| produto antigo `forca × margem` | 0,416 | — | — (Brier 0,528 × 0,243, skill −1,17) | 0,528 | retratado: a margem de compasso tem relação inversa com acerto de batida e destruía o sinal |
| `forca_pulso` (**novo `confianca`**) | **0,668** | **0,639** | **+0,063** | 0,113 | único com skill LOO positivo; adotado como escore bruto |
| `estabilidade_periodo` | 0,665 | 0,470 | −0,022 | 0,106 | discrimina univariado, não calibra em LOO |
| `acordo_bpm_hint` | 0,672 | 0,439 | −0,002 | 0,054 | não usado: é o mesmo estimador de `tempo.bpm` e penaliza as correções de nível |
| `margem_compasso` / `escore_compasso` | 0,335 / 0,301 | 0,154 | −0,033 | 0,091 | AUC invertida: não são sinal de batida |
| `margem_nivel` / `coerencia_bumbo_caixa` / `margem_fase_bumbo` | 0,48 / 0,53 / 0,38 | — | ≤0 | — | sem discriminação de batida neste golden |

**O que mudou no relatório:** `confianca` deixou de ser `forca × margem` e
passou a ser `forca_pulso` (0–1, escore bruto, não probabilidade). No golden
v7 a régua mede **taxa-base 0,58, Brier 0,234 (base 0,243, skill +0,04), ECE
0,126, AUC 0,668**; em LOO por faixa o Platt dá Brier 0,228, skill +0,063,
AUC 0,639. **A calibração probabilística continua bloqueada:** o ECE ainda é
alto, a distribuição tem uma faixa larga e n=26 é pop ocidental; a próxima
medição é no golden gospel/worship de sábado. O corte `confiavel()` continua
sendo pela margem do compasso (`margem_compasso ≥ MARGEM_MINIMA`), não pela
`confianca` — o corte de margem também não separa batida (17/26 confiáveis:
batida 0,56; 9 fracas: 0,68).

## 3. Notação polifônica (ADR-0041): confiança por nota e integração na `ScorePage`

### Confiança por nota (amplitude) no gabarito próprio

`medir_polifonia --confianca` mediu a amplitude média das notas previstas
contra o casamento com a verdade nos quatro gabaritos de amostras reais de
piano do SampleTank (perfil medido: ataque 0,7, quadro 0,3, sem melodia trick):

| gabarito | notas | F1 (todas) | AUC da amplitude (TP × FP) | skill Brier | ECE | F1 com filtro amplitude ≥0,5 | precisão/recall (≥0,5) |
|---|---:|---:|---:|---:|---:|---:|---|
| A 5/4 | 34 previstas, 27 TP | 0,871 | **0,836** | +0,07 | 0,140 | 0,862 | 0,833 / 0,893 |
| B 4/4 | 52 previstas, 38 TP | 0,826 | **0,814** | +0,12 | 0,145 | 0,840 | 0,829 / 0,850 |
| C isoladas | 24 previstas, 18 TP | 0,818 | **0,935** | +0,46 | 0,226 | 0,923 | 0,947 / 0,900 |
| D 5/4 + ruído | 56 previstas, 43 TP | 0,804 | **0,662** | −0,15 | 0,189 | 0,703 | 0,800 / 0,627 |

A amplitude **discrimina** (AUC 0,66–0,94) mas **não é probabilidade
calibrada**: o Brier piora na peça D e o ECE fica em 0,14–0,23, porque o
gabarito é de amostras encadeadas, não performance humana/mix. O limiar 0,5
não serve como filtro universal (em D derruba F1 0,80→0,70 por perder
revocação); portanto a nota ganha de `notacao::montar_partitura_polifonica`
fica na partitura e as notas com amplitude < `AMPLITUDE_BAIXA_CONFIANCA` (0,5)
são **contadas e marcadas** (`notas_baixa_confianca`), não filtradas. A
calibração por nota em performance real/mix segue aberta; o gate de publicação
continua o de sanidade (`GradeContinua::confiavel`, ≥1 nota, densidade ≤10/s).

### Ponte, peso e `ScorePage`

- **Ponte FFI** (`crates/kentron_ffi/src/bridge.rs`): `notacao_polifonica_da_analise(base_dir, caminho, titulo)`
  (peso em `<biblioteca>/modelos/basic_pitch/nmp.onnx`, sha256 conferido antes
  da inferência; abstém com erro legível sem grade/notas/peso);
  `informacoes_peso_polifonico(base_dir)` e `instalar_peso_polifonico(base_dir, arquivo)`
  (confere o sha256 e promove o `.part` atomicamente, como os pesos do
  separador). `NotacaoResumo` ganhou `notas_baixa_confianca` e `polifonica`;
  bindings FRB 2.13.0 regenerados.
- **Peso**: distribuição por download da origem oficial pinada (commit
  `dfb20ef5`), 230.444 bytes, conferido no Rust; o app não empacota o peso no
  git. Em `apps/kentron_app/lib/src/stage/pesos_da_polifonia.dart` o download
  reusa o mecanismo de `baixarEInstalarPesos` (Range, `.part`, promoção).
- **`ScorePage`**: botão **Partitura polifônica (piano)** — também visível
  quando a notação legada abstém (o caso do solo de piano), com estado de
  carregamento, abstenção legível e contador de notas de baixa confiança;
  alterna de volta para **Cifra e baixo**. Strings novas nos três ARBs
  (`scorePolyphonic*`, `scoreShowBassChart`), `check_arb` e `gen-l10n` verdes.
- **Auditoria de segurança:** ponte nova auditada em
  `docs/audit/2026-12-17-polifonia-e-confianca.pdf` (0 crítico/alto/médio;
  o caminho do peso é fixo sob a biblioteca, o hash é a fronteira de
  integridade e o downloader não decide validade).

**Limites que continuam:** a acurácia das notas no áudio real **não** tem
gabarito (só as 4 peças de amostras, F1 médio 0,83); o tempo variável não é
escrito no MusicXML (BPM mediano), notas cortadas não geram ligaduras e o
*Take Five* real segue diagnóstico (224 compassos de 5/4, 2.450 notas, 704
baixa confiança); o peso baixa no primeiro toque (offline puro só depois de
instalado); a calibração por nota e a confiança da grade dependem do golden
gospel/worship e de mais material real.

## Provas desta rodada

- `cargo test -p mir_engine`: **319** (2 ignorados) — inclui os testes novos
  `grade_ritmica_le_seis_oito_com_seis_batidas_por_compasso` e os testes
  existentes de fase/nível/cozinha/aceleração.
- `cargo test -p kentron_ffi`: **210** (1 ignorado) — inclui os testes do peso
  polifônico (hash errado, ausência, instalação real condicional).
- Flutter: **861 verdes (5 pulados)**, 6 novos (3 de tela, 1 da ponte real,
  2 do downloader); `flutter analyze` sem achados.
- `tools/regua_grade.py --autoteste` 17 checagens; `tools/bench/avaliar_confianca_grade.py`
  e `medir_polifonia --confianca` reproduzem as tabelas acima.
- `flutter_rust_bridge_codegen` 2.13.0, `cargo fmt --all`, clippy
  `-D warnings`, `check_arb`, `verificar_l10n`, `verificar_refs`,
  `verificar_adr` e `documentation.py check`.

**Atualização da etapa 2 (2026-12-17):** a confiança por nota foi refinada com
features de ataque/pico/preenchimento: o ataque (limiar do perfil medido 0,70→
**0,75**) melhora o F1 das quatro peças (0,900/0,874/0,837/0,843) e tem uma
AUC LOO de 0,825 com skill Brier +0,273, contra 0,732/−0,024 da amplitude; a
marcação `notas_baixa_confianca` passou a usar ataque < 0,80. Ver
[etapa 2](2026-12-17-etapa-2-cifras-nota-batida-e-e2e.md). A tabela de
amplitude acima fica como histórico da medição anterior.
