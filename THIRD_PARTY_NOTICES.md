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
| **espelho de distribuição** | [personal-digital-sovereignty/sp-assets](https://github.com/personal-digital-sovereignty/sp-assets) — release `demucs-htdemucs-6s-v1` |
| licença | **MIT** (ver abaixo) |
| registro | [ADR-0017](docs/adr/0017-separacao-de-bateria-por-modelo.md), [ADR-0027](docs/adr/0027-distribuicao-dos-pesos-do-separador.md) e `models/MANIFEST.toml` |

O app baixa do **espelho** (release asset), não do repositório do exportador: o espelho é uma cópia **byte a byte**, e o sha256 acima — conferido antes de cada separação e de novo depois do download — é a prova. A origem continua registrada no `MANIFEST` (`source_url`).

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

O export ONNX é uma obra derivada declarada MIT pelo seu publicador; a atribuição a ele e ao autor original acompanha esta nota. O espelho próprio do projeto (`sp-assets`, release `demucs-htdemucs-6s-v1`) é o mesmo arquivo, byte a byte — o que o sha256 acima afirma. A operação de publicação e a verificação estão no [runbook](docs/runbooks/publicar-pesos-no-espelho.md).

---

## 2. Fontes empacotadas

IBM Plex (Sans, Serif) e JetBrains Mono, sob **SIL Open Font License 1.1**, com o texto integral em [`apps/kentron_app/assets/fonts/OFL.txt`](apps/kentron_app/assets/fonts/OFL.txt).

---

## 3. O que **não** entra aqui

- **Modelo de transcrição (`whisper.cpp` / GGML):** não é empacotado nem baixado pelo app — a transcrição experimental usa o binário e o modelo **instalados pelo usuário** no desktop. Nada é redistribuído.
- **Conteúdo de terceiro (letras, áudio):** nunca entra no repositório nem no app (ADR-0012, ADR-0013).
