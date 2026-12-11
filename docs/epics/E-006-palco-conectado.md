# E-006 · Palco conectado: regência por cues, mesh local e FOH

**Aberto em 2026-11-30** pelo replanejamento do brief. Estado: **aceito pelo dono em 2026-12-01** — as telas existem na prévia ([E-004](E-004-previa-navegavel-das-telas.md)); a rede e o relógio de palco **não existem** (`band_mesh`, `stage_clock`, `trust_safety` são crates planejados; hoje o único `mir_*` real é o `mir_engine`). Este épico agrega o que a [R2](../ROADMAP.md) e a [R3](../ROADMAP.md) já apontam como direção, com o contrato de UX do brief e os números de aceite que o dono escreveu no checklist R1-D.

## Objetivo

Entregar o **palco ao vivo conectado**: a banda executa o setlist na rede local, o maestro dispara cues que chegam com ACK a todos os nós, o tom/compasso sincroniza, o telão/FOH recebe o que precisa — **100% offline**, sem depender de internet.

## Contratos e decisões de origem

- **ADR-0022** (identidade, sincronização e backup — proposta): identidade por perfil/chave de dispositivo, sync por Matrix (estado) + Iroh (efêmero/LAN), ingresso por QR — sustentação da tela Banda.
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

## Mapa de integração (tela do brief → contrato → estado)

| Tela (brief) | Contrato | Existe? |
|---|---|---|
| Banda P2P (topologia/QR/failover) | `band_mesh` (ADR-0022) | **não** — crate a criar |
| Palco ao vivo (cue/HUD/banda) | `stage_clock` + `band_mesh` + `mir_engine` (grade) | grade **existe**; clock/mesh não |
| Workstation / Foco stand | `stage_clock` + desktop (ADR-0015) | não |
| Projeção & FOH | `projection_page` + OpenLyrics + OBS (R3.3) | projeção por URL **entregue**; FOH não |
| Agenda export/cloud | OpenLyrics + `.ics` + ADR-0022 (backup) | OpenLyrics **entregue**; pacote/cloud não |

## Dependências

- **ADR-0022** aceita (identidade/sync) antes de F2; **spike S4** (Matrix/Push) do ROADMAP.
- **Sessão ao vivo:** [ADR-0035](../adr/0035-sessao-ao-vivo-na-lan.md) **proposta** (2026-12-11) — UDP multicast, sem conta; substitui a parte LAN da ADR-0022 no escopo da sessão. **Aguardando aceite do dono.**
- **S2** (sincronia de tempo) antes de F3.
- **E-005** para a harmonia/grade reais no palco.
- **Rede física do dono** (Wi-Fi sem internet, dispositivos da banda) para medir os números do checklist.

## Aceite

- **(a)** Dois dispositivos reais + projeção executam um setlist completo **offline**, com ACK, transposição sincronizada e failover medido (< 800 ms).
- **(b)** Nenhum dado de terceiro trafega sem declaração (payload é a cifra do usuário; termo §6/§12.2).
- **(c)** Os números do checklist R1-D rodados e publicados (latência média, drift, recuperação após fechamento).

## Referências

- [ADR-0022](../adr/0022-identidade-sincronizacao-e-backup.md) · [ADR-0015](../adr/0015-alvos-desktop-e-tela-de-palco-por-url.md) · [ADR-0009](../adr/0009-portao-inicial-da-r1-alpha-antes-do-piloto.md).
- [ROADMAP](../ROADMAP.md) R2/R3 · [E-004](E-004-previa-navegavel-das-telas.md) · [E-005](E-005-integracao-do-motor-no-app.md).
- Checklist do dono: `brief - kentron/stitch_pending_project_brief/checklist_de_integra_o_piloto_r1_d_obs_p2p_lan.md` (fora do repositório).
