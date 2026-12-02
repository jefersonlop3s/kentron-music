# GAP: o framework do núcleo saía inválido nos alvos Apple — **fechado**

**Data:** 2026-12-01 (aberto) · 2026-12-02 (causa raiz e correção)
**Origem:** Pedido do dono para rodar o app no **macOS desktop** — e o receio de que o defeito visto no iOS se repetisse
**Severidade:** era **bloqueante** para qualquer execução em Apple
**Status:** **RESOLVIDO** — causa raiz encontrada, conserto e gate no lugar. macOS **e** iOS provados abrindo o app **sem contorno**.

---

## O sintoma

```
Failed to load dynamic library 'kentron_ffi.framework/kentron_ffi':
dlopen(...): .../Runner.app/Contents/Frameworks/kentron_ffi.framework/kentron_ffi
  (mis-aligned LINKEDIT string pool, fileOffset=0x016B1134)
```

Igual no **iOS** (simulador 27.2) e no **macOS** (27.0.1, arm64) — o que já dizia
que não era "bug do iOS".

## A causa raiz (medida em 2026-12-02)

O **dyld exige que a tabela de strings do Mach-O comece num offset alinhado ao
tamanho do ponteiro** (8 bytes em arm64). O `LC_SYMTAB` do binário entregue ao
framework apontava `stroff = 23828812` — **≡ 4 (mod 8)**.

Quem produzia o offset ímpar: o **`strip = "debuginfo"` que o Cargo aplica por
padrão no release** (desde o Cargo 1.77) nesta toolchain — **Rust 1.97.1 +
Xcode 27.2**. O hook de native assets compila o núcleo em **release mesmo no
`flutter build macos --debug`**, por isso o defeito aparecia em qualquer build.

**A prova que isolou o passo** (mesmo código, mesma toolchain):

| build | bytes | `LC_SYMTAB.stroff` | `dlopen` |
|---|---|---|---|
| `cargo build --release` (strip padrão) | 31 983 264 | **23 828 812 (≡ 4)** | **RECUSA** |
| `CARGO_PROFILE_RELEASE_STRIP=none` | 32 389 784 | 23 881 376 (≡ 0) | **CARREGA** |
| release + `-C link-arg=-Wl,-S` (o `strip` do **linker**) | 32 332 920 | 23 828 928 (≡ 0) | carrega |
| `strip -S` manual (ferramenta `strip`) | 32 332 912 | 23 828 928 (≡ 0) | carrega |

⇒ **Não era o Flutter.** As etapas isoladas do pipeline de native assets
(`strip`, `install_name_tool`, `lipo`, `codesign`) sempre produziram binário
válido porque o `strip`/`ld` **reaplicados sobre o dylib** realinham a tabela; o
passo do **Cargo** é que a deixava ímpar. A hipótese registrada antes ("é a
combinação/ordem do pipeline") **estava errada** — ela veio de comparar o dylib
**debug** do cargo (48,4 MB, alinhado) com o artefato **release** do hook
(30,3 MB, desalinhado).

## A correção

```toml
# Cargo.toml (workspace)
[profile.release]
strip = "none"
```

O binário fica ~32 MB em vez de ~30 MB — barato pelo que conserta. O contorno
antigo (`scripts/rodar-macos.sh` substituía o binário do framework pelo dylib do
cargo) foi **removido**: o script agora só constrói, **verifica** e abre.

**Gate:** [`tools/verificar_macho_apple.py`](../../tools/verificar_macho_apple.py)
— checa `stroff % 8` de cada arquitetura nos artefatos construídos, com
`--autoteste` provando **os dois sentidos** (alinhado passa, desalinhado
reprova). Roda no `scripts/ci-local.sh` e no `scripts/rodar-macos.sh`.

## A prova (2026-12-02)

- **macOS:** `flutter build macos --debug` **sem** contorno → framework com
  `stroff` alinhado → app abre, `RustLib.init()` responde e a `HomePage` renderiza
  (árvore de widgets lida pelo VM service).
- **iOS (simulador iPhone 18 Pro, iOS 27.2):** `flutter run` → **Xcode build
  done**, app instalado e aberto, `HomePage` renderizada na tela (captura do
  simulador), **sem** `Failed to load dynamic library`.

## O que mais apareceu no caminho (iOS)

1. **`native_toolchain_rust` exige todos os alvos no pin.** O Flutter pede
   `x86_64-apple-ios` para o simulador Intel; faltava no
   `rust-toolchain.toml` → `RustValidationException`. Adicionado.
2. **`ort-sys` não tem binário para `x86_64-apple-ios`** —
   `no prebuilt binaries available for target x86_64-apple-ios`. O simulador
   **Intel** fica fora da matriz (em Apple Silicon o simulador é arm64); rodar
   com `flutter run -d <simulador>` usa arm64 e passa. Não é defeito do nosso
   código, é limite de binário pré-construído do ONNX Runtime.

## O que **não** se afirma

- Que release/distribuição/notarização estejam cobertos: a prova foi **debug**,
  no simulador e no desktop desta máquina (ADR-0015 já avisava do custo).
- Que outro par de versões (Rust/Xcode) se comporte igual: a medição é desta
  toolchain. O gate existe para o caso de o passo de strip voltar por qualquer
  caminho futuro (perfil, env, versão do Cargo).
