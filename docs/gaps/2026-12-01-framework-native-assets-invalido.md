# GAP: o framework do núcleo sai inválido nos alvos Apple (macOS e iOS)

**Data:** 2026-12-01
**Origem:** Pedido do dono para rodar o app no **macOS desktop** — e o receio de que o defeito visto no iOS se repetisse
**Severidade:** **Bloqueante** para qualquer execução em Apple: o app abre e **morre em `RustLib.init()`**
**Status:** **Contornado por script** (`scripts/rodar-macos.sh`); causa raiz aberta.

---

## O sintoma, igual nos dois alvos

```
Failed to load dynamic library 'kentron_ffi.framework/kentron_ffi':
dlopen(...): .../Runner.app/Contents/Frameworks/kentron_ffi.framework/kentron_ffi
  (mis-aligned LINKEDIT string pool, fileOffset=0x016B1134)
```

- **iOS** (simulador 27.2): o app não abre → registrado antes como "bug do iOS".
- **macOS** (27.0.1, arm64): **o mesmo erro** no app recém-construído (`flutter build macos --debug`). ⇒ **não é bug do iOS**; é do **artefato Apple** que o pipeline de *native assets* entrega.

## O que foi medido

| artefato | tamanho | `otool -l` | dyld |
|---|---|---|---|
| `target/debug/libkentron_ffi.dylib` (cargo) | **48,4 MB** | lê | **carrega** (copiado no framework + reassinado) |
| `…/kentron_ffi.framework/Versions/A/kentron_ffi` (pipeline) | **30,3 MB** | lê | **recusa**: `mis-aligned LINKEDIT string pool` |

O binário do pipeline é **~18 MB menor** que o do cargo, e o `LC_ID_DYLIB` dele foi reescrito (`@rpath/kentron_ffi.framework/kentron_ffi`, `cmdsize 72`).

**Cada etapa do pipeline, isolada sobre o dylib do cargo, produz um binário que CARREGA** (testado uma a uma, copiando no framework e reassinando com `codesign --force -s -`):

| etapa reproduzida | resultado |
|---|---|
| `strip -x` | carrega (33,6 MB) |
| `strip -x -S` (o que o Flutter usa) | carrega (33,8 MB) |
| `install_name_tool -id @rpath/…` | carrega (50,8 MB) |
| `lipo -create` (universal de 1 arch) | carrega |
| `strip -x -S` + `install_name_tool` + `codesign` | carrega |

⇒ o defeito **não** é de `strip`, `install_name_tool`, `lipo` nem da assinatura ad-hoc **isolados**. Está na combinação/ordem do pipeline (ou no binário que ele constrói, 2 MB menor que qualquer reprodução minha). **Não foi fechado** — o próximo passo é comparar o artefato do pipeline com o do cargo no `LC_SEGMENT_64 __LINKEDIT`/`LC_SYMTAB` e instrumentar o passo do SDK (`flutter_tools/…/macos/native_assets_host.dart`: `stripDylib` → `setInstallNamesDylib` → `codesignDylib`).

## O contorno (proven, é o que deixa o app rodar)

`scripts/rodar-macos.sh`: constrói o app, constrói o núcleo para `aarch64-apple-darwin`, **substitui** o binário do framework pelo dylib do cargo, ajusta o `install_name` e reassina o framework e o bundle.

```bash
scripts/rodar-macos.sh          # debug
scripts/rodar-macos.sh --release
```

**Resultado medido:** o app **abre no macOS** e o núcleo responde — a biblioteca é criada em `~/Documents/.kentron/library` e o log não traz exceção. Sem o contorno, `RustLib.init()` derruba o app.

O mesmo contorno é o caminho natural para destravar o **iOS** (simulador: o framework está no mesmo lugar; dispositivo exige identidade de assinatura).

## O que **não** se afirma

- Que o app "roda no macOS" em geral: rodou **este build debug, nesta máquina**, com o contorno. Não foi exercitado release, distribuição nem notarização (ADR-0015 §Consequências já avisava do custo).
- Que a causa raiz está no Flutter e não na combinação com a toolchain local (Rust 1.97.1 + Xcode 27): **não comparado** contra outro par de versões.
