# E-004 · Prévia navegável das telas (mock)

**Aberto em 2026-11-30** por instrução do dono (*"Implemente, como mocks, TODAS as telas de como o App deverá ser"*). A decisão está na [ADR-0024](../adr/0024-previa-de-telas-em-mock.md) (aceita); o inventário que ela executa está na [ADR-0023](../adr/0023-inventario-de-telas-e-navegacao.md) (aceita em 2026-12-01). Estado: **em execução** — F1–F7 entregues (a **F7 fechou em 2026-12-13** com o aceite do dono da revisão linguística); **F8.1 fechada em 2026-12-11** com a revisão do dono; F8.2 segue para as famílias cujo dado real ainda não existe (E-006/R3).

## Objetivo

Dar ao dono a **prévia navegável de todas as telas do brief** — no idioma visual do pacote *Acoustic Precision* do brief (IBM Plex + JetBrains Mono, tokens de cor), com dados de exemplo rotulados, **dentro do app Flutter existente e sem tocar o domínio**. É o instrumento de revisão do desenho (ADR-0023) e o alvo visual das frentes de integração (E-005/E-006).

## O que já existe (ponto de partida medido)

- 7 telas reais em `apps/kentron_app/lib/src/stage/` (biblioteca, leitor, agenda, editor, projeção, uso) + `HomeScreen`; 103 testes Flutter; strings hardcoded em pt-BR (dívida apontada pela ADR-0020).
- O brief (fora do repo) com 57 `code.html` + 69 capturas + `<brief>/design.md` (tokens OKLCH/hex) + especificação técnica (contratos DTO de referência: `ChordEvent`, `SongSection`, `StageCue`, `MeshNodeStatus`, `MasterClockState`).
- **Nada** das 11 famílias existe como tela no app.

## Fases e subtarefas

### F1 · Fundação da prévia *(entregue)*
- [x] **F1.1** Diretório isolado `lib/src/preview/` + entrada `lib/main_preview.dart` (sem FFI; `flutter run -t lib/main_preview.dart`).
- [x] **F1.2** Fontes do design empacotadas: `assets/fonts/` (IBM Plex Sans 400–700, IBM Plex Serif 600/700, JetBrains Mono 400–700) + `README.md` + `OFL.txt`; declaradas no `pubspec.yaml`.
- [x] **F1.3** Tema `KentronTheme` com os tokens do brief (`#101419` superfícies, `#87d6b5` primary, `#10694e` container, `#fabc4c` gold, `#e0e2ea` on-surface, outline `#89938d`) e escala tipográfica (`display-lg`…`label-sm`, `notation-*`).
- [x] **F1.4** Modelos de apresentação (mock): `NotationSystem`, `ChordEvent`, `SongSection`/`SongBundle`, `StageCue`/`StageCueType`, `MeshNodeStatus`, `MasterClockState`, `SetlistSong`, `StudyStem`, `ExportBundle` — sem tocar `crates/`.
- [x] **F1.5** Fixtures rotuladas (`mock de exemplo`): 8 músicas da biblioteca, setlist 6/8 (6 canções detalhadas de 18), 6 nós de banda, cues, stems (5 canais), afinações, rotas.
- [x] **F1.6** Widgets kernel: `PreviewTopBar` (Kentron + chips P2P/MODO + avatar), `PreviewBottomNav` (5 abas), `ChordCard`, `CueBanner`, `Pill`, `SectionTitle`, `MetricTile`, `Fader`, `ChordLine` (grade acorde→letra), `PreviewScaffold`.

### F2 · Telas de preparação *(entregue)*
- [x] **F2.1 Onboarding** — boas-vindas (passo 1 de 3, "Como deseja começar hoje?", escolha de notação Common/Latino/Alemão/Nashville) + passos 2 (importar repertório) e 3 (criar agenda + declarar licença); estado de conclusão leva à barra.
- [x] **F2.2 Biblioteca** — acervo ordenado (busca, chips de tom/compasso/BPM, badge de stems) + sheets: ordenação (A→Z, artista, álbum, recentes, BPM), filtros avançados (tom, métrica 4/4·6/8·3/4, faixa de BPM, recursos), lista filtrada 6/8, importador (colar `.cho`, MusicXML, audio).
- [x] **F2.3 Importação de áudio (MIR)** — pipeline em etapas (Symphonia → compasso/BPM → harmonia/acordes → stems Demucs) com progresso e a tela de **concluído** (stems com solo/mute, metadados, CTA "abrir no Estudo").
- [x] **F2.4 Leitor clássico** — cifra textual com seções/dinâmica (`cifra_textual_cl_ssica_din_mica`), transposição, dicionário, projeção.
- [x] **F2.5 Dicionário de acordes** — braço (capo/posições/dedilhado), piano (voicings/inversões), afinações alternativas (E std, E♭, Drop D, DADGAD) + pitch monitor (Hz/cent) + dica de sonoridade.

### F3 · Estudo e Banda *(entregue)*
- [x] **F3.1 Estudo** — sessão (cifra & letra / tablatura / baixo / drum chart), mixer de stems (Voz, Guitarras, Baixo, Bateria, Click: solo/mute/fader), metrônomo visual (BPM/compasso), velocidade (0.75×/0.8×/0.9×/1.0× com pitch lock), loop A-B, notas de ensaio, CTA "ir para o Palco".
- [x] **F3.2 Cozinha rítmica & grade DAW** — presets de foco (só bumbo+baixo; grade multitrack com playhead) dentro do Estudo.
- [x] **F3.3 Banda P2P** — topologia (mestre/canônico + nós com latência/ACK por instrumento), ingresso por QR (mock), chave da sala, toggles de transmissão (tom, anotações), estado de failover (eleição de novo líder).

### F4 · Agenda e Palco *(entregue)*
- [x] **F4.1 Agenda & Setlists** — evento do mês (próximo culto, prontidão, equipe), setlist com ordem e metadados, reordenar, **transposição coletiva ±st** (com preservar capo), "repetir último evento", instruções de palco.
- [x] **F4.2 Export & sync** — pacote (18 `.cho`, PDFs, stems, OpenLyrics, `.ics`), nuvem (Drive/OneDrive), status por dispositivo (5/6), e **sync P2P** com 6 ACK e parâmetros de malha.
- [x] **F4.3 Palco ao vivo (mobile)** — HUD de compasso/tempo/tom, cue ativo (banner dourado com dinâmica e contagem), grade harmônica com posição, frase litúrgica, banda em execução (por músico e por instrumento), cues rápidos ([1]–[6]), topologia e estados (solo, failover, transferência de relé, modo avião).
- [x] **F4.4 Workstation (desktop)** — split Maestro (40%) + Cifra/Partitura (60%): hotkeys com descrição, ACK instantâneo, talkback, faders in-ear, fila litúrgica, mini-inspetor de voicing; variante "cue disparado".
- [x] **F4.5 Foco stand** — tela cheia modo palco (cifra alta, cue, faders) e modo partitura (pauta MusicXML mockada, mapa litúrgico, HUD de acorde, talkback).
- [x] **F4.6 Projeção & FOH** — monitor de projeção (telão/lower-third/stage return), transmissão bilíngue pt-BR+en, túneis de mídia (Holyrics/OpenLP/OBS), controle FOH (mutes, cenas, linhas de palco com LUFS).

### F5 · Ajustes e índice *(entregue)*
- [x] **F5.1 Ajustes & Diagnóstico** — 5 eixos i18n (interface, notação, idioma da letra, projeção, fuso), telemetria do motor (fixture rotulada), cache, gestão de instância (reiniciar onboarding), sobre (versão/licença).
- [x] **F5.2 Índice de telas** — a própria prévia lista as 11 famílias e seus estados, com salto direto (prova de cobertura do brief).

### F6 · Validação *(entregue)*
- [x] **F6.1** `flutter analyze` limpo (0 issues) e `flutter test` verde (suíte existente + testes da prévia).
- [x] **F6.2** Teste de fumaça da prévia: shell navega as 5 abas, o índice abre cada família, nenhum construtor de tela lança exceção (hermético, sem FFI).
- [x] **F6.3** Nenhum arquivo de `crates/`, `packages/core_l10n` ou ARB tocado; `verificar_refs`/`verificar_adr`/`check_arb` verdes.

### F7 · l10n *(entregue em 2026-12-13 — portão para virar produto)*
- [x] **F7.1** Strings da prévia → ARB (pt/en/es com paridade; `check_arb` verde). **Fechada** (173 chaves em 2026-12-01); medido em 2026-12-13: `tools/verificar_l10n.py --tudo` não acha string de interface fora do ARB, e o ARB tem 591 mensagens por idioma.
  - [x] **Onboarding — entregue (2026-12-01):** 38 chaves (`onboarding*`, `notation*`) nos três idiomas, com o **glossário do dono** aplicado — inglês `measure` para compasso, espanhol `compás`, e **na dúvida o termo inglês** (cue, stem, setlist, fader, grid, barre). A prévia ganhou os delegates do `CoreL10n` (`main_preview.dart`) e o `PreviewApp` aceita `locale` para o teste provar a troca de idioma na **tela** ("Precisão acústica…" / "Acoustic precision…" / "Precisión acústica…"). O texto de **dados** (títulos, nomes) continua sem tradução por decisão.
  - [x] **Chrome — entregue (2026-12-01):** `widgets/common` e `shell` (barra superior com modo, abas, tooltips, banner de cue) e o **índice de telas** — 47 chaves nos três idiomas. O modo deixou de ser string comparada (`mode == 'PALCO'`) e virou booleano: texto do ARB, **decisão** no código. O teste dos três idiomas agora cobre **também o chrome** (índice e o cartão "Já no app"), não só o onboarding.
  - [x] **Banda (P2P) — entregue (2026-12-01):** 23 chaves (`band*`) nos três idiomas. **A regra ficou explícita:** traduz **rótulo de interface**; **valor de fixture** (nomes de músicos, IDs, tempos, descrições de arranjo) **não** — é dado de exemplo, como os títulos de música do onboarding. Aplicada ao restante: `stage`, `foh`, `settings` e `workstation` têm **muito** texto de fixture vindo de `mock_data.dart`; o que é interface neles é uma fração dos literais brutos.
  - [x] **Palco, FOH, Ajustes e Workstation — entregues (2026-12-01):** 65 chaves (`stage*`, `foh*`, `settings*`, `ws*`) nos três idiomas — HUD de compasso (`COMPASSO`/`MEASURE`/`COMPÁS`), cues, nós conectados, telas de projeção e blackout, os 5 eixos de i18n com os sistemas de notação, alvo binário, ponte de notação, limpeza de cache, e os controles do split (zoom, master out, drift, headroom). **Dois defeitos de estado apareceram na tradução e foram corrigidos:** o idioma da notação e o modo de projeção guardavam **o rótulo** (`'Common (anglo)'`) como valor da escolha — ao trocar de língua, a seleção "sumiria"; passaram a guardar o **índice**. **Textos de fixture** (nomes de músicos, IDs, "Bondade de Deus", ms/dB, descrições de arranjo) ficaram **como estão**, por decisão. **F7.1 fechada:** 173 chaves no total (onboarding 38 · chrome 47 · banda 23 · palco/FOH/ajustes/workstation 65).
- [x] **F7.2 — terminologia decidida com o dono (2026-12-01):** compasso → **measure** (en) / **compás** (es); e, **na dúvida, o termo em inglês** também no espanhol — `cue`, `stem`, `setlist`, `fader`, `grid`, `barre` não são traduzidos às cegas. Confirmados: `cifra → chord chart`, `setlist → repertorio` fica **em inglês** por decisão do dono (ele não é falante de espanhol e não quer termo inventado). Motivo declarado: *"Nem com o uso do Google translate, resolvi"* — melhor jargão que o músico reconhece do que tradução duvidosa.
- [x] **F7.3 — revisão nativa pt/en/es (= R1-D; [guia](../runbooks/2026-12-13-revisao-nativa-l10n.md)).** **Fechada em 2026-12-13.** Revisão linguística por agente de revisão: 104 valores em 88 chaves corrigidos direto nos ARBs (es-419 em tuteo, `cifra`→`cifrado` no es, calques e falsos amigos, gênero, en-US, colisão `Vamp`/`Espontâneo`). **Aceite do dono no chat (2026-12-13): "Confirmo a revisão".** Limite: sem leitura de falante nativo de en-US e es-419 registrada. Os 12 julgamentos de conteúdo listados no guia foram decididos pelo dono no mesmo dia (11 mudaram o texto). Registro em [CONCLUSION](../CONCLUSION.md).

### F8 · Revisão e remoção *(aberta)*
- [x] **F8.1 — CONCLUÍDA (2026-12-11).** Dono revisou a prévia tela a tela, em três fases, e fechou com **"PRONTO"**. As anotações abaixo foram implementadas no mock no mesmo dia; os deltas que dependem de motor/rede/produto foram para o [PENDING](../PENDING.md). **Nota:** a revisão foi sobre as **6** famílias em mock — as outras cinco já são produto.

  **Como rodar:** `flutter run -t lib/main_preview.dart -d macos` (ou o aparelho). A primeira tela é o **índice** com as 6 famílias e um atalho para cada estado; o botão de idioma no topo troca pt/en/es na hora.

  **O que julgar, família a família** (marque na conversa: *aprovado* × *ajustar o quê*):

  | # | família | telas/estados | pergunta central |
  |---|---|---|---|
  | 1 | **Onboarding** | fluxo completo (boas-vindas → importar repertório → agenda & licença) | a ordem e o texto preparam quem instala o app pela primeira vez? |
  | 2 | **Banda (P2P)** | aba Banda: topologia, nós com ACK, ingresso por QR, chave da sala, failover | o líder entende quem está conectado e o que fazer quando cai? |
  | 3 | **Palco ao vivo** | 12 estados; atalhos para verso, refrão/clímax, solo, breakdown, failover, modo avião | em cada estado, o cue e o contraste são lidos de longe? |
  | 4 | **Workstation (desktop)** | split maestro 40% + cifra 60%, cue disparado, foco stand (palco e partitura) | a proporção e os controles servem ao tecladista/regente? |
  | 5 | **Projeção & FOH** | monitor de projeção, transmissão bilíngue, túneis Holyrics/OBS, telemetria (LUFS) | dá para operar projeção e som sem sair da tela? |
  | 6 | **Ajustes & Diagnóstico** | 5 eixos de i18n, telemetria do motor, cache, reiniciar onboarding, sobre | o que dá para ajustar e o que é diagnóstico está claro? |

  **Fora da revisão:** as 5 famílias que já viraram produto (biblioteca, estudo, dicionário, agenda, leitor) — revisá-las é uso real, não prévia; e as funções que dependem da E-006 (P2P) e da R3 (FOH) estão no mock como **alvo**, não como entrega.

  **Registro da revisão:** cada resposta vira (a) aprovação da família, (b) ajuste com o desenho, ou (c) delta levado ao PENDING quando o ajuste depende de motor/rede. As famílias aprovadas permitem fechar a F8.1 e revisar a ADR-0023 com o que a revisão apontar.

  **Revisão em curso (2026-12-11) — anotações do dono, fase 1.** A revisão é feita em fases; **nada é implementado antes do "pronto"** do dono. O que já foi anotado:

  1. **Notação (onboarding, passo 1):** os quatro perfis — Common, Latin, German, Nashville — são hoje **cartões-botão** e ocupam a tela inteira (medido nas capturas: os cartões estouram a janela no desktop). Devem virar **radios**: economiza espaço e a escolha fica mais fluida. *(ajuste)*
  2. **Passo 2 — importar repertório:** está **aderente** à tela real de importação de áudio; o pedido é **refinar para os dois casarem** e **remover o que não fizer sentido** (o passo 2 é mock e a importação real já existe). *(ajuste)*
  3. **Passo 3 — "Next Service":** é **a nossa agenda** — evento (nome/quando/onde), **participantes** e **playlist**. No mock só o cabeçalho do evento aparece; a revisão pede que a agenda, os participantes (membros/escala, agenda v3) e a playlist (setlist/tabela agenda × cifra × link) estejam representados. *(ajuste + delta)*

  **Revisão em curso — fase 2 (2026-12-11).** Navegação, banda e palco:

  4. **Navegação — barra inferior × menu hambúrguer.** A barra de baixo (Library, Study, Band, Schedule, Stage) **funciona bem em tablets e telas maiores**; falta **definir como ela se encaixa com o menu hambúrguer**. Direção registrada: barra inferior nas telas largas, hambúrguer nas estreitas — **sem duplicar destinos**. **Decisão pendente do dono:** quais destinos vivem na barra (o brief tem 5; o app real tem 6 — Início, Biblioteca, Importar, Agenda, Backup, Ajustes) e onde ficam os secundários (Importar/Backup/Ajustes).
  5. **Banda — a tela antes do play.** A tela de "ensaio geral" (topologia, QR, nós) é **boa**, mas o ensaio **pode ser um ensaio marcado ou não estar ligado a um evento da agenda** — a sessão não pode depender do evento. Pedido: mais **usual**, com informação **mais contundente** e **menos espaço**, cabendo numa tela **sem rolar** para o que cabe junto. *(ajuste + delta: "sessão de ensaio independente da agenda")*
  6. **Palco — a cifra é o ponto principal e está sem espaço.** As informações são boas, mas:
     - o que é de uma linha (ex.: o modo "maestro" com as sutilezas da música) deve ocupar **menos espaço**;
     - a **contagem de compasso** deve mostrar os **acordes andando na linha do tempo** — uma visão do **agora e do que vem** —, e o que hoje está em **dois blocos/quadros** deve virar **um só**;
     - **abaixo**, o espaço total é da **cifra com a letra** — hoje ela aparece com espaço mínimo. *(ajuste)*

  **Revisão em curso — fase 3 (2026-12-11).** Palco (performance e cues) e Ajustes:

  7. **"Band Performance" não é do músico que executa.** O painel de nós (quem está conectado, latência, timbre) é **dado do maestro**, não do ato de tocar; pode ser um **quadro pequeno ou botão** aberto sob demanda. Como está, **toma o espaço da cifra**. E a cifra **não pode exigir rolagem** para ver o que vem abaixo: ela é o centro do ensaio e da apresentação. *(ajuste)*
  8. **"Minister Quick Cues" (cues do maestro):** devem existir em **telas grandes**, quando há **maestro/diretor musical** no ensaio ou na apresentação (modo palco) — em **tela dividida** no tablet/desktop deitado, **nunca abaixo da cifra** como no mock. Em telas estreitas, o cue não compete com a cifra: fica no modo maestro, não na tela do músico. *(ajuste + decisão de layout)*
  9. **Ajustes × menu hambúrguer:** o dono pediu para **extrair o melhor** do mock de Settings. Proposta a validar: **Ajustes continua destino do menu** (não vira tela de topo na barra), com os eixos que já têm lastro — **idioma** (existe), **sistema de notação** (os 4 perfis, agora em radios), **idioma da letra**, **projeção/telão**, **fuso** — mais **diagnóstico do motor** (com o aviso de fixture), **reiniciar onboarding** e **sobre**. O que é diagnóstico não sobe para a barra. *(decisão pendente)*

  **Fechamento (2026-12-11) — "PRONTO".** Decisões do dono:
  - **Navegação:** `Importar/Backup/Ajustes` ficam em **Ajustes/Configurações**; a barra inferior é de **tablet/tela larga** e o menu hambúrguer cobre a estreita — **sem destino duplicado**.
  - **Ensaio:** pode ser **avulso** ou **parte de um evento** da agenda, marcado **horas antes** (ensaio/passagem de som) com **as mesmas músicas** do setlist.
  - **Palco:** a cifra é o centro; cue/compasso/BPM/próximo num **bloco só**; a contagem mostra os **acordes andando** (agora + depois); **uma linha** do músico com instrumento, timbre e pressão sonora; "Band Performance" vira **botão** (dado do maestro); cues só em **tela larga e dividida**, nunca abaixo da cifra.
  - **Ajustes:** extrair o melhor do mock (5 eixos, diagnóstico, reiniciar onboarding, sobre) e manter os secundários ali.

  **Revisto pelo dono em 2026-12-25** ([E-016](E-016-experiencia-de-uso.md), respostas 1, 3 e 9). Muda só o que está aqui:
  - **Navegação:** no celular, a pessoa escolhe em Ajustes entre menu e barra inferior. *"De opção de exibição em ajustes. O usuário decide"* ([ADR-0023](../adr/0023-inventario-de-telas-e-navegacao.md), emenda 1).
  - **Importar áudio:** entra também no “+” da Biblioteca, além de Ajustes. *"Boa, concordo"*.
  - **Avisos no celular:** folha com no máximo 40% da tela, só para quem conduz e só enquanto escolhe, com a cifra à vista. *"meu receio era não enchergar a cifra que é o principal"*. Em tela larga e dividida, nada muda.

  **Implementado no mock (2026-12-11):** notação em **radios** (onboarding e Ajustes); passo 2 sem o "colar" (não existe no app); passo 3 com **participantes e playlist**; banda com **sessão avulsa × parte do evento**; palco redesenhado (cabeçalho único, acordes agora/depois, linha do músico, nós sob demanda, cues em split na largura); navegação responsiva (barra ≥ 700 px, menu abaixo); Ajustes com acesso a Importar/Backup. **Testes:** `preview_test` verde; `flutter test` 276.

  **Deltas para o produto** (no PENDING): navegação real (barra/hambúrguer + secundários em Ajustes), redesenho do leitor/Modo Palco na mesma hierarquia, **sessão de ensaio** ligada (ou não) ao evento, **participantes/escala** (agenda v3) e os **4 sistemas de notação** no Ajustes real (hoje há só acidentes).
- [ ] **F8.2** Cada tela ligada ao dado real (E-005/E-006) sai da prévia no mesmo commit (critério da ADR-0024 §4). **Dependência nova (2026-12-19, [ADR-0061](../adr/0061-openlyrics-e-obs-pos-v1-e-prioridade-da-r3.md)):** a família Projeção & FOH depende da [E-013](E-013-openlyrics-holyrics-openlp-e-obs-pos-v1.md) (OpenLyrics+OBS, depois da V1); o restante segue como abaixo.
  - [x] **Banda — saiu do mock (2026-12-23).** A tela real (`stage/banda_page.dart`, E-006) tem criação da banda, QR de convite, aprovação do líder, músicos, condução e sucessor; o leitor mostra ACK e failover. `preview/screens/band_screen.dart` removida; a aba mostra o aviso de tela já no app e a galeria fica com **4 famílias**. O que o desenho tinha a mais foi para o [PENDING](../PENDING.md). **Ficam no mock:** palco (acordes andando na linha do tempo e linha do músico dependem do Master Clock, E-006 F3), workstation (não há split 40/60 no produto), projeção & FOH (E-013/F4.4) e Ajustes parciais (eixos 03–05, diagnóstico, cache, reiniciar onboarding).
  - **Workstation — parte virou produto, o mock fica (2026-12-23).** O leitor divide a tela do maestro (cues, talkback, condução) e da cifra em 900 px ou mais; fila, foco stand, faders e voicing seguem só no mock ([PENDING](../PENDING.md)). **Correção:** a linha do músico do palco (instrumento, timbre, pressão sonora) **não** depende do Master Clock, como o item acima dizia; só os acordes andando no tempo dependem.
  - [x] **Ajustes — diagnóstico do aparelho e refazer o primeiro uso viraram produto (2026-12-23).** A seção de instância saiu do mock. Seguem só na prévia: eixos 03–05, telemetria de tempo do motor e cache.
  - [x] **Importação de áudio — saiu *(2026-12-01)***, com a **E-005 F1.2**: `preview/screens/audio_import_screen.dart` removida; a galeria foi renumerada e o importador da biblioteca da prévia deixou de empurrar a tela.
  - [x] **Auditoria e remoção das telas já ligadas ao real *(2026-12-01)*** — com a E-005 entregue, saíram **cinco** telas: **biblioteca**, **estudo**, **dicionário de acordes**, **agenda** e o **leitor clássico** (`library_screen`, `study_screen`, `chord_dictionary_screen`, `agenda_screen`, `reader_screen`). O índice agora lista **6 famílias** em mock (onboarding, banda, palco, workstation, projeção & FOH, ajustes) e um cartão **"Já no app, com dado real"** nomeia as que saíram; as abas do shell mostram um aviso honesto no lugar do mock (a barra de 5 abas continua sendo o desenho — ADR-0023). **O que o mock tinha e a tela real ainda não tem foi para o PENDING** (deltas medidos), em vez de se perder junto. **Medido:** `flutter test` **156** (a prévia tem 6 testes, incluindo a guarda de conteúdo) e a superfície do F7 caiu de **632 para 350** literais. **Restam no mock:** onboarding (sem tela real), banda e palco (E-006), workstation (desktop), FOH (R3.3) e ajustes (sem tela real).
  - **Medido em 2026-12-13 (antes do corte do Ajustes, no item seguinte):** a F8 **não fecha**. A **F8.1** (revisão do dono) está concluída; o que a mantém aberta é só a **F8.2**. `preview/screens/` ainda tem `band`, `foh`, `onboarding`, `settings`, `stage` e `workstation` (mais a `gallery`). Já existe tela real de Ajustes (`stage/ajustes_page.dart`) e `settings_screen.dart` segue na prévia: antes de removê-la é preciso conferir se a real cobre o mock (deltas no PENDING). **Não há tela real de onboarding** (0 ocorrências em `lib/src/stage` e em `main.dart`). Banda, palco, workstation e FOH dependem de E-006/R3.
  - [x] **Onboarding — saiu do mock (2026-12-19).** Com a tela real entregue em 2026-12-18 (`stage/onboarding_page.dart`, `primeiroUso*`), `preview/screens/onboarding_screen.dart` foi removida; `PreviewRoot` agora abre direto no `PreviewShell` (barra de 5 abas), a galeria renumera as **5 famílias** ainda em mock (`band`, `foh`, `settings` parcial, `stage`, `workstation`) e põe `Onboarding` no cartão “Já no app, com dado real”. `SettingsScreen` perdeu o callback de reabrir o onboarding mock; o botão segue como alvo do produto e avisa que o fluxo real já existe. 19 chaves `onboarding*`/`familyOnboardingDetail`/`shortcutOnboardingFlow`/`agendaPlaylist` ficaram órfãs e saíram; `preview_test` reescrito (9 verdes, incluindo a guarda de conteúdo). **F8.2 segue aberta** só pelas famílias cujo dado real depende de E-006/R3 (banda, palco, workstation, FOH e Ajustes parciais).
  - [x] **Ajustes — a parte que já é produto saiu do mock (2026-12-13, `f1cbe97`).** Saíram da `SettingsScreen` da prévia os eixos **01 (idioma da interface)** e **02 (sistema de notação)**, o **acesso rápido** (Importar/Backup) e o **Sobre**, que `stage/ajustes_page.dart` já cobre, com `ajustes_page_test.dart` (idioma, notação e "Importar e Backup moram em Ajustes"). **Ficam no mock, como alvo, o que não existe no produto:** eixo **03** idioma da letra, **04** projeção & telão (bilíngue empilhado × monolíngue), **05** fuso & calendário, o diagnóstico do motor com o cache e o "reiniciar onboarding". O corte é **parcial de propósito**: tirar a tela inteira apagaria o desenho que o dono mandou extrair na F8.1 antes de existir a tela real. **Prova:** `preview_test` "o Ajustes da prévia só guarda o que o app real ainda não tem" — **reprova com o mock anterior** (medido antes de editar a tela) e passa depois; `flutter test` 330, `flutter analyze` limpo. **ARB:** 7 chaves `settings*` ficaram órfãs e saíram (591 → 584 mensagens por idioma). **Regressão pega no caminho:** o rótulo novo da pílula estourava a linha em 42 px; o teste de fumaça acusou e o texto voltou ao tamanho original.

## Aceite

- **(a)** Todas as 11 famílias do brief navegáveis na entrada `lib/main_preview.dart`, com os estados nomeados no índice de telas. *(entregue)*
- **(b)** Tokens do brief aplicados (cor + tipografia empacotada); nenhuma cor solta. *(entregue)*
- **(c)** Zero conteúdo de terceiro: nenhuma letra protegida; fixture rotulada como exemplo. *(entregue)*
- **(d)** `flutter analyze`/`flutter test` verdes; prévia sem FFI. *(entregue)*
- **(e)** F7 (l10n) concluída antes de qualquer tela virar produto; F8 com a revisão do dono registrada. *(F7 entregue em 2026-12-13; revisão do dono da F8.1 registrada em 2026-12-11; **F8.2 segue aberta**, então o critério fecha com ela.)*

## Dependências

- **ADR-0023** (inventário/navegação) — o contrato que a prévia executa; **aceite registrado em 2026-12-01**.
- **Brief** (`brief - kentron/`) — fonte visual; **fora do repositório** (conteúdo de terceiro não entra).
- **E-005/E-006** — consomem a prévia como alvo e a removem tela a tela.
- **ADR-0012** (letra/licença) — fronteira do conteúdo; **ADR-0020** (estados) — vazio/carregando/erro.

## Medição do que foi entregue (2026-11-30)

- Arquivos: `lib/src/preview/**` (tema, modelos, fixtures, widgets, 13 arquivos de tela — 11 famílias + leitor + índice —, shell) e `lib/main_preview.dart`; fontes em `assets/fonts/` (~3 MB, OFL).
- Evidência de validação: ver `CHANGELOG` de 2026-11-30 (analyze/test com os números medidos na sessão).

## Referências

- [ADR-0024](../adr/0024-previa-de-telas-em-mock.md) · [ADR-0023](../adr/0023-inventario-de-telas-e-navegacao.md) · [ADR-0020](../adr/0020-design-das-telas.md).
- [E-003](E-003-design-das-telas.md) — épico anterior (absorvido por este no que toca às telas).
- [E-005](E-005-integracao-do-motor-no-app.md) · [E-006](E-006-palco-conectado.md).
