# ADR-0022 · Identidade, sincronização e backup: Matrix, SSO e contas de grupo (R2)

- **Status:** **ACEITO pelo dono em 2026-12-11** — com as recomendações da tabela: Synapse + MAS auto-hospedado; SSO por Keycloak (ou Google/Apple); backup no room da banda (Drive como exportação), escopo pessoal + grupo; E2EE ligada + key backup; LWW por campo + merge de listas; papéis admin/músico; "Conta" em Ajustes; LAN por Iroh no plano persistente (a sessão ao vivo segue a [ADR-0035](0035-sessao-ao-vivo-na-lan.md)); Bluetooth só descoberta; QR online + offline; web só online. **A execução continua no R2 e no portão Spike S4** — o aceite é da direção, não antecipa a fase. **Não** entra no alpha (R1-C): a execução começa depois do R1-D. **Emendado em 2026-11-30** com sync LAN (Wi-Fi/Bluetooth) e ingresso por QR, a pedido do dono.
- **Exceção declarada:** o projeto registra "nunca ADR preventiva" (skill `governanca-de-decisao`). Esta ADR é escrita **antes** do gatilho de execução, a pedido do dono em 2026-11-30, para que a camada de identidade/sync/backup não seja decidida implicitamente dentro do código. A exceção é esta e só esta; nenhuma outra ADR preventiva fica aberta.
- **Requisito do dono:** modo multiusuário, rede Matrix, backup para contas de usuário ou da banda, login por SSO, sync por Wi-Fi/Bluetooth e ingresso de membros por QR Code.
- **Decisão do plano:** ROADMAP R2 "Banda Conectada" (portão Spike S4) e R5 "Rede e Lojas" (backup).

## Contexto

O produto promete multiusuário e sincronização, mas o repositório **não tem decisão nenhuma** sobre como isso funciona. O que existe é uma promessa de arquitetura e um spike aberto:

- `docs/architecture/README.md` promete "Sincronia: Matrix (estado assíncrono) + Iroh (dados efêmeros/LAN)" e o módulo `band_mesh`.
- `docs/ROADMAP.md` R2 lista identidade, sincronização, comunicação e trust & safety, com portão **Spike S4 (Matrix e Push no iOS)**; R5 lista backup opcional em Drive/OneDrive.
- O plano v2.6 diz que "MIR, Matrix/Iroh e índice global" ficam **fora do primeiro release público**.
- A ADR-0002 fixa o R1 como **offline**; a ADR-0009/ADR-0010 fixam os portões de alpha e piloto. Nenhuma delas trata de conta, login ou sincronização.

- **Requisito novo (emenda de 2026-11-30):** sync também por Wi-Fi/Bluetooth e ingresso de membros por QR. O app tem alvos Android, iOS e Web; a arquitetura já promete Iroh para LAN; hoje não há câmera, leitor de QR nem permissão de Bluetooth/rede local no app.

O estado medido em 2026-11-30:

- **Zero dependências de rede ou banco** no workspace: `grep -rniE 'reqwest|hyper|iroh|matrix|tokio|sqlx|postgres' --include=Cargo.toml .` → **0**.
- **15 funções** na ponte (`grep -c 'pub fn' crates/kentron_ffi/src/bridge.rs` → 15), **0 assíncronas** (`grep -c async` → 0).
- **Zero menções a SSO/OIDC** na documentação (`grep -rniE '\b(sso|oidc|openid)\b' docs/ --include=*.md` → 0).
- A ponte não tem diretório `tests/`; o app não tem `integration_test/`.
- A persistência é local: `bundle_store` com `SCHEMA_VERSION = 2`, migração v1→v2 e arquivos no diretório do app.

Sem uma decisão, cada uma destas vira escolha implícita no código: qual homeserver, qual provedor de SSO, se há E2EE, onde o backup mora, como o conflito é resolvido e quem pode editar o quê. O custo de errar isso depois é migração de dados de usuários reais — o tipo de erro que o projeto trata como estrutural.

**Pressuposto de produto:** o R2 assume internet disponível, um homeserver operado e um provedor de identidade. O R1 continua offline; o app não deixa de funcionar sem rede. A unidade é a **banda**, não o indivíduo.

## Decisão

A recomendação é usar **Matrix como substrato de identidade e sincronização** — o que a arquitetura já promete — e **não** criar um backend proprietário paralelo. As escolhas concretas:

1. **Identidade: conta Matrix + autenticação delegada por OIDC (MAS).** O login é SSO via OIDC (Google, Apple, Microsoft, Entra ou Keycloak como provedor), com o Matrix Authentication Service traduzindo o token para a sessão Matrix. Alternativa rejeitada: conta própria do app + bot Matrix — cria duas identidades, dois tokens e duas revogações. Alternativa rejeitada: senha nativa do Matrix — não atende ao requisito de SSO.
2. **Homeserver: Synapse + MAS auto-hospedados.** `matrix.org` é um homeserver público da rede, não "a rede"; a federação continua. A escolha auto-hospedada dá controle de dados, ausência de ToS de terceiro e ausência de limite de taxa alheio. Alternativas: `matrix.org` (início rápido, mas ToS, limites e residência de dados de terceiro) e EMS (gerenciado, com custo recorrente).
3. **Modelo de dados: Space por banda, room por banda.** Metadados (agenda, setlists, papéis) como **state events**; bundles de música como **anexos** no room. Papéis viram **power levels** (admin, músico, convidado). Convite por link de room/QR. Alternativa rejeitada: um room por setlist — multiplica rooms e perde a noção de banda. Alternativa rejeitada: um room único para tudo — sem isolamento por banda.
4. **Backup: anexo no room da banda + key backup do Matrix.** O bundle é pequeno; o room guarda a cópia, e a **chave de recuperação** fica com o dono da conta. Alternativa: Drive/OneDrive (R5) — armazenamento mais simples, mas uma segunda identidade/OAuth; fica como **exportação** opcional, não como caminho principal.
5. **E2EE ligada por padrão, com key backup.** Sem E2EE, o conteúdo do grupo fica legível no servidor; com E2EE sem key backup, trocar de aparelho perde o histórico. A chave de recuperação é obrigatória e o app precisa provar restauração em aparelho novo. Alternativas rejeitadas: room sem E2EE (viola a privacidade do grupo) e E2EE sem backup (perda de dados).
6. **Offline-first preservado: o bundle local continua a fonte da verdade.** O Matrix sincroniza em segundo plano; o app abre e funciona sem rede. Conflito: **last-write-wins por campo** com `device_id` e timestamp; listas (agenda, setlists) fazem merge por ID de evento; nenhuma sobrescrita destrutiva sem registro de conflito. Alternativa: servidor autoritativo — exige rede para editar. Alternativa: CRDT — complexidade que o produto ainda não justifica.
7. **Segurança: tokens no Keychain/Keystore, nunca no bundle.** Sem segredo em código, fixture, commit ou log (skill `manuseio-segredos`). O app precisa de **exportar e apagar a conta** (LGPD) e de um registro de sincronização auditável.
8. **Validação com homeserver real.** O sync não se prova com mock: o portão é um Synapse de teste (container) + o Spike S4 no iOS. A skill `validacao-real-sem-mock` se aplica. O spike S4 continua sendo o portão de entrada do R2.
9. **Fases:** R2.0 Spike S4 (Matrix + push iOS); R2.1 identidade/SSO; R2.2 sync de agenda/setlists; R2.3 backup; R2.4 chat/trust. Cada fase tem seu próprio aceite; esta ADR é o quadro, não a execução.

### Pontos que o dono decide

| Ponto | Opções | Recomendação |
|---|---|---|
| **Homeserver** | Synapse + MAS auto-hospedado · `matrix.org` · EMS | Auto-hospedado |
| **Provedor de SSO** | Google · Apple · Microsoft/Entra · Keycloak | Keycloak (soberania) ou Google/Apple (adoção) |
| **Destino do backup** | Room da banda · Drive/OneDrive · ambos | Room da banda; Drive como exportação |
| **Escopo do backup** | Conta do usuário · conta da banda · ambos | Ambos (pessoal + grupo) |
| **E2EE** | Ligada + key backup · sem E2EE | Ligada + key backup |
| **Conflito** | Last-write-wins por campo · merge por ID · servidor autoritativo | LWW por campo + merge de listas |
| **Papéis** | Admin · músico · convidado | Admin + músico (convidado só lê) |
| **Aba "Conta" no design** | Terceira aba vira "Conta" · "Conta" dentro de "Ajustes" | Decidir junto com a ADR-0020 |
| **Transporte LAN** | Iroh sobre Wi-Fi · Wi-Fi Direct/Aware · MultipeerConnectivity (iOS) | Iroh sobre Wi-Fi; Bluetooth só descoberta |
| **Papel do Bluetooth** | descoberta/pareamento · transporte de dados | descoberta/pareamento |
| **Ingresso por QR** | ticket online (Matrix) · ticket offline (LAN) · ambos | ambos, com aprovação do admin |
| **Build web** | sync LAN · só online | só online (web não faz LAN) |

## Consequências

- **Ganho:** uma identidade, uma sincronização e um backup; nada de backend proprietário; federação e controle de dados; o app continua offline.
- **Ganho:** o backup deixa de ser "copiar uma pasta" e passa a sobreviver à troca de aparelho — desde que a chave de recuperação seja guardada.
- **Custo:** operar Synapse + MAS + provedor de identidade; gerenciar chaves E2EE; SDK Matrix no Flutter; push no iOS; testes com servidor real; LGPD.
- **Risco:** perder a chave de recuperação = perder o histórico; indisponibilidade do homeserver; mudança de protocolo do Matrix; erro de administração de papéis; ToS se o homeserver for público.
- **Reversibilidade:** Matrix é protocolo aberto; o bundle local é exportável (ChordPro/MusicXML/ATEX) e o backup pode ser copiado para Drive. A ADR pode ser substituída sem perder o formato local.
- **Validação necessária:** Spike S4; restauração de backup em aparelho novo; conflito entre dois dispositivos; sync de agenda/setlist; revogação de sessão; exportar/apagar conta.

## Emenda (2026-11-30) — sync LAN e ingresso por QR

O dono acrescentou dois requisitos: **sincronização por Wi-Fi/Bluetooth** e **ingresso de membros por QR Code**. Eles não substituem o Matrix; mudam a topologia do sync.

### Dois planos, não um

1. **Plano Matrix (internet, persistente):** o que precisa sobreviver — biblioteca, agenda, setlists, backup. É o que a decisão principal já cobre.
2. **Plano LAN (direto, efêmero):** o que precisa funcionar no ensaio, sem internet — mudança de tom, seção, ordem do setlist. A arquitetura já promete **Iroh** para isso; o Wi-Fi é o transporte de dados e o Bluetooth fica para **descoberta/pareamento**, porque o throughput de BLE não sustenta o uso e o pareamento resolve o "quem está na sala".
3. **Conflito entre planos:** a LAN grava no bundle local; quando o Matrix voltar, o merge é o mesmo (LWW por campo + merge de listas). A LAN não cria um segundo formato de verdade.

### Assimetria de plataforma (medida, não suposta)

- **Android:** Wi-Fi Direct/Aware e BLE existem; permissões `NEARBY_WIFI_DEVICES`/`BLUETOOTH_*` (Android 12+) e câmera. O `AndroidManifest.xml` hoje declara só `INTERNET`.
- **iOS:** não existe Wi-Fi Direct; o caminho é rede local (Bonjour/mDNS + QUIC) com permissão de rede local, ou MultipeerConnectivity; Bluetooth é BLE. O `Info.plist` não tem câmera nem rede local.
- **Web:** não faz LAN; o build web é **online-only**. O QR pode ser lido pela câmera do navegador, mas o sync LAN não existe.

### Ingresso por QR

O QR carrega um **ticket de ingresso**: URL do homeserver, ID do room, token de convite, chave de sessão LAN e validade. O admin aprova; o ticket é de **uso único, curto e revogável** — um QR fotografado não pode virar acesso permanente. Online, o ingresso é o convite do Matrix; offline, é a sessão LAN com a mesma aprovação. O app precisa de **câmera** (nova dependência e permissão) e de um leitor de QR; hoje não tem nenhum dos dois.

### Consequências da emenda

- **Ganho:** o ensaio funciona sem internet; o ingresso é presencial e rápido; o QR evita digitar ID de room.
- **Custo:** mais uma dependência de câmera, permissões de Bluetooth/Wi-Fi/rede local, testes em três plataformas e o risco de o QR vazar (mitigado por TTL, uso único e aprovação).
- **Risco:** a LAN é um protocolo a mais para manter; o iOS não tem Wi-Fi Direct; o web fica de fora do sync LAN.
- **Validação:** spike de LAN com dois aparelhos no mesmo Wi-Fi; QR online e offline; revogação de ticket; teste de merge LAN→Matrix.

## Revisão (2026-12-14)

A [ADR-0037](0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) (**aceita em 2026-12-14**) refina o ingresso offline por QR da emenda acima: o QR passa a ser **por banda, temporário e reutilizável dentro do prazo** (cada leitura vira um pedido que o líder aprova), com **membro permanente** depois da aprovação e criptografia Noise sobre o transporte da ADR-0035. O ingresso **online** (convite Matrix) não muda. **O ingresso por QR vale como a ADR-0037 o descreve; o resto desta ADR segue como está.**

## Referências

- [ADR-0002](0002-primeira-release-cifra-e-projecao.md) — R1 offline; o multiusuário não entra no primeiro release.
- [ADR-0006](0006-song-bundle-v1.md) — bundle local e backup por arquivo.
- [ADR-0007](0007-ponte-rust-flutter.md) — ponte Rust ↔ Flutter.
- [ADR-0009](0009-portao-inicial-da-r1-alpha-antes-do-piloto.md) e [ADR-0010](0010-piloto-automatizado-antes-do-uso-ao-vivo.md) — portões de alpha e piloto.
- [ADR-0021](0021-estagios-de-entrega-build-alpha-release.md) — estágios de entrega; esta camada é R2.
- [ROADMAP](../ROADMAP.md) — R2 "Banda Conectada" (Spike S4) e R5 "Rede e Lojas" (backup).
- [Arquitetura](../architecture/README.md) — Matrix + Iroh e `band_mesh`.
- [Mapa do estado × plano × ADR-0020](../insights/2026-11-30-mapa-do-estado-x-plano-e-a-decisao-da-adr-0020.md) — o estado medido que originou esta ADR.
- [PENDING](../PENDING.md) — Spike S4 e o bloco R2+.
