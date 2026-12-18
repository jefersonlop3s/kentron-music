# Estudo guiado — controles de acordes compactos

**Data:** 2026-12-18. **Pedido do dono:** "A parte de afinação, diagrama, poderia ser um submenu no ensaio ou serem um select para ocupar menos espaço." Escolhidos os **seletores** (sem esconder os diagramas num submenu).

## O que mudou

- `EstudoGuiado`, na visão Violão, trocou os `ChoiceChip`s de visão (3) e de afinação (4) por três `DropdownButton` densos em **uma única `Row`** (`Expanded` flex 3/6/3, `isExpanded: true`, fonte 14 e reticências se faltar largura), cada um com rótulo pequeno acima:
  - `estudo-visao`: **Violão**, **Teclado**, **Ocultar**;
  - `estudo-afinacao`: as quatro `kAfinacoes` (E standard, E♭, Drop D, DADGAD / open);
  - `estudo-capotraste`: **Não** (0) e o **número do traste** (`1`…`7`); `studyCapoNone` = Não/None/No e `studyCapoFret` = `{casa}`.
- Em Teclado/Ocultar, afinação e capotraste somem; em Ocultar fica só o seletor de visão, título e (fora de Violão) a nota correspondente. Drop D/DADGAD continuam refazendo o desenho pelo motor.
- ARBs: `studyGuidedTuning` encurtado para **Afinação/Tuning/Afinación**; nova `studyDiagramView` (**Visualização/View/Vista**).
- Os três seletores ficam **sempre na mesma linha** (a `Row` não quebra); em 390×844 o teste confere o mesmo `dy` para os três. Em Teclado/Ocultar fica só Visualização com `Spacer`.

## Provas

- `study_page_test.dart` ajustado para abrir os seletores (`estudo-afinacao` → Drop D 73,416 Hz / DADGAD 293,665 Hz; `estudo-visao` → Teclado/Ocultar/Violão), conferindo que afinação/capotraste somem em Teclado/Ocultar e voltam ao Violão; teste novo em 390×844 confere a linha única e o capotraste `Não`/`2`; `palhetada_do_estudo_test.dart` segue verde.
- `integration_test/estudo_guiado_plataforma_test.dart` passou em **Android 16 (API 36, emulador)** e **iOS 27.2 (iPhone 18 Pro)** com a ponte Rust real; capturas regeneradas no layout compacto (`01-diagramas`…`07-dadgad`). Dispositivos virtuais encerrados (`adb devices`/`simctl booted` vazios).
- Host: `flutter analyze` limpo; Flutter **911 verdes (5 pulados)**; `check_arb`, `verificar_l10n`, refs/ADR/docs e `scripts/ci-local.sh` verdes.

## Limites

- Afinação/capotraste exigem dois toques (abrir + opção); Drop D/DADGAD só aparecem ao abrir o menu de Afinação; em tela muito estreita o texto pode truncar com reticências, sem quebrar a linha.
- Não é submenu nem página; escolha continua sem persistência.
- Teclado segue concert e sem afinação/capotraste; `ChordDictionaryPage` inalterado; físicos/LAN em N-4/D2.

## Referências

- [ADR-0047](../adr/0047-estudo-guiado-controles-compactos.md) · [ADR-0046](../adr/0046-estudo-guiado-palhetada-e-afinacoes.md) · [ADR-0045](../adr/0045-estudo-guiado-teclado-e-ocultar-desenho.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
