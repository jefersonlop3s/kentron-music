# Régua de andamento/compasso com `GradeRitmica` e emenda dos resíduos de R4 (2026-12-18)

Item 2 da Pesquisa do motor. A régua do Harmonix Set (`tools/regua_estrutura.py`)
media só o caminho legado (`tempo.bpm` e `compasso`), enquanto o relatório já
trazia a `GradeRitmica` (ADR-0042) como segunda leitura do mesmo áudio. O
resultado era um número que escondia o que o motor já sabia: 22/26 de BPM e
16/26 de compasso exatos no legado, contra uma grade que já lê o nível certo em
parte das faixas.

## O que entrou (`tools/regua_estrutura.py`)

- **Segunda leitura `grade`** quando o relatório traz `grade_ritmica`:
  - BPM mediano da grade contra o anotado com **±5%** (a faixa publicada da
    grade; o legado segue **±4%**) e a dobra declarada;
  - compasso da grade contra o **numerador** da anotação (`6|8` → 6, `6|4` → 6),
    que é a unidade em que a grade conta as batidas anotadas do Harmonix —
    distinta da **semínima** usada pelo compasso legado (`6|8` → 3). As duas
    unidades ficam declaradas no resultado (`unidade`);
  - `margem` e `confiável` (`margem_compasso ≥ 0,06`, o `GradeRitmica::confiavel`).
- Sem `grade_ritmica` no relatório, a régua **não imprime** a linha `grade:`
  (não inventa uma segunda medida).
- `--autoteste` passou de 36 para **45 checagens** (inclui acerto/erro de BPM e
  compasso da grade, margem fraca e ausência); `scripts/prova-regua-estrutura.sh`
  cobre a grade certa, a errada (BPM, compasso e margem) e a ausência, além do
  lote com a linha de resumo `grade (...)`.

## Medido nas 26 faixas locais (áudio cortado à `Duration`, 2026-12-18)

| leitura | BPM | compasso | observação |
|---|---|---|---|
| legado (`tempo.bpm`/`Compasso`) | **22/26** (±4%) | **16/26 exatos, nível 26/26** | erros BPM: `0113` 127,9/96, `0399` 126,4/95 e `0538` 126,4/96 (×4/3) e `0868` 91,9/137 (×2/3); 8 leituras de 2/4 em 4/4 + `0091` 2/6 e `0276` 3/6 são nível (26/26); ambiguidade declarada em 11 |
| `GradeRitmica` | **26/26** (±5%) | **23/26** | divergências de compasso: `0071` 6×3, `0348` 3×4 e `0751` 6×4; `confiável` (margem ≥ 0,06) em **17/26** |

F de fronteiras **0,35** · F batidas **0,32** · F downbeats **0,14** (inalterados
no legado; o downbeat da grade é medido por `tools/regua_grade.py`).
**Atualização (it. 3, 2026-12-18):** com a correção `t = i+1` da fronteira de
seção em `structure::segment` (um segundo de atraso), a F média de fronteiras
subiu para **0,38** nas mesmas 26 faixas; BPM, compasso, batidas, downbeats e
leitura da grade ficaram iguais.

**Correção de registro no PENDING:** `0116_goodies` não é erro de BPM (102,2/101,
ok); é leitura de 2/4 em 4/4 no compasso legado. Os erros de BPM do legado são
os quatro listados na tabela.

## Estrutura: o que foi testado e recusado

Encaixar as fronteiras estimadas no downbeat mais próximo da `GradeRitmica`
(±1, ±2, ±3 s) ou no início de barra do compasso legado (±2 s) **não** melhora
de forma material — a F média vai de **0,348** cru para **0,355–0,360** (ruído
dentro da precisão da régua). A fronteira de estrutura segue derivada da
novidade de auto-similaridade a 1 s, sem pós-processo de grade. O teto de F 0,35
com este material continua o declarado (E-002 / golden gospel de sábado).

## Take Five no binário atual (2026-12-18)

- `mir tmp/takefive/WmGFM0j-fus.wav --json`: legado `compasso` **4/4**, margem
  0,021, `metrica_instavel=true`; `grade_ritmica` **5 batidas**, margem **0,093**,
  BPM mediano **166,7**, **224 compassos** estimados.
- `mir ... --musicxml-polifonico --modelo models/weights/basic_pitch/nmp.onnx`:
  **224 compassos de 5/4**, BPM 166,7, **2130 notas** notadas de 2130 detectadas,
  0 fora da grade, 252 cortadas no compasso, 401 de baixa confiança, grade
  contínua com margem 0,157 e 17/23 blocos.

O resíduo do *Take Five* real **não é mais** o andamento/compasso da grade: é o
gate legado de notação (o `Compasso` legado segue 4/4 frágil e o
`notacao::transcrever`/`--musicxml` abstém) e a ausência de gabarito humano
para as notas do áudio real. A partitura polifônica diagnóstica existe; a
decisão de migrar a notação para a grade e de aceitar a partitura do *Take Five*
segue registrada, não forçada por esta entrega.

## Provas

- `python3 tools/regua_estrutura.py --autoteste` → **45 checagens**, todas.
- `scripts/prova-regua-estrutura.sh` → todos os casos (inclusive grade certa,
  errada e ausente) como esperado.
- Lote nas 26 faixas (`python3 tools/regua_estrutura.py --harmonix
  ~/harmonixset/dataset --lote /tmp/harmonix-rel-cur`) → resumo legado + linha
  `grade (26 faixa(s), ±5% no BPM, compasso em batidas anotadas): BPM 26/26 ·
  compasso 23/26 · confiável (margem ≥ 0.06) 17/26 · ...`.
- Take Five pelo `mir` atual (JSON e MusicXML polifônico) — números acima.
- `scripts/prova-regua-estrutura.sh` → 21 verificações verdes (o autoteste
  compõe a primeira).
- Mutações (sentido negativo): `batidas_por_compasso` trocado por semínimas
  (`numerador * 4 // denominador`) reprova o autoteste; forçar a leitura de
  grade mesmo sem `grade_ritmica` também reprova.
- `cargo test -p mir_engine` inalterado (nenhuma mudança no motor nesta fatia);
  `scripts/ci-local.sh` completo verde.

## Limites

- A grade continua com 3 divergências de compasso (`0071`/`0751` 6 em vez de
  3/4 e `0348` 3 em vez de 4, esta com margem 0,048 < 0,06 e marcada fraca); a
  resolução de 6/4×3/4 e 6/8×3/4 pede âncora de barra que este material não
  separa.
- O golden é pop ocidental; a validação gospel/worship segue dependente do
  material do dono.
- O legado e a grade contam batidas em **unidades diferentes** (semínimas ×
  batidas anotadas); a régua passou a declarar isso em vez de comparar 3 com 6
  como se fossem a mesma grandeza.

## Referências

- [Avaliação do Harmonix](2026-12-09-harmonix-set-e-harmonyset.md) ·
  [Golden set e calibração](2026-12-17-golden-set-beat-a-tatum-e-calibracao.md)
  · [Grade, nível e partitura polifônica](2026-12-17-grade-nivel-seis-oito-confianca-e-partitura-polifonica.md)
  · [ADR-0042](../adr/0042-tempo-expressivo-e-repertorio-popular.md) ·
  [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) ·
  [CHANGELOG](../../CHANGELOG.md)
