# ScorePage como player — compasso ativo, cursor e auto-rolagem

**Data:** 2026-12-18. **Pedido do dono:** "Ok.. prossiga", dando seguimento à fila proposta depois da ADR-0048 (persistência) — a próxima etapa era o player de partitura/tablatura.

## O que entrou

- **Player na `ScorePage`:** `criarEngine` injetável (default `JustAudioEngine`), aberto quando a notação carrega com compassos e há `caminho` (ou quando a polifônica chega depois). Controles no cabeçalho: play/pause, slider de progresso com busca, tempo `m:ss / m:ss` e velocidade `0.5×/0.75×/1×` (`definirVelocidade`, time-stretch preserva o tom). Erro ao abrir o áudio aparece em `scorePlayerError`; `dispose` pausa/libera.
- **Compasso/fração (`score_renderer.dart`):** `duracaoDoCompassoEmSegundos` (BPM = semínima; `ticksDaBarra × 60/bpm/4`), `compassoEm`, `fracaoNoCompassoEm`; fora dos compassos → `null`.
- **Realce/cursor:** painters de pauta e tablatura recebem `compassoAtivo`/`fracaoNoCompasso`; fundo `primary` alfa 0,14 no compasso ativo e linha vertical de 2 px na fração; `shouldRepaint` inclui os campos. Cabeçalho mostra `Compasso {atual} de {total}` (`Key('score-cursor-N')`).
- **Auto-rolagem:** `ScoreRenderer` virou stateful com `ScrollController` (`Key('score-scroll')`) e anima até `sistema × alturaDoSistema` (128 px pauta / 108 px tab) quando o compasso ativo ou o modo muda.
- **Cabeçalho em duas linhas:** a primeira tem os metadados (Tom/Compasso/Andamento/Compassos/Notas) em rolagem horizontal; a segunda tem **Instrumento + Partitura polifônica (piano) + Partitura|Tablatura** numa `Row` dentro de `FittedBox(scaleDown)` (`score-controles`), que encolhe a linha inteira no celular em vez de quebrar; em 390×844 os três cabem e ficam com o mesmo centro vertical.
- **ARBs:** `scoreActiveBar` (com placeholders `atual`/`total`) e `scorePlayerError` (placeholder `erro`) em pt/en/es.

## Provas

- `score_page_test.dart`: testes já existentes agora injetam `MotorDuble`; +5 novos: helpers de duração/compasso/fração; player (play/pause, velocidade 0,75×, posição 2,5 s → `Compasso 2 de 2` + slider chama `buscar`); auto-rolagem com 12 compassos em 600×700 (`score-cursor-8`, `Compasso 9 de 12`, offset > 0); falha de áudio mostra o erro; Instrumento/polifônica/modos na mesma linha em 390×844.
- **Mutações:** duração `/ 2` reprova o teste de compasso; sem `_agendarRolagem` reprova o de auto-rolagem; sem `definirVelocidade` reprova o de velocidade. Restaurados, verdes.
- **Plataforma:** novo `integration_test/score_plataforma_test.dart` com `JustAudioEngine` real e WAV temporário de 6 s passou em **Android 16 (API 36, emulador)** e **iOS 27.2 (simulador iPhone 18 Pro)**: o cursor foi do compasso 1 ao 2 com capturas `score-01-inicio` e `score-02-compasso-2`. Dispositivos virtuais encerrados (`adb devices`/`simctl booted` vazios).
- **Host:** `flutter analyze` limpo; Flutter **922 verdes (5 pulados)**; `scripts/ci-local.sh` completo verde.

## Limites

- Sem contagem regressiva/loop A–B na `ScorePage` nesta fatia (seguem no Estudo guiado).
- Cursor em tempo uniforme pelo BPM/fórmula da notação; não segue tempo expressivo (ADR-0042).
- BPM assumido como semínima; sem persistência da velocidade; aparelhos físicos/LAN em N-4/D2.

## Referências

- [ADR-0049](../adr/0049-score-player-compasso-cursor-autorolagem.md) · [ADR-0048](../adr/0048-estudo-guiado-preferencias-persistidas.md) · [ADR-0044](../adr/0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
