---
name: empacotamento-rust-flutter
description: Como o núcleo Rust entra no app Flutter neste projeto (Native Assets/build hooks, ADR-0008) e as armadilhas que já custaram builds — crate-type sem staticlib, rust-toolchain.toml fora do diretório do crate, bindings gerados desatualizados, JDK 27 no Gradle 9.5. Carregar ao mexer em hook/build.dart, crate-type, toolchain, ao regerar bindings, e quando o build falhar com "Unable to find bundle for dynamic library" ou "Unsupported class file major version 71".
---

# Empacotamento Rust ↔ Flutter (Native Assets)

Caso de origem (2026-11-20): a ponte existia e funcionava, mas o Rust entrava no
app como **plugin** (cargokit, CocoaPods-only). O Flutter avisava que o plugin não
suporta Swift Package Manager e que isso *viraria erro*. A migração para **Native
Assets** (ADR-0008) tirou o plugin do caminho — e o caminho até ela custou três
erros com assinatura própria, todos abaixo.

## Como o núcleo entra hoje

- `apps/kentron_app/hook/build.dart` compila `crates/kentron_ffi` como **code
  asset** via `native_toolchain_rust` (pacote `flutter_rust_bridge_hooks: 2.13.0`).
- Sem plugin: `ios/` **não tem** `Podfile`, `Podfile.lock` nem `Pods/`; o plugin
  do Gradle também sai do caminho. É o que faz o aviso de SPM desaparecer por
  construção (não por flag).
- Os bindings gerados (`apps/kentron_app/lib/src/rust/`) ficam **versionados**;
  o dia a dia não precisa do gerador.

## Predicados técnicos (quebram o build quando ausentes)

| Predicado | Por quê |
|---|---|
| `crate-type = ["lib", "cdylib", "staticlib"]` | `cdylib` serve Android/testes/desktop; `staticlib` é o que o iOS consome (`.a`). Só `cdylib` → `Unable to find bundle for dynamic library`. |
| `rust-toolchain.toml` **dentro de `crates/kentron_ffi/`** | O `native_toolchain_rust` valida a toolchain no diretório do crate e **não sobe a árvore**; a cópia na raiz não basta. |
| Toolchain pinada (`1.97.1`) | Pin transforma bump de Rust em decisão deliberada; a lista de alvos acompanha. |
| **JDK 21** para Android | Gradle 9.5 reprova com Java 27: `Unsupported class file major version 71`. Aponte `flutter config --jdk-dir .../openjdk@21/...`. |
| NDK 28.2.13676358 · compileSdk/targetSdk 36 · minSdk 24 · Gradle 9.5.0 · AGP 9.3.1 · KGP 2.4.20 | Matriz medida na fonte; não de memória. |

## Erros com assinatura conhecida

- **`Unable to find bundle for dynamic library`** → falta `staticlib` no
  `crate-type`. O cargokit usava o `.a` **se existisse** (`if (staticLibs.isNotEmpty)`)
  e só exigia Framework quando não existia; lido no código da ferramenta, não por
  tentativa e erro.
- **`package dev.flutter.plugins.integration_test does not exist`** no build
  **release** do Android (2026-12-06): `GeneratedPluginRegistrant.java` (gerado,
  não versionado) ficou citando o plugin do `integration_test` depois de rodar o
  E2E de desktop; o Gradle não o regenerou e o javac falhou. O build de release
  (`scripts/build-android-apk.sh`) apaga esse arquivo antes de buildar — o
  Flutter o reescreve para o build de produção. Diagnóstico: o erro aponta o
  registrante, não o código do app.
- **`Unsupported class file major version 71`** → JDK errado (27 em vez de 21).
- **Aviso de SPM em todo build de iOS** → ainda há plugin no caminho. Não é
  silenciável por `flutter config --no-enable-swift-package-manager` (medido:
  build verde e aviso presente). Saída: sem plugin, por build hooks.
- **`The rust-toolchain.toml does not include the target 'armv7-linux-androideabi'`**
  em `flutter build apk` **sem** `--target-platform` → o Flutter pede armv7 +
  arm64 + x64 por padrão. A tentação é listar armv7 no pin; **não faça**: o
  `ort-sys` (ONNX Runtime dos stems) **não publica binário para armv7**
  (`build/download/dist.tsv`), e o build falha depois com
  `no prebuilt binaries available for target armv7-linux-androideabi` — dois
  ciclos perdidos em 2026-12-06. O produto é **arm64 (aparelho) + x86_64
  (emulador)**: use `scripts/build-android-apk.sh`, que passa
  `--target-platform android-arm64,android-x64`; o pin lista os dois alvos e o
  gate `tools/verificar_toolchain.py` prende a lista ao script (prova em
  `scripts/prova-verificar-toolchain.sh`). `flutter run -d android` compila só
  o ABI do aparelho e não precisa da flag.
- **`2 files found with path 'lib/arm64-v8a/libapp.so'`** em build **repetido** do
  release (2026-12-06): o Gradle duplica `libapp.so` entre
  `merged_jni_libs/…/mergeReleaseJniLibFolders/out` e
  `…/out/copyJniLibsflutterBuildRelease`; acontece no segundo build sem mudar
  ABI. `flutter clean` resolve, mas recompila o Rust à toa. O caminho de release
  (`scripts/build-android-apk.sh`) apaga só
  `build/app/intermediates/merged_jni_libs` antes de buildar — repetível sem
  limpeza total.
- **`DuplicateRelativeFileException: 2 files found with path 'lib/<abi>/libkentron_ffi.so'`**
  depois de trocar a ABI do build → sobra do build anterior em
  `build/app/generated/jniLibs`. `flutter clean` resolve; não é defeito do hook.
- **`dlopen(...framework/...): mis-aligned LINKEDIT string pool`** ao abrir o
  app nos **alvos Apple** — **CAUSA RAIZ ENCONTRADA em 2026-12-02.** Não era o
  Flutter: o `strip = "debuginfo"` que o **Cargo aplica por padrão no release**
  (desde 1.77) deixava o `LC_SYMTAB.stroff` em offset **não múltiplo de 8**
  (`23828812` ≡ 4) nesta toolchain (Rust 1.97.1 + Xcode 27.2), e o dyld exige a
  tabela de strings alinhada ao tamanho do ponteiro. O hook de native assets
  compila o núcleo em **release mesmo no `flutter build macos --debug`**, então
  o defeito aparecia em qualquer build.
  **Diagnóstico que fechou** (repetir nessa ordem): `otool -l <bin> | grep -A4
  LC_SYMTAB` e olhar `stroff % 8`; `python3 -c "import ctypes;
  ctypes.CDLL('<bin>')"` reproduz o erro em 1 s, sem abrir o app; comparar
  `cargo build --release` **com** e **sem** `CARGO_PROFILE_RELEASE_STRIP=none`
  (a diferença de bytes e o alinhamento apontam o passo culpado).
  **Conserto:** `[profile.release] strip = "none"` no `Cargo.toml` (o binário
  fica ~32 MB em vez de 30 MB — barato). O contorno antigo (substituir o binário
  do framework pelo dylib do cargo) foi **removido** do `rodar-macos.sh`.
  **Gate:** `tools/verificar_macho_apple.py` (`--tudo`, com `--autoteste` nos
  dois sentidos) roda no `ci-local.sh` e no `rodar-macos.sh`.
- **`The rust-toolchain.toml does not include the target 'x86_64-apple-ios'`**
  no simulador iOS → o `native_toolchain_rust` exige todos os alvos que o
  Flutter pede no `targets` do pin. Mas **não basta listar**: o `ort-sys` (ONNX
  Runtime) **não publica binário para `x86_64-apple-ios`** (simulador Intel), e
  o build quebra em `no prebuilt binaries available for target
  x86_64-apple-ios`. Em Apple Silicon o simulador é arm64; a matriz suportada
  não inclui o simulador Intel.
- **Teste que carrega o cdylib e acusa `Content hash on Dart side ... different
  from Rust side`** → os bindings foram regerados e o `target/debug` está velho.
  Desde 2026-12-03 o `bridge_test.dart` **constrói sozinho** quando a mtime está
  atrasada (e declara o `CARGO_TARGET_DIR`); se ainda falhar, rode
  `cargo build -p kentron_ffi` à mão e leia a saída do build.
- **Campo novo num tipo da ponte** (`ResumoAnalise`, …): regenere os bindings,
  e **atualize as fixtures Dart** — os campos não-anuláveis viram parâmetros
  `required` no construtor gerado (uma lista de testes quebra na hora). O
  `serde(default)` preserva o JSON salvo, mas não o construtor Dart.

## Regerar bindings (quando `bridge.rs` muda)

```bash
cargo install flutter_rust_bridge_codegen --version 2.13.0
# comando e caminhos no flutter_rust_bridge.yaml, na raiz
```

Depois de regerar, rode o teste que carrega o **cdylib real**
(`apps/kentron_app/test/bridge_test.dart`) — teste hermético não prova a ponte.

## Julgamento: ler o código da ferramenta de terceiro

Quando o erro está numa ferramenta de terceiro, **o código dela é o runbook**.
Ler o caminho que levanta o erro deu a correção exata em minutos; tentativa e erro
custaria builds de 5 min cada. Antes de acusar a ferramenta, reproduza isolado e
compare com a máquina livre (skill `vies-de-plausibilidade` §3 e §5).

## Ritual de validação

1. `flutter build ios --debug --simulator` **e** `flutter build apk --debug` —
   mudança de `crate-type` ou de toolchain exige **revalidar a outra plataforma**.
2. Instale e abra o app no dispositivo; **leia o print você mesmo** e confira
   `núcleo: kentron_ffi …` (prova de que o núcleo respondeu).
3. `flutter test` (inclui o teste com cdylib real) e `scripts/ci-local.sh`.
4. Encerre os dispositivos depois da prova (`scripts/encerrar-dispositivos.sh`,
   skill `higiene-de-dispositivos`).

## O que não fazer

- Commitar `Podfile`/`Pods/` de volta: é o retorno do plugin.
- Trocar a toolchain global em vez de editar o pin do crate.
- Declarar o app "rodando" pelo build verde: build não abre o app.
