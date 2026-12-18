# ADR-0049: Partitura/tablatura como player — compasso ativo, cursor e auto-rolagem na `ScorePage`

**Status**: **Aceito pelo dono em 2026-12-18** ("Ok.. prossiga" à sequência proposta depois da ADR-0048: player de tablatura/partitura como próxima etapa do Estudo). Implementado.
**Data**: 2026-12-18

**Atualização 2026-12-18 (ADR-0051):** a contagem de um compasso, o loop A–B e a persistência da velocidade, então declarados como limites, foram entregues; ver [ADR-0051](0051-score-player-loop-contagem-velocidade.md).
**Repositório(s) afetado(s)**: kentron-music
**Relaciona-se com**: [ADR-0041](0041-transcricao-polifonica-basic-pitch-onnx.md) (notação polifônica na `ScorePage`), [ADR-0042](0042-tempo-expressivo-e-repertorio-popular.md) (tempo expressivo — limite declarado aqui), [ADR-0044](0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md) (o player do Estudo) e [E-005](../epics/E-005-integracao-do-motor-no-app.md).

## Contexto

A `ScorePage` já desenhava a partitura (pauta de fá) e a tablatura de contrabaixo que o motor entrega em `NotacaoResumo`, com os modos Partitura/Tablatura e a opção de partitura polifônica (Basic Pitch). Mas era **estática**: a gravação que gerou a notação só existia como `caminho` para carregar o motor, sem player na tela. O músico não conseguia tocar o áudio junto da partitura, ver onde está no compasso nem acompanhar a tablatura rolando.

A notação já traz o que o cursor precisa: `compassoNum`/`compassoDen`, `bpm`, `compassos` e os eventos. Faltava transformar posição do áudio em compasso/fração e ligar um `PlayerEngine` à tela.

## Decisão

### 1. Player na `ScorePage`, com injeção para testes

- `ScorePage` ganhou `criarEngine` (default `JustAudioEngine`; testes injetam um dublê). O player é aberto uma vez, depois que a notação carrega com pelo menos um compasso e há `caminho`; também é aberto se a partitura polifônica chegar depois de um legado que abstém.
- Controles no cabeçalho (só quando o player abriu ou falhou):
  - play/pause (`Key('score-play')`, tooltip `Tocar`/`Pausar`; o `PlayerEngine` é o mesmo contrato do Estudo);
  - barra de progresso (`Key('score-progresso')`) que chama `buscar`;
  - tempo `m:ss / m:ss` (`Key('score-tempo')`);
  - velocidade `0.5×`, `0.75×`, `1×` (`Key('score-velocidade')`) via `definirVelocidade` — o time-stretch do `just_audio` preserva o tom, como no Estudo.
- Falha ao abrir o áudio é **fail-loud** na tela (`scorePlayerError`: “Não foi possível abrir a gravação: …”), em vez de esconder os controles e fingir que não há player. Sem `caminho` (ou sem notação com compassos) não há player, e a tela continua como antes.
- O player é liberado no `dispose` (pausa + libera + cancela assinaturas).

### 1b. Cabeçalho compacto: Instrumento, polifônica e Partitura|Tablatura numa linha

- Os metadados fixos (Tom, Compasso, Andamento, Compassos, Notas) ficam numa fileira horizontal rolável (`score-metadados`), sem quebrar para segunda linha.
- **Instrumento**, a ação **Partitura polifônica (piano)** e o seletor **Partitura | Tablatura** ficam juntos numa única `Row` dentro de um `FittedBox(fit: BoxFit.scaleDown, alignment: centerLeft)` (`score-controles`): em tela larga ficam no tamanho natural; em celular a linha inteira encolhe proporcionalmente para caber, **sem quebrar e sem esconder nenhum dos três**. O Instrumento vira um cartão compacto ao lado dos controles em vez de cair para a segunda linha do `Wrap` de metadados.
- A ação polifônica e o `SegmentedButton` mantêm seus textos e chaves (`score-acao`, `score-modos`); o teste em 390×844 confere que os três centros estão na mesma linha e que o conjunto cabe na largura da tela.

### 2. Compasso ativo: BPM × fórmula, com abstenção fora da grade

Novos helpers em `score_renderer.dart`:

- `duracaoDoCompassoEmSegundos(resumo)`: o `bpm` é o da **semínima** (a unidade do relatório); cada semicolcheia dura `60 / bpm / 4` s e um compasso tem `ticksDaBarra(num, den)` semicolcheias. `4/4` a 120 BPM → `16 × 15 / 120 = 2,0 s`; `6/8` → `12` ticks = `1,5 s`. BPM/fórmula inválidos → `null`.
- `compassoEm(resumo, posicao)`: `floor(segundos / duracao)`; fora de `[0, compassos.length)` → `null` (acabou a notação, não acende compasso nenhum).
- `fracaoNoCompassoEm(resumo, posicao)`: a fração `[0, 1]` dentro do compasso; `null` fora.

A `ScorePage` calcula os dois a partir de `_posicao` (stream do player) e passa `compassoAtivo`/`fracaoNoCompasso` ao `ScoreRenderer`.

### 3. Desenho: realce do compasso e cursor

- Os dois painters (`_ScoreStaffPainter` e `_ScoreTabPainter`) recebem `compassoAtivo` e `fracaoNoCompasso`:
  - o compasso ativo ganha fundo arredondado `primary` com alfa 0,14 (desenhado antes das linhas, que ficam visíveis);
  - uma linha vertical de 2 px na fração do compasso marca o cursor (desenhada depois das notas, para ficar por cima);
  - `shouldRepaint` compara os dois campos.
- O cabeçalho mostra `Compasso {atual} de {total}` (`scoreActiveBar`, com `Key('score-cursor-N')`) enquanto há compasso ativo — o mesmo índice que os painters usam, testável sem golden de canvas.

### 4. Auto-rolagem pelo sistema do compasso

- `ScoreRenderer` virou `StatefulWidget` com `ScrollController` (`Key('score-scroll')`). Quando `compassoAtivo` muda (ou o modo Partitura/Tablatura muda com o mesmo compasso), agenda um post-frame que calcula o sistema (`indice ~/ compassosPorSistema(largura)`) e anima a rolagem vertical até `sistema × alturaDoSistema` (128 px na pauta, 108 px na tablatura), limitado a `maxScrollExtent`.
- A rolagem é vertical da área da notação; o cabeçalho do `ScorePage` fica fixo. O `CustomPaint` inteiro é montado (não é lista preguiçosa), então o sistema distante pode ser alcançado.

## Consequências

**Ganhos**

- A partitura e a tablatura deixam de ser uma figura estática: o músico toca a gravação, vê o compasso aceso, o cursor andando dentro dele e a tela acompanhando o sistema.
- A tablatura (contrabaixo) e a partitura (pauta de fá) compartilham o mesmo estado de player/cursor; alternar o modo mantém posição e compasso.
- Velocidade de estudo (0,5×/0,75×/1×) e busca funcionam no mesmo player; o modo polifônico (Basic Pitch) também recebe o cursor e a rolagem.
- Tudo hermético: `criarEngine` injetável e as funções puras de compasso/fração testadas sem tocar em áudio.

**Custos e limites declarados**

- **Sem contagem regressiva nem loop A–B na `ScorePage` nesta fatia:** a contagem e o loop continuam no Estudo guiado (ADR-0044); a partitura ganha só play/pause, busca e velocidade.
- **Tempo uniforme:** o cursor usa o BPM e a fórmula em passos iguais (`duracaoDoCompassoEmSegundos`). Se a performance acelera/retarda, o cursor segue a grade quantizada da notação, não o tempo expressivo medido pela ADR-0042; a notação polifônica é quantizada na grade contínua do motor.
- **BPM = semínima:** a duração assume a unidade do relatório; um arquivo cujo `bpm` não seja a semínima (improvável no motor) desloca o cursor em 6/8.
- O cursor só aparece com o player aberto? Não: o compasso ativo é calculado já na posição 0 (mostra “Compasso 1 de N”); a rolagem automática só muda quando o compasso muda.
- Sem persistência de velocidade (não há chave no `ajustes.json` para isso); aparelhos físicos/LAN seguem em N-4/D2.

## Validação exigida (e feita)

- **Unitários:** em `score_page_test.dart`: `duracaoDoCompassoEmSegundos` (4/4 120 → 2 s), `compassoEm`/`fracaoNoCompassoEm` (0, 500 ms, 2 s, além do fim).
- **Widget:** `score_page_test.dart` — player com dublê: play/pause, velocidade 0,75×, posição 2,5 s acende o compasso 1 (`Compasso 2 de 2`) e o slider chama `buscar`; notação longa (12 compassos em 600×700) rola até o sistema do compasso 8 e mostra `Compasso 9 de 12`; falha de áudio mostra `scorePlayerError`; em 390×844, Instrumento/polifônica/modos ficam na mesma linha (mesmo `center.dy`) e dentro da largura da tela.
- **Mutações:** trocar a duração para `/ 2` reprova o teste de compasso; remover `_agendarRolagem()` no `didUpdateWidget` reprova o teste de auto-rolagem; remover `definirVelocidade` reprova o teste de velocidade. Restaurados, passam.
- **Plataforma:** novo `integration_test/score_plataforma_test.dart` com `JustAudioEngine` real abrindo um WAV temporário e notação de 4 compassos a 120 BPM passou em **Android 16 (API 36, emulador `kentron`)** e **iOS 27.2 (simulador iPhone 18 Pro)**: o cursor andou do compasso 1 para o 2 e as capturas `score-01-inicio`/`score-02-compasso-2` foram geradas; dispositivos virtuais encerrados por `scripts/encerrar-dispositivos.sh` (`adb devices`/`simctl list devices booted` vazios).
- **Suíte/gates:** Flutter **922 verdes (5 pulados)**; `flutter analyze` limpo; ARBs/l10n, refs/ADR/docs e `scripts/ci-local.sh` completos verdes.

## Referências

- [ADR-0041](0041-transcricao-polifonica-basic-pitch-onnx.md) · [ADR-0042](0042-tempo-expressivo-e-repertorio-popular.md) · [ADR-0044](0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md) · [ADR-0048](0048-estudo-guiado-preferencias-persistidas.md)
- [Insight da execução](../insights/2026-12-18-score-player-compasso-cursor-autorolagem.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
