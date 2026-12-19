# ADR-0055: Wasm/web desbloqueado — ONNX Runtime fora do wasm, sem `dart:io` no arranque e escopo declarado

**Status**: **Aceito pelo dono em 2026-12-18** ("Prossiga … por fim o desbloqueio do wasm/web"). Implementado o desbloqueio do build e do arranque; o filesystem do wasm32-unknown-unknown fica declarado como GAP do alvo web.
**Data**: 2026-12-18
**Repositório(s) afetado(s)**: kentron-music
**Relaciona-se com**: [ADR-0007](0007-ponte-rust-flutter.md) (ponte/wasm web), [ADR-0008](0008-native-assets-em-vez-de-cargokit.md) (native assets × web) e [ADR-0027](0027-distribuicao-dos-pesos-do-separador.md) (pesos ONNX).

## Contexto

O `scripts/e2e-web.sh` falhava no clipboard; ao investigar, o app web **nem inicializava**: `web/pkg/kentron_ffi*.js/wasm` era de 2026-11-20 (anterior aos bindings atuais) e `flutter_rust_bridge_codegen build-web --release` falhava em `ort-sys@2.0.0-rc.15: no prebuilt binaries available for target wasm32-unknown-unknown`. Além disso, mesmo com o wasm novo o `main()` estourava em `dart:io` (`File.existsSync()` no web → `_Namespace`/UnsupportedError) em `carregarIdioma()` e `carregarSistema()`.

## Decisão

1. **`ort` só compila fora do wasm**: `crates/mir_engine/Cargo.toml` move `ort` para `[target.'cfg(not(target_arch = "wasm32"))'.dependencies]`. As três superfícies que dependem dele — `identidade_descritor.rs` (classificação de material), `stems_onnx.rs` (separação) e `pitch_polifonico.rs` (transcrição polifônica) — ficam com `#[cfg(not(target_arch = "wasm32"))]` nas funções ORT e ganham **stubs de abstenção** no wasm (`Err("… indisponível no alvo web")`), mantendo as partes puras (features, constantes, caminhos, decodificação) compilando. Testes e binários nativos não mudam.
2. **`dart:io` fora do arranque web**: as leituras/gravações de `ajustes.json` em `idioma.dart`, `sistemas_de_notacao.dart`, `grafia.dart`, `aceitar_da_banda.dart`, `preferencias_do_estudo.dart` e `preferencias_da_partitura.dart` devolvem o padrão (ou não gravam) quando `kIsWeb` — o alvo web não persiste (decisão de escopo) e não pode estourar em `File`. `main()` segue com `HomePage`/`ProjecaoApp`.
3. **`scripts/e2e-web.sh` atualizado ao alvo real**: além de `flutter build web --release`, confere que `web/pkg/kentron_ffi_bg.wasm` existe e não é mais velho que a ponte/bindings (senão manda rodar `build-web`); a prova Playwright percorre **início → bootstrap da projeção por URL (`?projecao=`) → etapa 1 da importação**, exigindo capturas não brancas e nenhum `pageerror` fatal. O passo antigo de "Abrir cifra → Copiar link → clipboard" saiu porque o leitor/biblioteca dependem de `std::fs` (abaixo).
4. **Escopo web declarado**: o alvo `wasm32-unknown-unknown` não tem `std::fs` (`std::fs` → "operation not supported on this platform"): Biblioteca/importação que grava não funcionam no navegador hoje. O que é suportado e provado: **início**, **projeção por URL (OBS/segunda tela)**, a **casca da importação (etapa 1)** e, desde 2026-12-18 (item 3), a **leitura por URL** `?cifra=<base64url do ChordPro>` (`cifraDaUrl`/rota no `main.dart`) com o **copiar link de projeção** sobre ela (clipboard verificado no `scripts/e2e-web.sh`: contém `?projecao=<b64>`). O FS virtual em JS/OPFS para Biblioteca/gravação segue no PENDING.

## Consequências

**Ganhos**

- `flutter_rust_bridge_codegen build-web --release` compila e gera `web/pkg` (1,8 MB); o app web carrega o bridge, inicializa e desenha.
- `scripts/e2e-web.sh` volta a ser prova verde em navegador real (Chromium/Playwright) para o que o web entrega; capturas `home.png`/`importacao.png`/`bootstrap-url.png` não brancas.
- O núcleo nativo (macOS/Android/iOS/Windows) não perde nada: ORT segue igual fora do wasm.

**Custos e limites declarados**

- No web, as funções de modelo (separação/classificação/polifonia) **abstêm** com erro legível; não há ONNX Runtime no wasm.
- Sem `std::fs`, Biblioteca/leitor/gravação de análise não funcionam no web; o script e2e-web não cobre o leitor/clipboard até existir FS web.
- `kIsWeb` nos ajustes significa que as escolhas de interface (idioma, sistema, acentos, preferências) **não persistem** no navegador (o alvo web já era declarado sem persistência).
- O alvo `wasm32-unknown-unknown` continua exigindo nightly + `rust-src` (`-Z build-std`) para o build-web, como antes.
- A prova foi feita em Chromium headless via Playwright; Safari/Firefox não foram exercitados.

## Validação exigida (e feita)

- **Build wasm:** `cargo +nightly -Z build-std=std,panic_abort check -p kentron_ffi --release --target wasm32-unknown-unknown` sem erros/avisos; `flutter_rust_bridge_codegen build-web --dart-root . --rust-root ../../crates/kentron_ffi --release` gera `web/pkg` (`kentron_ffi_bg.wasm` 1,8 MB).
- **Navegador:** `./scripts/e2e-web.sh` verde: início, projeção por URL e etapa 1 da importação com capturas não brancas e `falhas: []`; `flutter build web --release` compila.
- **Nativo/regressão:** `flutter analyze` limpo; `flutter test` verde; `scripts/ci-local.sh` completo verde (inclui `cargo test`, clippy e APK debug).
- **Mutações/sentido negativo:** antes do cfg de `ort`, o build-web falhava com o erro de `ort-sys` colado no PENDING; sem o guard `kIsWeb` em `idioma.dart`, a página ficava branca com `pageerror: Error` (capturas brancas registradas).

## Referências

- [ADR-0007](0007-ponte-rust-flutter.md) · [ADR-0008](0008-native-assets-em-vez-de-cargokit.md) · [ADR-0027](0027-distribuicao-dos-pesos-do-separador.md) · [ADR-0054](0054-importacao-em-cinco-etapas.md)
- [Insight da execução](../insights/2026-12-18-importacao-em-etapas-e-wasm-web.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
- [E-010 — Plataformas: Windows e resíduo web](../epics/E-010-plataformas-windows-e-residuo-web.md) — vínculo criado na triagem do PENDING de 2026-12-19.
