# V2, V3 e o material novo — o que os testes decidiram (2026-12-13)

**Status:** testado e registrado. O **v2** é a melhor receita pública; o **v3** acrescenta os invariantes e o ONNX, mas **não supera** o v2 no número. O **material novo** (violão de aço, guitarra DI/amp/pedal, SampleTank cromático) está no pipeline.

## O v2 (a receita da pesquisa 1) venceu

92 gravações / 13.544 notas; a receita **global + F0 + rel_f0 + balance + invariantes**, com GroupKFold por gravação:

| versão | piano→violão | violão→piano | guitarra→piano | acerto público |
|---|---|---|---|---|
| atual (z-score por gravação) | 3/22 | 0/56 | 0 | **56,5%** |
| **v2** | **1/22** | **1/56** | 0 | **96,7%** |

O piano sobe em todas as oitavas (C2 0,938 · C3 0,867 · C4 0,782 · C5 0,656 · C6 0,593). **C2/C6 não pioram.** Falhas: **1 piano→violão**, **1 violão→piano**, **ECE 0,429** (calibração).

## O v3 (invariantes + calibração isotônica)

102 features (88 brutas + 10 invariantes B/AM/ataque/decaimento/H8 + F0 + 3 rel_f0), balanceamento por classe × oitava, isotônica por oitava:

- **AUC piano 0,9936**; **público 95,65%** (4 erros: 2 piano→violão, 1 guitarra→indefinido, 1 violão→piano).
- **ONNX 3.284.281 bytes**, sha256 `569cc7c3…`.
- **Não superou o v2** no público: a calibração isotônica por oitava **piorou** os 2 piano→violão; os invariantes, sozinhos, não compensaram. O v3 fica como **registro da tentativa** e como **fonte dos invariantes**; o v2 é o candidato a modelo.

## O SampleTank cromático (A0–B7)

87 notas; captura seca de 2 s; a interface. O **B** acompanha o piano real:

| oitava | B real | B SampleTank |
|---|---|---|
| C3 | 2,3×10⁻⁴ | **2,3×10⁻⁴** |
| C4 | 3,4×10⁻⁴ | **6,0×10⁻⁴** |
| C5 | 1,1×10⁻³ | **1,7×10⁻³** |
| C6 | 2,7×10⁻³ | **NaN** (nparc 6) |
| C7 | — | NaN (nparc 3) |

- O B do sampler **acompanha** o real até C5; **perde o ajuste em C6/C7** (poucos parciais) — é **limite de medição**, não do instrumento.
- **AM** do sampler 0,44–3,18 dB, na faixa do real (0,5–3,9); **ataque** limpo (0,0001–0,0007) até C6; o C7 (0,0224) é o extremo.
- O SampleTank é **controle de cadeia/registro**, não substituto da classe real; o **C6 do piano real** continua a referência.

## O material novo

- **Violão de aço** (11): interface × mic do Mac; dedos_1 (sem unha), dedos_2 (com unha), palheta; B4–A5 na si e C5–C6 na mi; **20º traste** como limite.
  - **A unha não é “mais ruído” simples**: no B4–A5 subiu o percussivo (0,178 × 0,133) e baixou a flatness do ataque (0,0022 × 0,0132); no C5–C6 os pares dedos/dedos_2 deram **idênticos** (mesma performance). O **mic do Mac** dobra o percussivo (0,256 × 0,139); a **interface é a referência**.
- **Guitarra** (30): DI, clean, fuzz, OD, distortion; mesmos takes (durações idênticas).
  - O **amp/cab clean** dobra o `hi` (0,115–0,131 × 0,055–0,072); o **distortion** é o mais agudo (0,130–0,170) e o que **mais cria onsets** (68–115); o **fuzz** tem o ataque mais baixo (0,0017–0,0039); o **overdrive** fica no meio.
  - A **palheta** é a mais ruidosa no DI (0,0031–0,0035 × dedos 0,0011–0,0023); no amp/pedal a diferença se mistura.
  - O **B** do distortion/fuzz pode ser **contaminado** pela saturação; o **nparc** decide a confiança.

## Aprendizados

1. **O z-score por gravação era o teto**: o v2 (global/F0/balance/invariantes) sobe o público de 56,5% para 96,7%. A Pesquisa 1 estava certa no mecanismo.
2. **Os invariantes não bastam sozinhos**: o v3 com 102 features + isotônica deu 95,65%, **abaixo** do v2. O ganho vem da **normalização/altura/balance**, não de mais features.
3. **A calibração por oitava é o próximo gate**, não a acurácia: o ECE 0,429 e os 2 piano→violão do v3 mostram que a isotônica por oitava **não** é a resposta; a calibração por **cadeia** (mic × digital × TA) é mais provável.
4. **O B separa piano de corda** (real 3,4×10⁻⁴ × violão 3–7×10⁻⁵), mas **não no topo do sampler** (C6/C7, nparc baixo).
5. **A técnica muda o ataque, não o B**: dedos/unha/palheta e DI/amp/pedal mudam `perc_hi`/`atk`/`AM`; o **B** fica. É a separação instrumento × cadeia.
6. **O material novo é validação, não treino principal**: o violão de aço/guitarra é cadeia controlada; o SampleTank é registro. O piano real segue a classe principal.

## Próximo

- **Calibração por cadeia** (mic × digital × TA) e o **ECE**; o v2 é o modelo candidato, com o **C2/E2 gate**.
- **Portar os invariantes para o Rust** (B/AM/ataque/decaimento/H8) e o **modelo v2/v3** para o ONNX do app; o `classificar_material` com o C2 gate.
- O **material novo** entra no manifesto (`sampletank`, `corda_si`/`corda_mi`, `dedos_1/2/palheta`, `DI/clean/fuzz/OD/distortion`) e na validação externa.
