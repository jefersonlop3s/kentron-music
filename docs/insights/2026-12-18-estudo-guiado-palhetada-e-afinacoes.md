# Estudo guiado — palhetada no pulso e Drop D/DADGAD à vista

**Data:** 2026-12-18. **Pedido do dono:** "Prossiga nas próximas etapas" e "E mostre acordes em Drop D, DADGAD também", na sequência do rótulo **Violão** (ADR-0045).

## O que entrou

- **Afinações à vista:** na visão Violão, `EstudoGuiado` trocou o `DropdownButton` de afinação por `ChoiceChip`s com `E standard`, `Meio tom abaixo (E♭)`, `Drop D` e `DADGAD / open`, com `ValueKey('estudo-afinacao-<id>')`; cada um chama o mesmo `_mudouAfinacao` e refaz o desenho pelo `dicionarioDeAcordes` com as cordas soltas em Hz. O capotraste segue no dropdown. Nos modos Teclado e Ocultar a fileira não aparece; voltar ao Violão a restaura.
- **Palhetada de estudo:** novo `palhetada_do_estudo.dart` com `batidasDePalhetada`, `PadraoDePalhetada`, `padroesDePalhetada`, `indiceDoGolpe` e `PalhetadaDoEstudo`.
  - Numerador de `{time}` (`4/4`→4, `3/4`→3, `6/8`→6); sem compasso legível, 4 pulsos com aviso `studyStrumNoMeter` (não afirma compasso).
  - Grade de dois espaços por pulso (tempo e contratempo); padrões `down` (para baixo com pausas), `alternate` (baixo/cima) e `syncopated` (só para 3, 4, 6 pulsos). Catálogo local, escolhido no dropdown `estudo-palhetada-padrao`.
  - Golpe atual = `floor(segundos × bpm_detectado/60 × 2) mod espaços`; usa o BPM detectado sobre a posição de mídia (a velocidade do player escala a posição), só acende com `tocando`; cada espaço tem `palhetada-slot-i` e o atual `palhetada-ativa`.
  - Faixa no cabeçalho fixo abaixo do agora × depois, visível apenas com BPM; sem som de palhetada e sem detecção no áudio.
- **ARBs:** 5 chaves novas em pt/en/es (`studyStrumTitle`, `studyStrumPatternDown`, `studyStrumPatternAlternate`, `studyStrumPatternSyncopated`, `studyStrumNoMeter`).

## Provas

- `palhetada_do_estudo_test.dart` (**5 testes**): numerador; catálogo 3/4/6/5 e meios pulsos; índice periódico; widget com golpe atual, troca para "Alternado" e ícones; parado/3-4/sem compasso.
- `study_page_test.dart` (tuning test atualizado + **1 novo**): Drop D (73,416 Hz) e DADGAD (293,665 Hz) pelos chips, ausentes em teclado/ocultar e de volta no Violão; palhetada acesa no slot 0 ao tocar e no slot 1 em 250 ms a 120 BPM.
- **Mutações:** `_mudouAfinacao(0)` reprova DADGAD; palhetada acesa parada reprova o teste de tela; sem `×2` no índice reprova os meios pulsos. Restaurados, verdes.
- **E2E real:** `integration_test/estudo_guiado_plataforma_test.dart` passou em **Android 16 (API 36, emulador)** e **iOS 27.2 (simulador iPhone 18 Pro)** com a ponte Rust; o teste agora toca, confere `Palhetada` e `palhetada-ativa` e gera `estudo-guiado-06-drop-d` e `estudo-guiado-07-dadgad` (além de `01`–`05`). Dispositivos virtuais encerrados por `scripts/encerrar-dispositivos.sh` (`adb devices`/`simctl list devices booted` vazios).
- **Host:** `flutter analyze` limpo; suíte Flutter **910 verdes (5 pulados)**; `scripts/ci-local.sh` completo verde registrado no CHANGELOG/CONCLUSION.

## Limites

- Palhetada é guia visual, sem som próprio e sem detecção no áudio; o padrão não persiste nem é guardado por obra/seção.
- Sincopado só em 3, 4 e 6 pulsos; sem compasso, 4 pulsos explícitos; destaque segue a posição publicada pelo player (stream ~200 ms), não um relógio de 5 ms.
- Afinações à vista são do Violão; Teclado segue concert e não usa afinação/capotraste.
- `ChordDictionaryPage` segue com os chips de afinação que já tinha e sem o teclado; aparelhos físicos/LAN em N-4/D2.

## Referências

- [ADR-0046](../adr/0046-estudo-guiado-palhetada-e-afinacoes.md) · [ADR-0045](../adr/0045-estudo-guiado-teclado-e-ocultar-desenho.md) · [ADR-0044](../adr/0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
