# Importação em 5 etapas e desbloqueio do wasm/web

**Data:** 2026-12-18. **Pedido do dono:** "Prossiga com a resolução da importação em 5 etapas, depois o gap é por fim o desbloqueio do wasm/web."

## 1. Importação em 5 etapas (ADR-0054)

- `AudioImportPage` agora abre em `PassosDeFluxo` (default `emEtapas: true`) com **Arquivo → Separação → Letra → Cifra → Pronto** e rodapé Voltar/Continuar (`Key('import-ir-estudo')` no Pronto).
- Travas: 1 só avança com `resumo` e análise parada; 2 precisa de `_stems` **e** `_grupos` (o "Ver os cinco stems"); 3 precisa de letra digitada/transcrita **ou** o `FilterChip` "Sem letra" (`import-sem-letra`); 4 precisa do `CheckboxListTile` "Confirmo a cifra e o tom" (`import-confirmar-cifra`); 5 é o fim. Voltar preserva o estado; escolher novo áudio zera etapa/sem-letra/confirmação.
- As seções foram preservadas como listas (`arquivoFinal`, `separacao`, `letra`, `cifra`, `pronto`); `emEtapas: false` desenha a mesma lista corrida para os 54 testes de conteúdo das seções. Novos testes `audio_import_etapas_test.dart` (2) usam o fluxo de verdade e cobrem as travas, o Voltar e a falha de análise. Mutações nas três travas reprovam (etapa 2 sem `_grupos`, etapa 3 sempre `true`, etapa 4 sempre `true`).
- Retratos (`test/telas_retrato_test.dart` com `--dart-define=RETRATO=true`) regerados e reproduzidos sem update — `tela_importacao.png` agora mostra a etapa 1.

## 2. Wasm/web (ADR-0055)

- **Bloqueio medido:** `web/pkg` era de 2026-11-20 e não casava com os bindings; `build-web` falhava em `ort-sys@2.0.0-rc.15: no prebuilt binaries available for target wasm32-unknown-unknown`; mesmo com wasm novo, o app web ficava branco (`pageerror: Error`) porque `main()` lia `ajustes.json` com `dart:io` (`File.existsSync` → UnsupportedError) em `carregarIdioma()`.
- **Correção:** `ort` virou dependência só de alvo não-wasm; `identidade_descritor`, `stems_onnx` e `pitch_polifonico` mantêm as partes puras e ganham stubs de abstenção no wasm (`Err("… indisponível no alvo web")`); os loaders de `ajustes.json` (`idioma`, `sistema`, `acidentes`, `aceitar_da_banda`, `preferencias_do_estudo`, `preferencias_da_partitura`) retornam padrão/no-op com `kIsWeb`; `cargo +nightly -Z build-std=std,panic_abort check -p kentron_ffi --release --target wasm32-unknown-unknown` passa sem avisos e `flutter_rust_bridge_codegen build-web … --release` gera `web/pkg` (1,8 MB).
- **E2E web:** `scripts/e2e-web.sh` agora confere a frescura do wasm contra a ponte/bindings e prova em Chromium/Playwright: início, bootstrap `?projecao=` (OBS/segunda tela) e etapa 1 da importação, com capturas não brancas e `falhas: []`. O passo antigo "Abrir cifra → copiar link" saiu porque o leitor/biblioteca dependem de `std::fs`, que o `wasm32-unknown-unknown` não tem ("operation not supported on this platform"): o GAP residual do web é o filesystem (FS virtual JS/OPFS ou rota de leitura por URL); o clipboard do link só volta à prova quando isso existir. **Atualizado em 2026-12-18 (item 3):** a rota `?cifra=<base64url>` abre o leitor sem disco e o `scripts/e2e-web.sh` voltou a provar leitura + clipboard (ícone de corrente copia `?projecao=<b64>`), com `leitor-url.png` não branca e `falhas: []`; Biblioteca/gravação por FS virtual/OPFS seguem o que falta no web.

## Provas

- `flutter analyze` limpo; Flutter **953 verdes (5 pulados)** (951 + 2 do fluxo); `cargo test -p kentron_ffi` (218) e `band_link` (34); `scripts/ci-local.sh` completo verde.
- `scripts/e2e-web.sh` verde (`home.png`, `importacao.png`, `bootstrap-url.png` não brancas; `falhas: []`).
- Retratos: `flutter test test/telas_retrato_test.dart --dart-define=RETRATO=true` estável após `--update-goldens`.
- `cargo +nightly … --target wasm32-unknown-unknown check` sem erros/avisos e `build-web` concluído.

## Limites / próximos

- Paginação de Biblioteca/Agenda (a outra metade do insight de 2026-12-10) segue aberta.
- Web: sem `std::fs`; Biblioteca/gravação e FS virtual/OPFS fora do alvo (leitura por URL e clipboard do link provados em 2026-12-18); ONNX abstém no wasm; o build-web exige nightly+rust-src.
- O modo `emEtapas: false` é costura de teste; o produto usa o fluxo.

## Referências

- [ADR-0054](../adr/0054-importacao-em-cinco-etapas.md) · [ADR-0055](../adr/0055-wasm-web-sem-ort-e-sem-disco.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
