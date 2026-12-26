# Fatia (a) da ADR-0072 — ONNX int8 comunitário do Cohere Nano falha a paridade em 1 de 5 faixas (2026-12-26)

**Atualização (2026-12-26):** a segunda via ONNX — encoder/decoder **Masterx int8** com a cabeça de alinhamento exportada do modelo oficial — passou a paridade de texto e de timestamps ([ver](2026-12-26-cohere-nano-onnx-masterx-timestamps.md)). O achado desta primeira tentativa (`whisperian`, encoder 4-bit) segue valendo para aquela conversão.

**Contexto:** primeira fatia da [ADR-0072](../adr/0072-cohere-transcribe-como-asr-do-produto.md)
(aceita em 2026-12-26, implementação na branch `opencode/adocao-cohere-asr`).
O objetivo era validar exportação/quantização ONNX, paridade com o PyTorch nas
5 faixas de estúdio e timestamps por palavra — **não** trocar o padrão ainda.

## O que foi rodado

- **Conversão:** `whisperian/cohere-transcribe-2.0-nano-onnx` (HF rev.
  `0f160e8363f4febc59b4d8524a12239995f25b5f`; licença declarada Apache-2.0;
  base `CohereLabs/cohere-transcribe-2.0-nano`). É a variante com timestamps:
  encoder 4-bit (`MatMulNBits`, `model_with_timestamps.onnx`), decoder int8,
  `cache_init` 4-bit e cabeça de alinhamento separada (51 MB). Download de
  324 MB; `unpack.py --timestamps` restaurou e conferiu sha256 de cada arquivo
  (521 MB descompactados) em `~/.cache/asr-exp/nano-onnx` — **fora do repo**.
- **Execução:** `transcribe.py` da própria conversão, ONNX Runtime 1.32.0
  (CPU, `CPUExecutionProvider`, `--threads 4`, Python 3.12.16), `language=pt`,
  `mode=verbatim`, `--timestamps`, nos mesmos 5 WAVs e contra a mesma verdade
  oficial usada nas medições de 2026-12-26. Sem GPU, sem `ort` Rust ainda
  (o objetivo desta fatia era a paridade do modelo quantizado).
- **Custo por faixa (processo Python, inclui carregar as 4 sessões ONNX):**
  4,08–4,96 s (média 4,34 s); pico de RSS 1,57–1,90 GB por faixa. Não é
  comparável ao tempo MPS do PyTorch (1,12 s/faixa do Nano bf16) nem ao RSS de
  um runtime nativo.

## Resultado — paridade com o PyTorch Nano

Cobertura · precisão · WER contra a mesma verdade:

| Faixa | PyTorch Nano (bf16, MPS) | ONNX comunitário (4-bit/int8, CPU) | LCS PyTorch × ONNX |
|---|---|---|---|
| A Ele | 0,929 · 0,814 · 0,248 | 0,929 · 0,814 · 0,248 | 160/161 |
| Continuar | 0,943 · 0,959 · 0,063 | 0,943 · 0,959 · 0,063 | 171/171 (idêntico) |
| Depois da Guerra | 0,827 · 0,897 · 0,190 | **0,810 · 0,687 · 0,402** | 155/165 (ONNX 211 palavras) |
| Eu Sou | 0,947 · 0,700 · 0,433 | 0,940 · 0,695 · 0,440 | 202/203 |
| Tua Mão | 0,920 · 0,925 · 0,080 | 0,914 · 0,919 · 0,086 | 160/161 |
| **Média (n=5)** | **0,913 · 0,859 · 0,203** | **0,907 · 0,815 · 0,248** | |

**A falha está concentrada em *Depois da Guerra*:** 4 das 5 faixas ficaram
praticamente idênticas ao PyTorch Nano (1 palavra de diferença em três, 0 em
*Continuar*), mas nessa faixa o ONNX devolve **211 palavras** contra 165 do
PyTorch — uma cauda de ~46 palavras **inventada** (a mesma frase fora da letra
repetida 4 vezes no fim). O laço aparece com `--timestamps` (211 palavras) e
sem timestamps (211 palavras), e também em `--mode clean` (211 palavras); não
é do modo verbatim nem da cabeça de alinhamento. É regressão da conversão
quantizada (encoder 4-bit/decoder int8), não do modelo original.

## Timestamps

- Todas as 5 faixas devolveram uma lista de palavras com `start` e `end` em
  segundos (161 / 171 / 211 / 203 / 161 palavras, incluindo a cauda inventada
  em *Depois da Guerra*).
- Sanidade: nenhum `start`/`end` nulo, ordem monotônica de `start`, `end >= start`
  e última palavra dentro da duração do arquivo; nenhum aviso do alinhador.
- **Acurácia contra referência anotada à mão: não medida** — é o aceite (a) da
  F0 do [E-008](../epics/E-008-transcricao-de-letra-cantada-asr.md), que ainda
  depende de gabarito anotado do dono. O resultado acima só prova que a saída
  de timestamp existe e é bem formada, não que ela cai na sílaba certa.

## Veredito da fatia (a)

**Não passa ainda no portão de paridade/qualidade da ADR-0072:** a conversão
ONNX comunitária testada (4-bit no encoder) reduz a média de precisão de 0,859
para 0,815 e deixa uma alucinação longa em 1 de 5 faixas; o WER desta conversão
(0,248) ainda é melhor que o Whisper documentado (0,323), mas pior que o próprio
Nano em PyTorch (0,203). Para a ADR, o importa é a paridade: a versão nativa
**não** pode trocar o texto bom por um loop em uma faixa de estúdio.

**Próximo passo na branch (sem nova ADR):**
1. Testar uma conversão ONNX de maior precisão — a `Masterx/cohere-transcribe-2.0-nano-ONNX`
   (int8 por canal, fp16/fp32; o autor relata paridade com o PyTorch em clipes
   de verificação) — ou exportar/quantizar a partir do `transformers` oficial
   com encoder 8-bit (o caminho com `ort` no `mir_engine`).
2. Refazer a checagem de timestamps contra marcação de referência anotada
   (gabarito E-008) e o gate vocal/instrumental; se a rota ONNX não fechar,
   aplicar o fallback declarado na ADR-0072 (GGUF/llama.cpp ou
   `cohere_transcribe_rs`), sem trocar o modelo.
3. **Whisper segue como padrão/fallback**; nenhum código de app, peso no repo
   ou alteração de `models/MANIFEST.toml` nesta fatia. Artefatos e scripts em
   `~/.cache/asr-exp/nano-onnx-src`, `~/.cache/asr-exp/nano-onnx` e
   `~/.cache/asr-exp/results/cohere_nano_onnx/`.

## Limites

- n=5, uma execução em CPU por faixa, só mistura/estúdio; a conversão é
  comunitária (não oficial da Cohere) e fixada numa revisão; o teste não mede
  acurácia de timestamps, memória/desempenho em Android/iOS/Windows nem
  alinhamento forçado num formato de produção.
