# ADR-0051: Player da `ScorePage` — loop A–B, contagem de um compasso e velocidade persistida

**Status**: **Aceito pelo dono em 2026-12-18** ("Prossiga nestas fatias", sobre a opção 2 proposta depois da ADR-0049: paridade do player da `ScorePage`). Implementado.
**Data**: 2026-12-18
**Repositório(s) afetado(s)**: kentron-music
**Relaciona-se com**: [ADR-0044](0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md) (loop/contagem do Estudo), [ADR-0048](0048-estudo-guiado-preferencias-persistidas.md) (padrão de preferências no `ajustes.json`) e [ADR-0049](0049-score-player-compasso-cursor-autorolagem.md) (player, cursor e os limites então declarados: sem contagem/loop e velocidade sem persistência).

## Contexto

A ADR-0049 entregou a `ScorePage` tocando a gravação com play/pause, busca, tempo e velocidade `0,5×/0,75×/1×`, compasso ativo, cursor e auto-rolagem — e declarou dois limites: **não havia loop A–B nem contagem de um compasso** (que já existem no Estudo guiado, ADR-0044) e **a velocidade não persistia** (não havia chave no `ajustes.json`). Para estudar um trecho da partitura, o músico precisava pausar e buscar manualmente, e voltava sempre em 1× ao reabrir a tela.

## Decisão

### 1. Loop A–B e contagem no mesmo player

- `ScorePage` guarda `_loopA`/`_loopB` marcados na posição corrente e aplica `PlayerEngine.definirLoop(a, b)` quando `b > a`; marcar só A ou B (ou limpar) chama `definirLoop(null, null)`. O botão de limpar (`score-loop-clear`) existe quando ao menos um marcador está posto; o rótulo `score-loop` mostra `Loop A-B` ou `Loop A-B: m:ss–m:ss`.
- **Contagem de um compasso** (`score-contagem`), no padrão da ADR-0044: `batidasDaContagem` a partir do numerador de `compassoNum/compassoDen` da notação (sem numerador legível → 4 pulsos), decrementando de N até 1; o áudio só começa quando a contagem zera (`_tocarAgora`). Uma tecla de play durante a contagem **cancela** a contagem e mantém pausado.
- A contagem é disparada quando há `bpm` válido e o play é pedido depois de: (a) uma **busca** estando pausado (`_buscar` liga `_pedeContagem`); (b) a gravação ter chegado ao **fim** (`EstadoPlayer.concluido`); (c) um **loop válido** ter sido marcado/limpo estando pausado (`_aplicarLoop`). Tocar/pausar sem essas condições continua imediato (não muda o comportamento das fatias anteriores).
- **A contagem respeita a velocidade escolhida:** o intervalo de cada batida é `60000 / (bpmDaNotação × velocidade)` ms. A 120 BPM em 1× são 500 ms por batida; em 0,5× (60 BPM efetivo) passa a 1 s. O compasso da contagem é o da notação visível (inclusive a polifônica, quando aberta).
- O `dispose` cancela o timer; o estado `_tocando` continua refletindo o player (a contagem não marca tocando).

### 2. Velocidade persistida no `ajustes.json`

- Novo `preferencias_da_partitura.dart` com a chave `score_velocidade` (valor numérico em `{0.5, 0.75, 1.0}`), leitura **tolerante** (arquivo ausente, JSON quebrado, tipo errado ou valor fora do catálogo → `1.0`) e gravação que **preserva as outras chaves** do `ajustes.json` (idioma, sistema, acidentes, preferências do Estudo, banda, modelo…), no mesmo padrão de `preferencias_do_estudo.dart`.
- `ScorePage` ganhou `raiz` injetável (default a pasta de dados real do app): carrega a velocidade no `initState` (o controle já abre em 0,75× se foi o salvo) e grava a cada troca. **Fail-loud:** se a gravação falhar, a escolha **vale na sessão** e um `SnackBar` (`scorePrefsSaveFailed` + erro) avisa; não há fallback silencioso.
- `_tocarAgora` continua aplicando `definirVelocidade(_velocidade)` antes de `tocar()`, então a velocidade carregada vale já no primeiro play.

## Consequências

**Ganhos**

- A partitura/tablatura ganha a mesma rotina de estudo do Estudo guiado: marcar um trecho e retomar com um compasso de contagem, e a velocidade sobrevive a fechar a tela/app.
- A contagem é coerente com o que se ouve: em velocidade reduzida as batidas são mais lentas, em vez de contar em um andamento que a gravação não está tocando.
- Tudo hermético: `PlayerEngine` e `raiz` injetáveis; helpers puros de duração/compasso/fração seguem testados na ADR-0049.
- O `ajustes.json` continua um arquivo único: a chave nova não apaga as existentes.

**Custos e limites declarados**

- **Sem metrônomo/clique audível na contagem da `ScorePage`:** a contagem é visual (como o texto/número), diferentemente do clique opcional do Estudo; não há som de batida nesta fatia.
- **Sem persistência do loop A–B nem da posição:** só a velocidade sobrevive; loop e posição são da sessão.
- A contagem da `ScorePage` usa o BPM da notação × velocidade uniformes (não segue tempo expressivo, ADR-0042); em gravação com rubato, a contagem segue a grade.
- **Sem contagem ao retomar da pausa comum** (play/pause sem busca, sem loop e sem ter chegado ao fim) — decisão para não atrasar o uso normal do player; se o Dono quiser, é uma condição a acrescentar.
- A `ScorePage` continua sem `PlayerEngine` quando não há notação com compassos/caminho; nesse caso os controles de loop/contagem não existem.
- Físicos/LAN em N-4/D2.

## Validação exigida (e feita)

- **Unitário:** `preferencias_da_partitura_test.dart` (3): sem arquivo → 1×; grava/lê 0,75 preservando `idioma`/`estudo_visao`; valores inválidos (`3.0`, texto, JSON quebrado) caem em 1× e o 0,5 válido sobrevive.
- **Widget:** `score_page_test.dart` (+5): velocidade persistida abre em 0,75× e a troca grava 0,5 preservando `idioma`; loop A–B grava no player, mostra `Loop A-B: 0:02–0:03`, a contagem de 4/4 (4→3) e só então toca; a contagem a 0,5× dobra o intervalo (1 s por batida); limpar o loop chama `definirLoop(null, null)`; falha de gravação (caminho bloqueado) mostra `scorePrefsSaveFailed` e mantém 0,75× na sessão.
- **Mutações:** contagem ignorando a velocidade (`resumo.bpm` sem `× _velocidade`) reprova o teste de 0,5×; desligar a contagem para loop reprova o teste de loop/contagem; não chamar `salvarVelocidadeDaPartitura` reprova o teste de persistência; `_limparLoop` sem `_aplicarLoop` reprova o teste de limpar; gravar só a própria chave reprova o teste de preservação.
- **Plataforma:** `integration_test/score_plataforma_test.dart` (estendido) com `JustAudioEngine` real e WAV temporário em Android 16 (API 36) e iOS 27.2: velocidade 0,75× gravada em `ajustes.json`, loop A–B real, contagem de um compasso até o áudio retomar e reabertura da tela já em 0,75×; dispositivos virtuais encerrados.
- **Gates:** Flutter **932 verdes (5 pulados)**; `flutter analyze`, ARBs/l10n, refs/ADR/documentação e `scripts/ci-local.sh` completos verdes.

## Referências

- [ADR-0044](0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md) · [ADR-0048](0048-estudo-guiado-preferencias-persistidas.md) · [ADR-0049](0049-score-player-compasso-cursor-autorolagem.md)
- [Insight da execução](../insights/2026-12-18-score-loop-contagem-velocidade.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
