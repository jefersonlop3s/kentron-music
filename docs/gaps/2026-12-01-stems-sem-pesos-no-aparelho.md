# GAP: os stems não separam no aparelho — o runtime já está empacotado, os pesos não

**Data:** 2026-12-01
**Origem:** Resíduo declarado da E-005 (F2/F3) — *"o separador no mobile (pesos ONNX + runtime não empacotados)"*
**Severidade:** **Bloqueante para o aceite (a) da E-005** no aparelho — o critério é *"importar → analisar → **separar** → estudar → cifra no app"*, e a separação só fecha no host e no desktop.
**Status:** **Corrigido em parte** (caminho + conferência de sha256 + **instalação com download retomável e tela**, 2026-12-01); falta a **prova em aparelho**.

---

## Metodologia

Inspeção dos artefatos **que o app já builda** — não de suposição:

```bash
# Android arm64 (o .so que entra no APK)
NDK=$HOME/Library/Android/sdk/ndk/28.2.13676358
$NDK/toolchains/llvm/prebuilt/darwin-x86_64/bin/llvm-readelf -d \
  apps/kentron_app/build/app/intermediates/flutter/debug/native_assets/jniLibs/lib/arm64-v8a/libkentron_ffi.so \
  | grep NEEDED

strings -a .../libkentron_ffi.so | grep -c "OrtCreateSession\|onnxruntime"
unzip -l apps/kentron_app/build/app/outputs/flutter-apk/app-debug.apk | sort -k1 -nr | head
```

## Achados

### 1. O runtime ONNX **já está empacotado** — a afirmação anterior estava errada

A entrada de 2026-12-01 no [GAP do 44,1 kHz](2026-12-01-separador-recusa-taxa-nao-44k.md) dizia que *"o `cargo` do `ort` não é levado ao app"*. **Falso, medido:**

- `llvm-readelf -d` no `libkentron_ffi.so` arm64: as únicas dependências são `libc++_shared.so`, `liblog.so`, `libdl.so`, `libm.so` e `libc.so` — **não há `libonnxruntime.so`** para carregar em tempo de execução;
- `strings` acha **32.192** ocorrências de símbolos/caminhos do `onnxruntime`, incluindo `/home/runner/work/ort-artifacts/...` — o `ort` 2.0.0-rc.15 traz os artefatos pré-compilados e **linka estaticamente**;
- o mesmo vale no iOS: `kentron_ffi.framework/kentron_ffi` tem 30,1 MB e 2.157 ocorrências;
- tamanhos: `.so` **34,7 MB** no alvo (**24,9 MB** dentro do `app-debug.apk`, que tem **106,5 MB** no total).

⇒ **A parte "runtime" não é trabalho**: o binário já viaja com o app nos dois alvos. O que falta é só o **arquivo de pesos**.

### 2. Os pesos não estão no app — e o caminho era relativo ao diretório de trabalho

`separar_stems` (ponte) chamava `mir_engine::stems_onnx::caminho_padrao()`, que devolve `models/weights/htdemucs_6s/htdemucs_6s.onnx` **relativo ao CWD**. No CLI funciona (roda da raiz do repositório); em Android/iOS **não existe CWD útil**, então a separação reprovava sem dizer onde o arquivo devia estar.

O arquivo tem **136,4 MB (130,1 MiB)** (`htdemucs_6s.onnx`, sha256 `7ce55792…dce56869`, fp16, `StemSplitio/htdemucs-6s-onnx`, MIT) e **não está em `assets`** do `pubspec.yaml`. O `scripts/baixar-pesos.sh` baixa para o **repositório**, não para a biblioteca do app.

## Correção aplicada (2026-12-01, `crates/kentron_ffi`)

- **`caminho_dos_pesos(base_dir)`** → `<base_dir>/modelos/htdemucs_6s.onnx`. A biblioteca é o único diretório gravável e estável nos três alvos (Android, iOS, desktop), e é onde já vivem `stems/`, `analises/`, `setlists/` e `clicks/`.
- **`conferir_pesos`** — dois modos de falha, dois erros distintos: arquivo ausente (diz o caminho, o tamanho e como instalar) e **sha256 divergente** (diz o hash obtido e o esperado). Verificar o hash não é enfeite: um download truncado passa por "o arquivo existe" e explodiria no meio da inferência, com erro de tensor.
- **`hash_do_arquivo` em blocos de 1 MiB** — a mesma função identifica a gravação e confere os 136 MB dos pesos; antes ela lia o arquivo inteiro para a memória, o que no aparelho é um pico desnecessário.
- **`conferir_pesos` roda dentro do separador**, não antes do cache: um *cache hit* não paga a leitura de 136 MB nem exige os pesos de novo.

**Prova nos dois sentidos:** `cargo test -p kentron_ffi` **63 verdes** (3 novos). Revertendo `caminho_dos_pesos` ao comportamento antigo, os dois testes de separação **reprovam** e a mensagem mostra o caminho relativo (`models/weights/…`) — a evidência do defeito no aparelho. `clippy` sem achados.

## O que **não** fecha aqui

1. **A distribuição dos 136 MB** — decidida em [ADR-0027](../adr/0027-distribuicao-dos-pesos-do-separador.md) (**aceita, emendada no mesmo dia**): **download no primeiro uso**, com comando explícito e sha256 conferido, **direto da origem oficial** — o espelho próprio foi rejeitado pelo dono (*"GitHub não é CDN"*), e a origem é CDN (CloudFront) e publica o sha256 como `x-linked-etag`. Nada de *asset* no APK (dobraria o artefato e exigiria *Play Asset Delivery*).
2. **A tela e a ponte** — **entregues em 2026-12-01**: `informacoes_dos_pesos`/`instalar_pesos` (sha256 antes de promover), download com `Range` e progresso, "Instalar de um arquivo…" e o botão de separar desligado sem o peso. Ver `apps/kentron_app/lib/src/stage/pesos_do_separador.dart` e `crates/kentron_ffi/src/bridge.rs`.
3. **A prova em dispositivo** — **feita em parte (2026-12-01, Android 16 arm64)**: download real **136.428.532 bytes em 24–36 s** e instalação OK; a separação rodou **116 s** numa execução e **foi morta por memória** na repetição. O que trava agora é a **memória do separador**, não a distribuição: [GAP do estouro de memória](2026-12-01-separador-estoura-memoria-no-aparelho.md).
