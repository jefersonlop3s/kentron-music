# Bancada de calibração harmônica (não é produto)

Script recebido do dono em 2026-12-02 para **medir** a extração harmônica por
estilo (Python/librosa/Demucs), e a análise do que adotar está em
[`docs/insights/2026-12-02-analise-do-pipeline-harmonico-por-estilo.md`](../../docs/insights/2026-12-02-analise-do-pipeline-harmonico-por-estilo.md).

**Isto não roda no app.** O produto é Rust + Flutter; o script é a bancada que
gera o relatório de incertezas e a planilha de correção para calibrar o motor.

## Dependências (venv, macOS)

```bash
python3.12 -m venv venv
./venv/bin/pip install librosa scipy soundfile    # analisar --sem-demucs
./venv/bin/pip install demucs basic-pitch openpyxl # stems, checagem por MIDI, avaliar
```

## Uso

```bash
./venv/bin/python tools/bench/pipeline.py analisar "musica.mp3" \
    --estilo gospel --sem-demucs --compassos 32 --inicio 25
./venv/bin/python tools/bench/pipeline.py avaliar planilha_corrigida.xlsx
```

Medido em 2026-12-02 (*Agnus Dei*, gospel, mix): C maior, 4/4, 136 BPM,
confiança global 0,92, primeiras barras `F | F G G Am | Am`. Com `generic`, os
mesmos acordes (o prior mudou 0% das batidas) — o prior de estilo não decide
nada nesta gravação.

## O ciclo do gabarito (mede o NOSSO motor)

O `analisar` acima mede a bancada Python. Para medir o **produto**, o gabarito
sai do nosso motor:

```bash
# 1) CSV de gabarito (você lê e edita)
python3 tools/bench/planilha.py --audio "musica.mp3" --compasso 4/4 \
    --out ~/Documents/kentron-gabaritos

# 2) edite só as colunas Corrigido (em branco = previsão correta)

# 3) CSV -> XLSX no formato do avaliador
./venv/bin/pip install openpyxl
python3 tools/bench/csv_para_xlsx.py ~/Documents/kentron-gabaritos/*.csv

# 4) avalia
./venv/bin/python tools/bench/pipeline.py avaliar ~/Documents/kentron-gabaritos/gabaritos.xlsx
```

`planilha.py` usa a grade **medida** (`inicio_s`, `periodo_s`, `compasso_s`), não o
BPM — o motor avisa quando os dois divergem em oitava (143,9 × 71,9 = 2,00 no
*Agnus Dei*). `--compasso` força a contagem quando o motor abstém.

**Limites declarados:** a fase da grade pode estar deslocada (o Agnus entra no
tempo 4 com margem 0,036); a coluna `Confiança` é a margem por trecho do motor
(0,03–0,09), então as **faixas** do avaliador só ficam úteis quando o
HMM/posteriores entrar; e os acordes saem com `5` onde a terça é fraca.

## Verdade anotada (o que mede acerto, não concordância)

`verdade.json` guarda o tom **confirmado** de cada obra (pelo dono, por cifra de
referência ou pelo ouvido). É o insumo de `medir_verdade.py` (o placar MIREX por
método) e de `calibrar_pesos.py` (a sensibilidade dos pesos).

```json
[{"slug": "<nome do JSON do mir, sem .json>", "tonica": 2, "modo": "menor",
  "fonte": "cifra Dm (Dm F G Bb C)"}]
```

- `tonica`: 0 = C, 1 = Db, 2 = D, … (a mesma convenção do motor).
- `modo`: `maior` ou `menor`.
- `fonte`: de onde veio a verdade (dono, cifra, ouvido). Não é decoração: sem a
  fonte, o registro vira opinião.

Acrescentar verdade **não exige código**: edite o JSON e rode
`python tools/bench/medir_verdade.py`. Com 20–30 tons, a calibração de pesos
deixa de ser sensibilidade e passa a ser estimativa.

## Polifonia — gabarito de notas do Basic Pitch (2026-12-16)

Gera quatro trechos com **partitura conhecida** a partir das notas isoladas
reais do WAV cromático do SampleTank (`~/Music/kentron-amostras/piano_capturas/`,
não versionado): 5/4 (28 notas), 4/4 (40), notas isoladas (20) e 5/4 com
ruído leve (51). O script grava os WAVs e os gabaritos JSON fora do repo:

```bash
python3 tools/bench/polifonia.py \
    --cromatico ~/Music/kentron-amostras/piano_capturas/sampletank_cromatico_A-1_C7_dry_2026-12-13.wav \
    --saida /tmp/gabarito-polifonia

cargo run --release -p mir_engine --example medir_polifonia -- \
    /tmp/gabarito-polifonia/a.wav /tmp/gabarito-polifonia/a.json
# acrescente --varre para varrer os limiares (ataque × quadro × melodia trick)
# ou --confianca para medir AUC/Brier/ECE e F1 por limiar de amplitude
```

`--confianca` mede a amplitude; `--exportar <json>` exporta as notas com as
features (`ataque`, `pico`, `preenchimento`, `duracao_s`, `amplitude`, acerto)
para `tools/bench/calibrar_polifonia.py --notas <dir>`, que faz a avaliação
em LOO por gabarito. Com o perfil medido em ataque **0,75** (antes 0,70), o F1
é **0,900/0,874/0,837/0,843** (A/B/C/D) e a feature **ataque** tem AUC LOO
0,825, Brier 0,106, skill **+0,273**, ECE 0,065; `amplitude` fica em
AUC 0,732/skill −0,024, `pico` −0,009, `preenchimento` −0,057 e a união das
cinco features em AUC 0,900/skill +0,330 (usa `duracao_s`, dependente da
peça; não é publicada como probabilidade). A marcação
`notas_baixa_confianca` usa **ataque < 0,80** (`ATAQUE_BAIXA_CONFIANCA`), sem
filtrar notas. A amplitude discriminava (AUC 0,836/0,814/0,935/0,662), mas
não calibrava (skill −0,15 em D).

O critério é o de transcrição do `mir_eval`: mesma altura e ataque a ≤ 50 ms,
casamento guloso pelo ataque mais próximo. Medido em 2026-12-16, o perfil
medido (`Limiares::medido`: ataque 0,7, quadro 0,3, sem `melodia_trick`) subiu
o F1 de 0,72 para 0,83 em média contra o perfil oficial (0,5/0,3/com melodia),
sobretudo por precisão; o detalhe está em `docs/PENDING.md` e no
[insight do Take Five/Harmonix](../../docs/insights/2026-12-09-harmonix-set-e-harmonyset.md) §24.

## Validação contra cifras de referência (2026-12-16)

`tools/bench/validar_cifras.py` compara o JSON do motor com uma referência
harmônica (sem letra) e imprime raiz, básico, centro, maioria e a sequência de
acordes por seção (LCS). Referências em `tools/bench/referencias/`:

- `tudo_e_teu.json` (cifras.com.br, tom G), `tudo_e_teu_cifraclub.json`
  (`Am–C` no refrão), `tudo_e_teu_banana.json` (`Am–Am`);
- `hillsong_take_it_all_youtube_estudio.json` e
  `hillsong_take_it_all_youtube_live_miami.json` (tom B; a cifra em G do
  Hillsong é a mesma com capotraste 4 e o validador aceita `--transpor 4` ou
  `"transposicao_semitons": 4` no JSON).

```bash
target/release/mir "Tudo é teu...mp3" --json > /tmp/tudo_teu.json
python3 tools/bench/validar_cifras.py \
    --referencia tools/bench/referencias/tudo_e_teu_banana.json \
    --relatorio /tmp/tudo_teu.json --tolerancia 0.3
```

O validador imprime, além de raiz/básico/centro/maioria/sequência:
**tolerante(±t)** (o alvo aparece no motor dentro de `±t` s — fronteira/
antecipação), a linha da `grade_ritmica` quando o relatório a traz e a
distribuição de `deslocamento_tatum` (push/on/late). A grade expressiva também
pode ser inspecionada sozinha:

```bash
target/release/mir "Tudo é teu...mp3" --grade-ritmica
target/release/mir "Tudo é teu...mp3" --json | python3 -c \
  'import json,sys; r=json.load(sys.stdin); print(r["grade_ritmica"])'
```

Hillsong *Take It All* (estúdio; o ao vivo usa o mesmo comando e a referência
`_live_miami`):

```bash
yt-dlp -f bestaudio -o /tmp/hillsong.m4a "https://www.youtube.com/watch?v=X2QXwm1zJ6g"
target/release/mir /tmp/hillsong.m4a --json > /tmp/hillsong.json
python3 tools/bench/validar_cifras.py \
    --referencia tools/bench/referencias/hillsong_take_it_all_youtube_estudio.json \
    --relatorio /tmp/hillsong.json
```

`--repertorio popular|classico` seleciona o perfil (ADR-0042); o padrão é
`popular` (`Report.perfil` registra qual regime rodou: `popular` usa a grade
expressiva; `classico` é explícito sem priors populares — sem grade expressiva,
sem posição/offset de tatum e sem o portão de abstenção por grave). Medido em 2026-12-16 (138,7 s de *Tudo é Teu*): básico **71,1%**
contra cifras.com.br, **76,8%** contra CifraClub e **81,7%** contra bananacifras
(centro 75,5 / 83,0 / 87,9%; sequência 82,4 / 87,1 / 90,3%; tolerante ±0,3 s
78,7 / — / 90,3%). No Hillsong *Take It All*: estúdio 58,1% básico / 73,5%
sequência; ao vivo 75,0% / 85,1%, com os coros 2–6 em 83,6–90,9% de básico.
Detalhes, referências excluídas (solo instrumental alucinado pelo ASR, pedal
de B no arranjo do estúdio) e limites no
[insight](../../docs/insights/2026-12-16-cifras-usadas-como-referencia-e-detector-de-triades.md)
e na [ADR-0042](../../docs/adr/0042-tempo-expressivo-e-repertorio-popular.md).

### Golden set beat-a-tatum do `GradeRitmica` (2026-12-17)

`tools/bench/medir_prompt_lscot.py` mede o WER de um manifesto local em quatro
braços de `--prompt` (sem prompt, instrução, `<CONTEXT>` estrutural e placeholder
vazio) no `whisper-cli`; spike 2026-12-18: o template não transfere para o modelo
zero-shot (0,220 × 0,096 sem prompt). Uso:
`python3 tools/bench/medir_prompt_lscot.py --manifest /tmp/lscot.json --model ...`.

`tools/regua_grade.py` mede o relógio expressivo contra as anotações humanas
de batida/downbeat do Harmonix Set (MIT; `tools/fixtures/harmonix/grade_golden.json`),
e roda `--autoteste` no `ci-local`. Com relatórios JSON gerados por
`scripts/medir-harmonix.sh` (áudio cortado na duração anotada; 26 das 30 faixas
têm áudio local nesta medição):

```bash
python3 tools/regua_grade.py --relatorios /tmp/harmonix-rel
python3 tools/regua_grade.py --faixa 0344_beautifullife \
    --relatorio /tmp/harmonix-rel/0344_beautifullife.json
```

`tools/regua_estrutura.py --harmonix ~/harmonixset/dataset --lote DIR` mede
fronteiras de estrutura, BPM/compasso legados **e**, quando o relatório traz
`grade_ritmica`, a segunda leitura da grade (BPM ±5% e compasso em batidas
anotadas = numerador, com margem/confiável).

A saída traz batida F, downbeat F, tatum 1/2 **derivado** (todos ±70 ms), o
comparativo do `Compasso` legado usado pela notação e a calibração medida do
escore bruto (`confianca`) contra o evento "batida prevista a ≤70 ms de uma
anotada": taxa-base, Brier, skill, ECE e AUC. **Alinhamento:** o download cru
do YouTube tem silêncio/quadro de entrada diferente do original anotado (até
~4 s); a régua aplica por padrão `grade_alinhamento_croma.json` (fase mod barra
pela inovação de croma; gerado por `alinhar_harmonix_croma.py` com
numpy+librosa, fora do `ci-local`). `--sem-alinhamento` mostra o cru. Números corrigidos (26 faixas com áudio, após a rodada 3): batida F **0,60**,
downbeat **0,29**, tatum **0,84** (cru: 0,30/0,14/0,60); o BPM mediano dentro
de ±5% do anotado ficou em **26/26** (era 23/26). O alinhamento de croma tem
erro residual de fase ~0,1–0,2 s em `0113`/`0868` (o diagnóstico com
defasagem residual ótima de ±0,25 s por faixa dá batida **0,715→0,768**, sem
realinhar a referência ao detector). **Confiança:** o produto antigo
`forca × margem` foi retratado (AUC 0,416; Brier 0,528 × 0,243; skill −1,17,
ECE 0,528) e `confianca` passou a ser `forca_pulso` — AUC **0,668**, Brier
0,234 × 0,243 (skill +0,04), ECE 0,126; a calibração probabilística continua
bloqueada. `tools/bench/avaliar_confianca_grade.py --relatorios DIR` mede em
LOO por faixa cada candidato (AUC, Brier, skill, ECE; coeficiente restrito
à direção esperada): `forca_pulso` LOO AUC 0,639/skill +0,063; a
`estabilidade_periodo` fica em −0,022 e o `acordo_bpm_hint` não entra (mesmo
estimador, pune correções). Detalhes, retratação dos casos do cru, tabela v3
e limites nos insights
[golden set](../../docs/insights/2026-12-17-golden-set-beat-a-tatum-e-calibracao.md)
e [nível/6/confiança/polifonia](../../docs/insights/2026-12-17-grade-nivel-seis-oito-confianca-e-partitura-polifonica.md).

## Timbre do baixo (2026-12-04)

`timbre_do_baixo.py` mede as features que separam o baixo do bumbo, da guitarra e
do piano: envelope harmônico (h2–h6 sobre a fundamental), HNR, flatness,
centroide, sustentação e espaçamento de onsets.

```bash
./venv/bin/python tools/bench/timbre_do_baixo.py arq1.mp3 arq2.wav ...
```

A leitura e a hipótese do gate estão em
[timbre do baixo](../../docs/insights/2026-12-04-timbre-do-baixo-as-features.md).

