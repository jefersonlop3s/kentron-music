# Player da `ScorePage` — loop A–B, contagem de um compasso e velocidade persistida

**Data:** 2026-12-18. **Pedido do dono:** "Prossiga nestas fatias", sobre a opção 2 da proposta depois da ADR-0049 (fechar a paridade do player da partitura).

## O que entrou

- **Loop A–B:** `score-loop-a`, `score-loop-b`, rótulo `score-loop` ("Loop A-B" ou "Loop A-B: m:ss–m:ss") e `score-loop-clear`; `_aplicarLoop` chama `PlayerEngine.definirLoop(a, b)` só quando `b > a`, e `definirLoop(null, null)` ao marcar pela metade/limpar. Erro do player vai para `scorePlayerError`.
- **Contagem de um compasso:** `score-contagem` no padrão da ADR-0044 — `batidasDaContagem('${compassoNum}/${compassoDen}')` (4 pulsos sem numerador legível), decrementa N→1 e só então `_tocarAgora` (aplica velocidade e `tocar`). Play durante a contagem cancela. Dispara quando há BPM válido e o play é pedido depois de: busca pausada (`_pedeContagem`), `EstadoPlayer.concluido`, ou loop válido marcado/limpo pausado.
- **Contagem no tempo que se ouve:** intervalo por batida = `60000 / (bpmDaNotação × velocidade)` ms. 120 BPM a 1× = 500 ms; a 0,5× (60 BPM efetivo) = 1 s. Usa a notação visível (inclusive a polifônica).
- **Velocidade persistida:** novo `preferencias_da_partitura.dart` com `chaveVelocidadeDaPartitura = 'score_velocidade'`, catálogo `{0.5, 0.75, 1.0}`, leitura tolerante (ausente/JSON quebrado/tipo errado/valor fora → 1.0) e gravação que preserva as demais chaves do `ajustes.json`. `ScorePage.raiz` injetável; carrega no `initState` (o seletor já abre em 0,75×, por exemplo) e grava a cada troca. Falha de gravação: a escolha vale na sessão e um `SnackBar` (`scorePrefsSaveFailed` + erro, pt/en/es) avisa — fail-loud.
- **Sem mudança no caminho comum:** play/pause sem busca/loop/fim continua imediato; sem metrônomo/clique audível nesta tela.

## Provas

- `preferencias_da_partitura_test.dart` (3): sem arquivo → 1.0; grava 0.75 e lê, preservando `idioma`/`estudo_visao`; inválidos (`3.0`, texto, JSON quebrado) → 1.0 e `0.5` válido sobrevive.
- `score_page_test.dart` (+5): velocidade persistida abre em 0,75× e a troca grava 0,5 preservando `idioma`; loop A–B grava no player, mostra `Loop A-B: 0:02–0:03`, conta 4→3 e só então toca (motor ainda não tocava); a 0,5× o primeiro tique leva 1 s; limpar chama `definirLoop(null, null)` e volta a "Loop A-B"; caminho bloqueado para gravar mostra `scorePrefsSaveFailed` e mantém 0,75× na sessão. Os 15 testes anteriores da tela seguem passando (todos com `raiz` temporária).
- **Mutações:** contagem com `resumo.bpm` sem `× _velocidade` reprova; desligar a contagem para loop reprova; `salvarVelocidadeDaPartitura` não chamado reprova; `_limparLoop` sem `_aplicarLoop` reprova; gravar mapa só com a própria chave reprova. Restaurados, verdes.
- **E2E `integration_test/score_plataforma_test.dart`** (estendido, `JustAudioEngine` real + WAV temporário): grava 0,75× no `ajustes.json` da raiz temporária, marca A–B no áudio real, busca para 3 s enquanto pausado (garante B > A mesmo sem quadro novo do stream **na pausa**; o stream não emite novo `Duration` se o play/pause ocorre entre ticks), contagem de um compasso aparece e some quando o áudio retoma, limpar loop volta a "Loop A-B", e a tela reaberta já mostra 0,75×. Passou em Android 16 (API 36) e iOS 27.2; dispositivos virtuais encerrados.
- `flutter analyze`, `check_arb`, `verificar_l10n --arquivo`, refs/ADR/docs e Flutter **932 verdes (5 pulados)**; `scripts/ci-local.sh` completo verde.

## Limites

- Sem clique/metrônomo audível na contagem da `ScorePage` (só visual).
- Só a velocidade persiste; loop e posição são da sessão.
- Sem contagem ao retomar de pausa comum (play/pause sem busca/loop/fim).
- Contagem segue a grade uniforme BPM da notação × velocidade (não o tempo expressivo da ADR-0042).
- Aparelhos físicos/LAN em N-4/D2.

## Referências

- [ADR-0051](../adr/0051-score-player-loop-contagem-velocidade.md) · [ADR-0049](../adr/0049-score-player-compasso-cursor-autorolagem.md) · [ADR-0044](../adr/0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md) · [ADR-0048](../adr/0048-estudo-guiado-preferencias-persistidas.md)
- [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
