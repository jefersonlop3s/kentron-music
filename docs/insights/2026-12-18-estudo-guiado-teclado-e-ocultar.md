# Estudo guiado — teclado e ocultar o desenho do acorde

**Data:** 2026-12-18. **Pedido do dono**, logo depois da primeira fatia da ADR-0044: "prossiga. Adicione opção de ocultar desenho do acorde e também visualização para teclado".

## O que entrou

- **Visões no bloco de acordes:** `VisaoDeDiagrama { braco, teclado, oculto }` com `ChoiceChip`s (`Violão`, `Teclado`, `Ocultar`) no `EstudoGuiado`.
  - **Violão:** o comportamento anterior (afinação + capotraste + `DiagramaDoBraco`).
  - **Teclado:** `TecladoDoAcorde`; afinação/capotraste somem e o motor recebe o **acorde escrito** (não a forma transposta); texto `studyKeyboardNote` explica que afinação/capotraste valem para o braço.
  - **Ocultar:** sem desenhos, seletores ou progresso — só título e visão; o estado de afinação/capotraste é preservado ao voltar ao violão.
- **`teclado_do_acorde.dart`:** `classeDeNota` (C–B com `#`/`b`/`♯`/`♭` → 0–11, `null` fora do formato) e `TecladoDoAcorde` (uma oitava C4–B4, 7 brancas + 5 pretas; fundamental em `secondary`, demais notas do motor em `primary`; teclas pretas do acorde mostram a grafia do motor, ex. `Db`; teclas fora ficam neutras).
- **Cartão de teclado:** 188 px de largura (braço 124), lista as notas abaixo (`C · E · G`), mantém o destaque de acorde ativo (`estudo-diagrama-ativo`) e mostra a abstenção quando o motor abstém (`motivo` ou `notas` vazias).
- **Composição:** o teclado usa `AcordeComPosicoes.notas`/`raiz` do próprio motor; não calcula intervalos nem escolhe voicing. Uma oitava de classes de altura, não a oitava da mão.
- **ARBs:** 4 chaves novas em pt/en/es (`studyDiagramFretboard`, `studyDiagramKeyboard`, `studyDiagramHidden`, `studyKeyboardNote`).

## Provas

- `teclado_do_acorde_test.dart`: `classeDeNota` (sustenido/bemol/variantes e recusas); teclado com fundamental em `secondary`, notas do acorde em `primary` e teclas neutras; tecla preta `Db` com a grafia do motor. **3 testes**.
- `study_page_test.dart` (+1): Violão → capo 2 (`Bb/F`) → Teclado (`C/G` escritos, 2 `TecladoDoAcorde`, sem `estudo-afinacao`/`estudo-capotraste`, notas `C · E · G` e `G · B · D`) → Ocultar (zero desenhos, título e visão visíveis) → Violão (capo e `forma Bb` de volta).
- **Mutações:** teclado usando `_formas` reprova (recebe `Bb/F` em vez de `C/G`); desligar o curto-circuito de `oculto` e a guarda da fileira reprova (desenho reaparece). Restaurados, verdes.
- **Plataforma:** `estudo_guiado_plataforma_test.dart` com a ponte Rust real passou em **Android 16 (API 36, emulador)** e **iOS 27.2 (iPhone 18 Pro)**; capturas novas `estudo-guiado-04-teclado` e `estudo-guiado-05-oculto`. Dispositivos virtuais encerrados por `scripts/encerrar-dispositivos.sh`; `adb devices` e `simctl list devices booted` vazios.
- **Host:** `flutter analyze` limpo; suíte Flutter **904 verdes (5 pulados)**; ARBs/l10n, refs/ADR/docs e `scripts/ci-local.sh` verdes.

## Limites

- Teclado = classes de altura em uma oitava, não voicing/inversão/registro.
- Afinação e capotraste continuam sendo do braço; o teclado mostra o acorde escrito (concert) e a gravação não muda de tom.
- Ocultar/visão não persistem entre telas; o `ChordDictionaryPage` continua só com o braço.
- Sem acordes no relatório não há bloco; aparelhos físicos seguem em N-4/D2.

## Referências

- [ADR-0045](../adr/0045-estudo-guiado-teclado-e-ocultar-desenho.md) · [ADR-0044](../adr/0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
