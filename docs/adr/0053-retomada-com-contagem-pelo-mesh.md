# ADR-0053: Retomada com contagem regressiva pelo mesh (o "para todos")

**Status**: **Aceito pelo dono em 2026-12-18** ("Siga com todos estes…", opção 6 da frente aberta; a E-006 F2.6e registrava o "para todos" como falta). Implementado.
**Data**: 2026-12-18
**Repositório(s) afetado(s)**: kentron-music
**Relaciona-se com**: [ADR-0035](0035-sessao-ao-vivo-na-lan.md) (protocolo `{estado, ACK}`), [ADR-0037](0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) (sessão cifrada por par) e [E-006 · F2.6](../epics/E-006-palco-conectado.md).

## Contexto

A autonomia do músico no palco (E-006 F2.6) tem Pausar/Retomar, Desligar Sync e ReSync locais. O botão "Retomar com sync" retomava **na hora e só no aparelho** — num ensaio com a banda pausada, cada músico precisava apertar o próprio botão, e sem uma contagem regressiva a banda retomava dessincronizada. A F2.6e registrava: **"Falta: o 'para todos' (os seguidores recebem a contagem pelo mesh)"**.

## Decisão

### 1. A mensagem de estado ganha a contagem

- `MensagemDeSessao.estado` ganha o campo opcional inteiro `contagem` (segundos restantes; `null` = sem contagem), codificado no JSON da sessão (`"contagem": N`) e aceito só quando é inteiro; outros tipos invalidam a mensagem (o seguidor ignora).
- `PublicadorDeSessao.publicar` envia `contagem: sessao.contagem` junto de `pausado: sessao.pausado` — a cada mudança e a 1 Hz.

### 2. `SessaoDePalco` conta e retoma

- Novo `SessaoDePalco.retomarParaTodos({int segundos = 4})`: exige música, fixa `contagem = segundos` (1–10), coloca a sessão em **pausado** e dispara um `Timer.periodic` de 1 s que decrementa e notifica (o publicador republica a cada tique). Ao chegar a 1, cancela o timer, zera a contagem e chama `retomar()` (local = canônica, sincronizado).
- `pausar`, `desligarSync`, `reSync`, `retomar` e `dispose` cancelam o timer/contagem (não há contagem órfã).
- `aplicarRemoto(indice, {pausado, contagem})`: com `contagem > 0` o seguidor mostra a contagem e fica pausado; sem contagem e `pausado:false` retoma sincronizado. Em **Livre**, nada disso o puxa (só atualiza a canônica), como antes.

### 3. Quem usa o "para todos"

- No leitor, "Retomar com sync" chama `retomarParaTodos()` quando há `PublicadorDeSessao` (o líder publicando na rede); sem rede (sessão local) chama `retomar()` imediato, preservando o comportamento anterior.
- O estado da sessão na tela mostra `Contagem N` (`Key('sessao-contagem')`) enquanto `sessao.contagem != null`, com o mesmo rótulo `studyCountIn` ("Contagem"/"Count-in").
- O seguidor recebe a contagem pelas mensagens já existentes (unicast/emprestado cifrado) e aplica em `_aplicarRede`; nenhuma mensagem nova nem payload de cifra entra no protocolo.

## Consequências

**Ganhos**

- O líder conta 4→3→2→1 e a banda retoma junta na posição canônica; o seguidor que está livre continua livre (autonomia preservada).
- Protocolo compatível: clientes antigos ignoram `contagem` (o campo só é lido quando é inteiro), e o `pausado` continua sendo o estado dominante.

**Custos e limites declarados**

- A contagem **não é um Master Clock**: é um contador de segundos de 1 Hz no líder, com o atraso da rede (< 200 ms no alvo) e sem compensação de drift. Não há clique audível nem precisão sub-batida; F3 (`stage_clock`) continua fora desta fatia.
- Se o líder calar no meio da contagem, o seguidor fica no último número recebido até o timeout de "sem sync" (o `pausado` continua); não há retomada automática sem líder.
- Sem rede/sem sessão o botão retoma local imediato; a contagem é do líder com publicador.
- A prova em dois aparelhos físicos numa LAN real continua em N-4/D2; o teste de plataforma usa o transporte em memória.

## Validação exigida (e feita)

- **Unitário:** `sessao_de_palco_test.dart` — `retomarParaTodos(3)` conta 3→2→1 e retoma sincronizado na canônica; `aplicarRemoto(..., contagem)` mostra/limpa e não puxa o modo Livre; `sessao_mesh_test.dart` — round-trip de `contagem` (e tipo inválido), líder publica 2→1→retomada.
- **Widget:** `song_reader_page_test.dart` — líder com publicador: Pausar → "Retomar com sync" → `Count-in 4` → `Count-in 3` → some e "Synced"; seguidor recebe estado com `contagem: 2` → `Count-in 2`/`Paused` e depois retomada sem contagem → `Synced`.
- **Mutações:** (a) `PublicadorDeSessao.publicar` sem `contagem` reprova o teste do líder/mesh; (b) `aplicarRemoto` ignorando `contagem` reprova o seguidor; (c) `_retomarComSync` chamando `retomar` em vez de `retomarParaTodos` reprova o teste do líder na tela.
- **Gates:** `flutter analyze`, ARBs/l10n, refs/ADR/docs, Flutter e `scripts/ci-local.sh`.

## Referências

- [ADR-0035](0035-sessao-ao-vivo-na-lan.md) · [ADR-0037](0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) · [E-006](../epics/E-006-palco-conectado.md)
- [Insight da frente](../insights/2026-12-18-frentes-abertas-sem-o-dono.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
