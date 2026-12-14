# E-006 · Palco conectado: regência por cues, mesh local e FOH

**Aberto em 2026-11-30** pelo replanejamento do brief. Estado: **aceito pelo dono em 2026-12-01** — as telas existem na prévia ([E-004](E-004-previa-navegavel-das-telas.md)). **Corrigido em 2026-12-13:** a **sessão ao vivo na LAN existe** (protocolo, transporte por broadcast, líder e seguidor, ACK e o botão Rede no leitor — [ADR-0035](../adr/0035-sessao-ao-vivo-na-lan.md), em Dart, entregue em 2026-12-11); o que **não existe** é o relógio de palco, os cues, o failover e o FOH, e os crates `band_mesh`, `stage_clock` e `trust_safety` são planejados (hoje o único `mir_*` real é o `mir_engine`). **O alpha da banda é a fase F5 deste épico.** Este épico agrega o que a [R2](../ROADMAP.md) e a [R3](../ROADMAP.md) já apontam como direção, com o contrato de UX do brief e os números de aceite que o dono escreveu no checklist R1-D.

## Objetivo

Entregar o **palco ao vivo conectado**: a banda executa o setlist na rede local, o maestro dispara cues que chegam com ACK a todos os nós, o tom/compasso sincroniza, o telão/FOH recebe o que precisa — **100% offline**, sem depender de internet.

## Contratos e decisões de origem

- **ADR-0022** (identidade, sincronização e backup — **aceita em 2026-12-11**; a sessão ao vivo na LAN segue a ADR-0035): identidade por perfil/chave de dispositivo, sync por Matrix (estado) + Iroh (efêmero/LAN), ingresso por QR — sustentação da tela Banda.
- **ADR-0015** (desktop + palco por URL): a tela de projeção continua abrindo por URL (`?projecao=`/`?palco=`).
- **Checklist R1-D do brief** (números do dono): ACK < 2 ms na LAN; failover de líder < 800 ms sem parar o Master Clock; descoberta < 1,5 s sem servidor; modo avião mantém a cifra e os próximos compassos em cache; fechar/reabrir restaura setlist/tom/posição.
- **E-001** (rótulo de trecho/tempo da letra) alimenta a "frase litúrgica" e o próximo movimento no palco.

## Fases e subtarefas

### F1 · Setlist operacional (sem rede)
- [ ] **F1.1** Modelo de setlist com ordem, tom por música, capo, BPM, compasso, medley e notas de transição — persistido (além do que a agenda de leitura/escrita tem hoje).
- [ ] **F1.2** Montagem e reordenação (drag), transposição coletiva ±st com "preservar capo" e validação de círculo de quintas (a prévia desenha; o dado precisa da regra).
- [ ] **F1.3** Export: pacote zipado (`.cho` transpostos, PDFs, OpenLyrics, `.ics`) + produção dos arquivos; PDF/OpenLyrics usam o `notation_bundle` (exportação OpenLyrics já existe).
- [ ] **F1.4** "Repetir último evento" com versões novas (reaproveita `repetir_ultimo_evento` da agenda).

### F2 · Mesh local (crate `band_mesh`)
- [ ] **F2.1** Decisão de transporte na prática: Matrix E2EE + Iroh LAN + BLE (a ADR-0022 decide o desenho; aqui se mede latência real de descoberta e de mensagem).
- [ ] **F2.2** Descoberta local (mDNS/beacon) < 1,5 s sem servidor; ingresso por QR carregando setlist ativo.
- [ ] **F2.3** Relé mestre + **eleição/failover** (< 800 ms, o número do dono) sem parar o Master Clock; handover manual (transferir/ceder regência) — a prévia tem os estados.
- [ ] **F2.4** Payload de cifras/tom compacto (a prévia mostra "142 KB para 18 cânones") + assinatura/integridade do pacote.
- [ ] **F2.5** Modo avião/cache: cifra atual e próximos N compassos em cache local; reconexão silenciosa.

### F2.6 · Autonomia do músico no palco (dono, 2026-12-11)

O músico pode estar **fora do sync** (leitura atrasada, olhando a cifra) e precisa de controle próprio. Os botões só existem **com sessão** — sem sessão não há botão morto, e o estado é dito: **Sincronizado · Livre · Pausado**.

- [x] **F2.6a — andar na playlist sem sync** *(entregue 2026-12-11, local)*: barra **Anterior / Próxima** no rodapé do leitor, com o contador; funciona com a ordem da agenda/ensaio, mesmo sem sessão. **Medido:** 1 teste de tela.
- [x] **F2.6b — Pausar/Retomar** *(local entregue 2026-12-11)*: a canônica congela; a leitura local pode andar; **Retomar com sync** volta à canônica e sincroniza. **Falta:** congelar o Master Clock e a contagem regressiva do mesh.
- [x] **F2.6c — Desligar Sync** *(local entregue 2026-12-11)*: o músico passa a **Livre**; anda a playlist e a canônica fica onde a banda está. **Falta:** o líder remoto.
- [x] **F2.6d — ReSync** *(local entregue 2026-12-11)*: volta à posição canônica e sincroniza. **Falta:** pedir a posição ao líder (ACK) e dizer "sem sessão" quando ele não responde.
- [x] **F2.6e — Retomar com sync** *(local entregue 2026-12-11)*: retoma e volta à canônica. **Falta:** o "para todos" (os seguidores recebem a contagem pelo mesh).

**Regra de estado:** `Sincronizado` (segue o líder) · `Livre` (desligado, anda sozinho) · `Pausado` (congelado). Cada botão só aparece no estado em que faz sentido; o músico nunca toca num botão que não muda nada.

**Núcleo de rede entregue (2026-12-11):** protocolo `{estado, ACK}` (sem cifra/letra), transporte multicast UDP TTL 1, líder publica a 1 Hz + mudança e conta ACK, seguidor ignora `seq` atrasado e responde; botão **Rede** no leitor (**Publicar/Entrar/Desligar**) e **"N em sync" / "sem sync"**. **Testes:** 5 do protocolo/papéis, 2 do leitor e E2E em macOS/Android/iOS (transporte injetado). **Falta:** a prova de **dois aparelhos numa LAN real** (o teste multicast está `skip` no ambiente do agente; roda no Terminal do dono).

**Sessão local entregue (2026-12-11):** `SessaoDePalco` com **posição canônica** e **posição local**; o leitor mostra os controles (Pausar, Desligar sync, ReSync, Retomar com sync) e a barra Anterior/Próxima. **Testes:** 6 unitários da sessão, 2 de tela do leitor, 3 de usabilidade (celular/tablet/desktop) e **1 E2E na plataforma** rodado em **macOS, Android (emulador) e iOS (simulador)** — os três verdes. **Falta:** o mesh (posição do líder por rede) e o ACK.

### F3 · Master Clock e cues (crate `stage_clock`)
- [ ] **F3.1** Master Clock autoritativo (BPM, fórmula, compasso, subdivisão, drift) com tap tempo e correção de drift (meta do dono: < 0,5 ms/30 min).
- [ ] **F3.2** Protocolo de cues ([1]–[6] + modulação/tempo): banda completa, repetir refrão, só teclado/pad, a capella, ponte direta, espontâneo/vamp, corte seco; contagem regressiva por tempo (downbeat countdown) e **ACK por nó** na tela.
- [ ] **F3.3** Regência devolvida/transferida e failover refletidos na UI (estados da prévia viram estados reais).
- [ ] **F3.4** Talkback (mensagens curtas do maestro ao in-ear/FOH) — texto no mínimo.

### F4 · Projeção & FOH
- [ ] **F4.1** Projeção por URL mantida (ADR-0015) + **monitor de projeção** no app (telão/lower-third/stage return) lendo o estado do palco.
- [ ] **F4.2** Bilíngue pt-BR+en com janela de tempo do operador (o desenho da prévia; a tradução já é Faixa 1).
- [ ] **F4.3** Túneis de mídia: OpenLyrics/OpenLP (existe export), Holyrics (matriz de compatibilidade — pendência da R1-B) e OBS (obs-websocket fica para a R3.3 do ROADMAP — **não** antecipar sem spike).
- [ ] **F4.4** Telemetria FOH (LUFS por linha, mutes, cenas) — depende do estado real do áudio no palco; **abstem** onde não mede.

### F5 · Alpha da banda: o corte mínimo para a banda inteira ler o evento (requisito do dono, 2026-12-13)

**Requisito do dono (2026-12-13):** um alpha que **sustente a banda inteira com as cifras do evento** e seja **funcional de ponta a ponta**, com a banda **pareada por Wi-Fi e Bluetooth**: um host mostra o QR (por banda, temporário), quem escaneia entra **com a aprovação do líder**, quem entrou fica **permanente** até sair ou ser removido, e tudo **criptografado**. O desenho está na [ADR-0037](../adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) (**aceita pelo dono em 2026-12-14**). *Alpha*, no sentido da [ADR-0021](../adr/0021-estagios-de-entrega-build-alpha-release.md): pacote instalável `0.1.0-alpha.N` para testadores nomeados — **não é release**. O mapa passo a passo e as decisões do dono estão no [ROADMAP](../ROADMAP.md); aqui ficam as subtarefas, cada uma com a medida que a abriu.

**Como foi medido (2026-12-13):** leitura do código com `grep` e **um teste descartável de três casos** (rodado com `flutter test`, três passaram, e o arquivo foi removido — não está no repositório; os casos estão descritos abaixo para refazer). Onde a medida é só leitura, a linha diz "lido, não exercitado".

- [ ] **F5.1 · O conteúdo do evento em todos os aparelhos — DECISÃO DO DONO PENDENTE (D1 no ROADMAP).** A sessão da ADR-0035 move **só id e posição** (§3: "sem cifra/letra no pacote"; o conteúdo "vem do pacote de agenda local"). **Hoje não há caminho decidido para a cifra do evento chegar ao aparelho de cada músico.** O que existe é Backup/Restaurar ([ADR-0034](../adr/0034-backup-restauracao-e-agenda-no-calendario.md)), e ele **não acompanha o evento**: o catálogo é por item e a agenda é **um arquivo por evento** (`setlists/<evento>.json`, `crates/kentron_ffi/src/backup.rs`), sem vínculo com as obras dele — marcar o evento não leva as músicas. O padrão da tela (`selecaoPadrao`) marca **todo** o texto e **toda** a agenda, então o backup padrão as leva. Sem esta decisão o alpha não fecha.
- [ ] **F5.2 · O tom do evento chega ao leitor.** `ExecucaoAgenda` tem `tom` (`bridge.rs`), mas `agenda_page.dart:156-157` e `ensaio_page.dart:158-160` repassam **só o `songId`**, e o `SongReaderPage` não tem parâmetro de tom por música (lido, não exercitado). O músico abre a obra no tom que ela tem salvo, **não** no que o evento definiu. Teste a escrever primeiro: evento com tom diferente do salvo na obra; reprova hoje.
- [ ] **F5.3 · A sessão aguenta uma banda de verdade.** Três defeitos **medidos** em `SeguidorDeSessao`/`PublicadorDeSessao` (`sessao_mesh.dart`), com o transporte em memória:
  - **(a) Líder novo é ignorado.** O seguidor compara só o `seq`. Depois do estado `seq 50` da sessão `s1` (música `b`), o estado `seq 1` da sessão `s2` (música `c`) **não mudou nada**: o seguidor seguiu em `musica=b sessao=s1`. Trocar o líder à mão (Publicar em outro aparelho) fica surdo até o `seq` do novo passar o do antigo; a 1 Hz, uma hora de sessão já são ~3 600.
  - **(b) Duas sessões na mesma rede se misturam.** O seguidor que estava em `sala-1` (`seq 5`) passou para `sala-2` (`seq 6`) **sem ter entrado nela**: não há filtro por `sessao`.
  - **(c) O ACK não diz a verdade.** O seguidor responde ACK antes de saber se tem a obra: o líder contou `emSync = 1` com um seguidor **sem a música**. E `_aplicarRede` (`song_reader_page.dart`) **descarta em silêncio** quando o id não está na lista (lido, não exercitado) — nem o seguidor nem o líder ficam sabendo. A ADR-0035 §4 diz o contrário: "não se finge que chegou".
  - **Alvo:** o seguidor só segue a sessão em que entrou; líder novo assume (sessão nova reinicia o `seq`); ACK só quando a obra abre; o seguidor mostra **"falta esta música: X"** e o líder vê quem não tem. Cada item com teste que reprova hoje. **Com a [ADR-0037](../adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) aceita (2026-12-14), (a) e (b) saem pela raiz** (sessão cifrada com chave por banda e contador por remetente: F5.12); (c) segue aqui.
- [ ] **F5.4 · Permissões de rede nas plataformas do alpha.** Medido nos arquivos — o **efeito** em aparelho e em build Release **não foi medido**: iOS `Info.plist` sem nenhuma chave `NS*UsageDescription` (rede local incluída); macOS `Release.entitlements` com sandbox **ligado** e **zero** chaves de rede (o `DebugProfile` roda sem sandbox e tem `network.server`); Android só `INTERNET`. A ADR-0035 já pede, no onboarding da sessão, a regra de firewall do Windows (UDP 40485) e o gate de rede local do macOS. **Com a ADR-0037 aceita (2026-12-14), esta subtarefa passa a ser parte da F5.15** (câmera, Bluetooth e rede local entram juntos).
- [ ] **F5.5 · A posição dentro da música (seção).** O protocolo tem o campo `secao`, mas o líder **não o preenche** (`publicar()`) e a `SessaoDePalco` não tem noção de seção: hoje a banda acompanha **a música**, não o ponto da cifra. Decidir se o alpha exige seção (D3).
- [ ] **F5.6 · A projeção segue o líder.** `projection_page.dart` e `projection_bootstrap.dart` não leem a sessão (`grep -i 'sessao|SessaoDePalco|Seguidor'`: 0). No alpha a projeção segue **manual** (R1-B, provada no OBS) salvo decisão em contrário; o monitor de projeção é a F4.1.
- [ ] **F5.7 · A prova em rede real, com o app nos aparelhos da banda.** O E2E em macOS, Android e iOS usa **transporte injetado**; a única prova em LAN real foi o **app macOS (líder) × um probe PowerShell** na VM Windows (2026-12-11); `mesh_multicast_test`, desde 2026-12-14, **não pula mais** e **passa** no emulador Android, no simulador iOS, no macOS e no Windows 11 (os dois soquetes no mesmo aparelho). **Medido em 2026-12-14 com o app nos dois nós (Mac × VM Windows 11, mesma /24):** `mesh_duas_pontas_test.dart`, oito rodadas, nenhum ACK perdido; a volta de uma mudança passou de 200 ms em 2 das 4 rodadas de **broadcast** (VM como líder) e em nenhuma das 4 de multicast, e o UDP cru reproduz o atraso (mediana de 172,5 a 326,7 ms no broadcast, 7,7 a 10,8 ms no unicast) — [medição](../insights/2026-12-14-sessao-ao-vivo-com-o-app-nas-duas-pontas.md). **Aceite de 200 ms refeito sobre o unicast (2026-12-14, mesmas máquinas, 83 mudanças por rodada):** o `TransporteUnicast` passou nos dois sentidos (p95 de 30,2 a 40,1 ms e de 101,6 a 104,9 ms) e o broadcast com a VM liderando reprovou (p95 de 310,1 e 314,6 ms) — [insight](../insights/2026-12-14-transporte-unicast-da-sessao-ao-vivo.md). **Segue aberto:** celulares, Wi-Fi com isolamento e o iOS físico sem o entitlement. É o aceite (a) deste épico.
- [ ] **F5.8 · O pacote chega a cada aparelho.** Android: APK por `scripts/build-android-apk.sh` (sideload) — entregue. iOS: **nenhum caminho registrado** (TestFlight ou conta de desenvolvedor Apple: 0 ocorrências no PENDING). Desktop: macOS roda (E2E de 2026-12-11) e o Windows está "em preparação" (ADR-0035), mas a [ADR-0015](../adr/0015-alvos-desktop-e-tela-de-palco-por-url.md) põe os alvos desktop **depois** da release da R1 — alpha com notebook exige emenda. O dono diz quais aparelhos a banda tem (D2).
- [ ] **F5.9 · Roteiro e execução do ensaio do alpha.** Roteiro por escrito com critérios medíveis, reaproveitando os números que o dono já escreveu — **ACK < 2 ms** (checklist R1-D) e **seguidor aplica em < 200 ms** (ADR-0035); descoberta e failover ficam fora do alpha — e execução com a banda. É o R1-C da [ADR-0009](../adr/0009-portao-inicial-da-r1-alpha-antes-do-piloto.md) redefinido para a banda inteira (D4).
- [ ] **F5.10 · A primeira abertura.** A biblioteca nasce vazia; o importador do repertório (313 músicas) e o onboarding de 3 telas estão "aprovados, não implementados" ([PENDING](../PENDING.md)). Se a F5.1 for Backup/Restaurar, o **Restaurar** é a primeira abertura da banda; decidir o que mais entra.

- [ ] **F5.11 · Pareamento por QR com a aprovação do líder ([ADR-0037](../adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md), aceita em 2026-12-14).** O host gera o convite (QR por banda, temporário, encerrável, reutilizável dentro do prazo com **um pedido pendente por leitura**); o músico escaneia e faz o handshake Noise `XK`; o líder vê nome e código de 4 dígitos e **aprova ou recusa**; aprovado, o membro fica **permanente** com credencial e chave de sessão no cofre do sistema; **sair** e **remover** (com troca de época da chave). **Hoje: nada existe** — nenhum leitor de QR, câmera, cofre de chaves nem criptografia no app. **Do S8 (2026-12-14):** o pedido só aparece ao líder **depois da mensagem 3** do handshake; chave efêmera repetida por token é descartada; a tela de aprovação manda conferir o **código de 4 dígitos no aparelho de quem pede** (o nome é livre). **Da compatibilidade (2026-12-14, [insight](../insights/2026-12-14-compatibilidade-da-adr-0037-digest-ble-e-aparelhos.md)):** a cripto não regride o workspace (`digest`); `mobile_scanner`, `qr_flutter` e `flutter_secure_storage` resolvem e compilam com Android `minSdk` 24 e iOS 15.0; faltam no app as chaves de uso do `Info.plist` (câmera, Bluetooth, rede local) e as permissões de BLE do Android; o `mobile_scanner` empacota o ML Kit (≈ +7,2 MB no APK arm64, decisão do dono).
- [ ] **F5.12 · Sessão cifrada.** Os datagramas da ADR-0035 passam a AEAD sob a chave da época, com janela anti-repetição **por remetente**. Testes que reprovam hoje: pacote de outra banda e pacote repetido descartados; duas bandas na mesma rede não se misturam; **removido não decifra a época nova**. **Do S8 (2026-12-14):** `snow` e `chacha20poly1305` passam no `cargo deny` do projeto, nos vetores públicos e nos 10 testes do desenho ([insight](../insights/2026-12-14-spike-s8-cripto-e-rede.md)); a escolha final e as duplicatas de `digest` no workspace real são daqui.
- [ ] **F5.13 · Bluetooth: descoberta e pareamento sem Wi-Fi (spike S7).** O host anuncia um UUID de serviço e o handshake trafega por características GATT. **Provar em aparelhos reais** — Android × Android, Android × iOS, iOS × iOS —, porque emulador não faz BLE e a cobertura dos pacotes de periférico do Flutter **não está confirmada**. Sessão por Bluetooth fica fora. **S7 (2026-12-14): não executado — sem aparelho** (roteiro em [runbooks](../runbooks/2026-12-14-spike-s7-bluetooth.md)); `flutter_blue_plus` descartado (licença comercial); `bluetooth_low_energy` (MIT) é o candidato principal (o dono o considerou bom em 2026-12-14) e `universal_ble` (BSD-3-Clause) a reserva. **Lido no código do pacote, não executado:** o periférico só falta no Linux; no Android 7 a 11 o plugin pede **localização**; sem anúncio múltiplo o plugin devolve `UNSUPPORTED` (o Bluetooth de host some da tela); o periférico no iOS não vê a conexão cair nem a derruba.
- [ ] **F5.14 · Rede: unicast depois do pareamento (spike S8).** O líder publica em unicast para cada membro, o que dispensaria o entitlement de multicast que a Apple exige para broadcast e multicast no iOS. **Risco medido:** em 2026-12-11 o unicast UDP **falhou do host macOS para a VM Windows** (`No route to host`, causa não diagnosticada). O S8 mede com três celulares na mesma Wi-Fi e numa Wi-Fi com isolamento; mede também `cargo deny` e o tamanho do pacote com a biblioteca Noise e a de AEAD. **S8 (2026-12-14):** a metade sem aparelho está feita (`cargo deny` limpo; ≈ 99 KB no iOS e ≈ 110 KB no Android; [insight](../insights/2026-12-14-spike-s8-cripto-e-rede.md)); a **rede em celular não foi medida**. **Mac → VM, em terminal real (2026-12-14):** 18 de 18 datagramas chegaram (unicast, broadcast e multicast); a falha de 2026-12-11 **não reproduziu** e a causa segue desconhecida ([insight](../insights/2026-12-14-compatibilidade-da-adr-0037-digest-ble-e-aparelhos.md), item 7). **Transporte unicast no app (2026-12-14):** `TransporteUnicast` é o padrão da tela; descobre por broadcast e publica em unicast ([insight](../insights/2026-12-14-transporte-unicast-da-sessao-ao-vivo.md)). **Falta para fechar esta fase:** o pareamento semear os pares (sem isso o iOS físico ainda usa broadcast para descobrir) e a medição em celulares.
- [ ] **F5.15 · Lojas e dados.** Permissões de câmera, Bluetooth e rede local no iOS e no Android; declaração de criptografia no App Store Connect e no Data safety **antes da primeira submissão**; a Política de Privacidade (a criar) nasce com a banda e o nome do aparelho; relatório da skill `auditoria-de-seguranca` **antes** de o alpha chegar a qualquer testador.

**Fora do alpha (proposto, aguarda aceite do dono):** Master Clock e cues (F3); failover automático (F2.3) — no alpha a troca de líder é **manual**, depois da F5.3; payload de cifras na LAN (F2.4), salvo a decisão D1; modo avião e cache além do que o app já faz offline (F2.5); FOH e telemetria (F4.4); Matrix, contas e chat (ADR-0022, R2 persistente).

## Mapa de integração (tela do brief → contrato → estado)

| Tela (brief) | Contrato | Existe? |
|---|---|---|
| Banda P2P (topologia/QR/failover) | sessão LAN (ADR-0035) + `band_mesh` (ADR-0022, plano persistente) | a **sessão LAN existe** (Dart: líder → seguidores, ACK); topologia, QR, failover e o crate `band_mesh` **não** |
| Palco ao vivo (cue/HUD/banda) | `stage_clock` + `band_mesh` + `mir_engine` (grade) | grade **existe**; clock/mesh não |
| Workstation / Foco stand | `stage_clock` + desktop (ADR-0015) | não |
| Projeção & FOH | `projection_page` + OpenLyrics + OBS (R3.3) | projeção por URL **entregue**; FOH não |
| Agenda export/cloud | OpenLyrics + `.ics` + ADR-0022 (backup) | OpenLyrics **entregue**; pacote/cloud não |

## Dependências

- **ADR-0022** aceita (2026-12-11) para identidade, Matrix e backup (o plano persistente da R2); o **spike S4** (Matrix/Push) barra **só** essa parte — **não** a sessão LAN da ADR-0035.
- **Sessão ao vivo:** [ADR-0035](../adr/0035-sessao-ao-vivo-na-lan.md) **aceita pelo dono em 2026-12-11**, com a emenda do transporte por **broadcast** da sub-rede (também aceita; o multicast ficou opcional) — sem conta; substitui a parte LAN da ADR-0022 no escopo da sessão. Núcleo entregue (ver F2.6).
- **S2** (sincronia de tempo) antes de F3.
- **E-005** para a harmonia/grade reais no palco.
- **Rede física do dono** (Wi-Fi sem internet, dispositivos da banda) para medir os números do checklist.

## Aceite

- **(a)** Dois dispositivos reais + projeção executam um setlist completo **offline**, com ACK, transposição sincronizada e failover medido (< 800 ms).
- **(b)** Nenhum dado de terceiro trafega sem declaração (payload é a cifra do usuário; termo §6/§12.2).
- **(c)** Os números do checklist R1-D rodados e publicados (latência média, drift, recuperação após fechamento).
- **(d) Alpha da banda (F5):** a banda inteira, em aparelhos reais, **entra por QR com a aprovação do líder, com a sessão cifrada** (ADR-0037), e lê o **mesmo setlist do evento, na mesma música e no tom do evento**, troca de líder à mão sem reiniciar a sessão, vê quem está sem a música, e nada se perde ao fechar e reabrir — medido em ensaio com a banda (F5.9).

## Referências

- [ADR-0022](../adr/0022-identidade-sincronizacao-e-backup.md) · [ADR-0015](../adr/0015-alvos-desktop-e-tela-de-palco-por-url.md) · [ADR-0009](../adr/0009-portao-inicial-da-r1-alpha-antes-do-piloto.md).
- [ROADMAP](../ROADMAP.md) R2/R3 · [E-004](E-004-previa-navegavel-das-telas.md) · [E-005](E-005-integracao-do-motor-no-app.md).
- Checklist do dono: `brief - kentron/stitch_pending_project_brief/checklist_de_integra_o_piloto_r1_d_obs_p2p_lan.md` (fora do repositório).
