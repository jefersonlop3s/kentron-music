# Avisos de terceiros

Este arquivo reúne os avisos e atribuições **exigidos pelas licenças** dos artefatos que o app distribui ou baixa para o usuário. Ele não substitui a revisão jurídica do dono; existe para que a condição das licenças seja **cumprida por mecanismo**, não por memória.

Escopo: o que **acompanha ou é baixado pelo app**. As dependências de código (crates Rust, pacotes Dart) são verificadas por `cargo-deny`/`deny.toml` e estão listadas em `Cargo.lock`/`pubspec.lock`; as fontes empacotadas têm o texto OFL junto delas (`apps/kentron_app/assets/fonts/OFL.txt`).

---

## 1. Pesos do separador de fontes — HT-Demucs 6s (ONNX)

O app baixa, com comando explícito do usuário, o arquivo **`htdemucs_6s_fp16weights.onnx`** — 136.428.532 bytes, sha256 `7ce55792e2231c93fbf92de95f5fd5b3a5e6c89f7db690dfd693e8f1dce56869` — e o instala em `<documentos>/.kentron/library/modelos/htdemucs_6s.onnx`.

**Proveniência:**

| item | valor |
|---|---|
| modelo original | Hybrid Transformer Demucs v4, variante `htdemucs_6s` (6 fontes) |
| autor original | Meta Platforms, Inc. and affiliates — [facebookresearch/demucs](https://github.com/facebookresearch/demucs) |
| export ONNX | [StemSplitio/htdemucs-6s-onnx](https://huggingface.co/StemSplitio/htdemucs-6s-onnx) (StemSplit), declarado MIT |
| **distribuição** | o app baixa **direto do repositório do exportador** (StemSplit/Hugging Face) — não há cópia nossa; a origem é CDN e publica o sha256 como `x-linked-etag` |
| licença | **MIT** (ver abaixo) |
| registro | [ADR-0017](docs/adr/0017-separacao-de-bateria-por-modelo.md), [ADR-0027](docs/adr/0027-distribuicao-dos-pesos-do-separador.md) e `models/MANIFEST.toml` |

O app baixa do **publicador** e confere o sha256 do `MANIFEST` antes de instalar e de cada separação. **Nós não redistribuímos o arquivo** — o que existe é o aviso de licença que a atribuição exige, mantido aqui e na tela "Sobre".

**Atribuição exigida:** citação do artigo de origem —

> Rouard, Simon and Massa, Francisco and Défossez, Alexandre. *Hybrid Transformers for Music Source Separation.* ICASSP, 2023.

### MIT License

```
MIT License

Copyright (c) Meta Platforms, Inc. and affiliates.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

O export ONNX é uma obra derivada declarada MIT pelo seu publicador; a atribuição a ele e ao autor original acompanha esta nota. O sha256 acima é o mesmo que o servidor do exportador publica como `x-linked-etag` — o cruzamento que prova que o arquivo baixado é o registrado.

---

## 2. Modelo de transcrição polifônica — Basic Pitch (ONNX)

O app (quando o spike for adotado) baixa, com comando explícito, o arquivo
**`nmp.onnx`** — **230.444 bytes**, sha256
`2c3c1d144bfa61ad236e92e169c13535c880469a12a047d4e73451f2c059a0ec` — de um
commit pinado da origem oficial:

| item | valor |
|---|---|
| modelo | Basic Pitch (ICASSP 2022), modelo `nmp.onnx` da ICASSP 2022 |
| autor | Spotify AB — [spotify/basic-pitch](https://github.com/spotify/basic-pitch) |
| **distribuição** | download direto da origem oficial (GitHub `raw.githubusercontent.com`, commit `dfb20ef559dff1792e11e022f3f0c7008c1dee6d`), com sha256 e tamanho conferidos; **nós não redistribuímos o arquivo** |
| licença | **Apache-2.0** (Copyright 2022 Spotify AB) — texto integral em [`LICENSE`](LICENSE) do repositório e em <https://github.com/spotify/basic-pitch/blob/main/LICENSE> |
| registro | [ADR-0041](docs/adr/0041-transcricao-polifonica-basic-pitch-onnx.md) e `models/MANIFEST.toml` (`basic_pitch_nmp_onnx`) |

Citação exigida/configuração de origem — o artigo de pesquisa:

> Bittner, Rachel M. and Bosch, Juan José and Rubinstein, David and Meseguer-Brocal, Gabriel and Ewert, Sebastian. *A Lightweight Instrument-Agnostic Model for Polyphonic Note Transcription and Multipitch Estimation.* ICASSP, 2022. arXiv:2203.09893.

O arquivo `nmp.onnx` é distribuído sob a Apache License 2.0; os avisos desta
seção existem para cumprir a atribuição e a entrega de cópia da licença
quando o peso for baixado pelo app. O modelo é usado como **spike** até a
aceitação do dono na ADR-0041.

---

## 3. Modelos de transcrição — Cohere Transcribe 2.0 Nano e 2B (ONNX int8)

O app baixa, com comando explícito do usuário, o conjunto **ONNX int8 do
Cohere Transcribe 2.0 Nano** (7 arquivos, **698.711.101 bytes** no total) do
nosso repositório público
[jefersonlop3s/kentron-cohere-transcribe-2.0-nano-onnx](https://huggingface.co/jefersonlop3s/kentron-cohere-transcribe-2.0-nano-onnx),
na revisão pinada `1a81453dff35b4caac3d609d4dfaccada5b70dd9`, com sha256 e
tamanho de cada arquivo em `models/MANIFEST.toml`.

| item | valor |
|---|---|
| modelo original | Cohere Transcribe 2.0 Nano (450M) — [CohereLabs/cohere-transcribe-2.0-nano](https://huggingface.co/CohereLabs/cohere-transcribe-2.0-nano), rev. `d99838e261282b5198596c33d7a106ca66230ff0` |
| autor original | Cohere Labs / Cohere and HuggingFace Inc. team — Apache-2.0 |
| conversão ONNX | **nossa** (encoder com `timestamp_hidden`/`boundary_hidden` e cabeça de alinhamento exportados do oficial) + `decoder_model_merged_int8.onnx` copiado da conversão comunitária [Masterx/cohere-transcribe-2.0-nano-ONNX](https://huggingface.co/Masterx/cohere-transcribe-2.0-nano-ONNX), rev. `631c0c4e359270fa367d66941638e028265efdc4`, Apache-2.0 |
| referência de arquitetura | implementação `CohereAsrV2` do [Hugging Face Transformers](https://github.com/huggingface/transformers), Apache-2.0 |
| **distribuição** | download do repositório público acima, com o `LICENSE` Apache-2.0 e o `NOTICE` de proveniência junto dos pesos; o app confere o sha256 antes de instalar e de cada transcrição |
| licença | **Apache-2.0** — Copyright Cohere and HuggingFace Inc. team; decoder Masterx e Transformers também Apache-2.0 |
| registro | [ADR-0072](docs/adr/0072-cohere-transcribe-como-asr-do-produto.md), [insight das medições](docs/insights/2026-12-26-cohere-nano-onnx-masterx-timestamps.md) e `models/MANIFEST.toml` |

Este repositório de artefatos é uma conversão **não oficial**, derivada de
pesos Apache-2.0 e **não endossada** por Cohere Labs, Hugging Face ou pelos
autores das conversões comunitárias. Os dados de treino não são distribuídos;
o download contém apenas grafos ONNX, tokenizadores e configs, com o texto
integral da Apache License 2.0 no `LICENSE` do repositório.

### Cohere Transcribe 2.0 (2B) — opcional desktop

O download opcional de desktop baixa o conjunto **ONNX int8 do Cohere
Transcribe 2.0 (2B)** (7 arquivos, **3.000.031.330 bytes**) do nosso repositório
público [jefersonlop3s/kentron-cohere-transcribe-2.0-onnx](https://huggingface.co/jefersonlop3s/kentron-cohere-transcribe-2.0-onnx),
revisão pinada `983209444f55a4858eb7e6fd99b48a92219ba639`, com sha256 e tamanho
de cada arquivo em `models/MANIFEST.toml`.

| item | valor |
|---|---|
| modelo original | Cohere Transcribe 2.0 (2B) — [CohereLabs/cohere-transcribe-2.0](https://huggingface.co/CohereLabs/cohere-transcribe-2.0), rev. `e7a14c47621a0b2f905fe22e42f601ac0e218201` |
| autor original | Cohere Labs / Cohere and HuggingFace Inc. team — Apache-2.0 |
| conversão ONNX | encoder e decoder int8 de [Masterx/cohere-transcribe-2.0-ONNX](https://huggingface.co/Masterx/cohere-transcribe-2.0-ONNX), rev. `4d89833a0f0bfa171c4157319b4121f9a092d3e8`, Apache-2.0; o encoder teve duas saídas `Identity` acrescentadas (`timestamp_hidden` da camada 8 e `boundary_hidden` da camada 24), sem mudar os pesos; a cabeça de alinhamento foi exportada por nós do oficial em fp32 |
| **distribuição** | download do repositório público acima, com `LICENSE` Apache-2.0 e `NOTICE` de proveniência; o app confere o sha256 antes de instalar e de cada transcrição |
| licença | **Apache-2.0** — Copyright Cohere and HuggingFace Inc. team; conversão Masterx Apache-2.0 |
| registro | [ADR-0072](docs/adr/0072-cohere-transcribe-como-asr-do-produto.md) e `models/MANIFEST.toml` |

Conversão **não oficial**, não endossada por Cohere Labs, Hugging Face ou
Masterx; os dados de treino não são distribuídos e o texto integral da
Apache-2.0 acompanha o download no `LICENSE`.

---

## 4. Fontes empacotadas

IBM Plex (Sans, Serif) e JetBrains Mono, sob **SIL Open Font License 1.1**, com o texto integral em [`apps/kentron_app/assets/fonts/OFL.txt`](apps/kentron_app/assets/fonts/OFL.txt).

---

## 5. Pesos próprios do descritor de identidade — proprietários

Os pesos **`identidade_piano`** e **`identidade_material`** (ONNX, listados em
`models/MANIFEST.toml`) são **próprios**, treinados em material do dono, e
distribuídos sob **licença proprietária — todos os direitos reservados**
([`models/LICENSE`](models/LICENSE)). O **código** do app continua Apache-2.0.

- **dados de treino:** não distribuídos; nenhum áudio, nome de obra ou metadado
  de treino acompanha os pesos;
- **distribuição:** apenas como parte do app, sob os termos de uso; não há
  redistribuição dos pesos fora do app sem autorização escrita;
- **saída:** apenas classes de instrumento (piano, violão, guitarra elétrica) e
  abstenção; o modelo não identifica obra.

---

## 6. Rastreador de batidas — Beat This! `small0` (ONNX)

Vai **empacotado** no app (`apps/kentron_app/assets/models/beat_this_small0.onnx`,
9.932.020 bytes, sha256
`c6c97ac085ff6d681685edb8ad3068c2d7325d8526669d108eaf1a22b76237a1`), convertido
aqui do peso oficial por `tools/converter_beat_this.py`.

| item | valor |
|---|---|
| modelo | Beat This! (ISMIR 2024), `small0` |
| autor | Institute of Computational Perception, JKU Linz — [CPJKU/beat_this](https://github.com/CPJKU/beat_this) |
| licença | **MIT**, código e pesos — texto em [`LICENSE-beat_this.txt`](apps/kentron_app/assets/models/LICENSE-beat_this.txt), também na tela de licenças |
| ressalva do autor | parte do áudio de treino é protegida por direito autoral ou tem licença restrita |
| registro | [ADR-0075](docs/adr/0075-batidas-e-primeiro-tempo-por-rastreador-treinado.md) e `models/MANIFEST.toml` (`beat_this_small0_onnx`) |

---

## 7. Desenho da partitura na tela — `stand-engraver`

Biblioteca Rust compilada no núcleo (`crates/kentron_ffi`), versão presa
`0.6.3`, que transforma o MusicXML em SVG.

| item | valor |
|---|---|
| biblioteca | [`stand-engraver`](https://github.com/splch/stand), com a fonte musical própria dela (Stand Alto) |
| autor | Spencer Churchill |
| licença | **Apache-2.0** — texto e aviso (`NOTICE`) em [`LICENSE-stand-engraver.txt`](apps/kentron_app/assets/licenses/LICENSE-stand-engraver.txt), também na tela de licenças |
| dependências | `miniz_oxide` e `roxmltree` (MIT ou Apache-2.0) |

O SVG é mostrado pelo pacote Dart `flutter_svg` (MIT), listado na tela de
licenças com os demais pacotes.

---

## 8. O que **não** entra aqui

- **Whisper (`whisper.cpp` / GGML):** não é empacotado nem baixado pelo app — o fallback experimental usa o binário e o modelo **instalados pelo usuário** no desktop. Nada é redistribuído.
- **Conteúdo de terceiro (letras, áudio):** nunca entra no repositório nem no app (ADR-0012, ADR-0013).
