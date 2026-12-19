# ADR-0035 · Sessão ao vivo na LAN: líder → seguidores, sem conta

- **Status:** **ACEITO pelo dono em 2026-12-11** — com as recomendações: **UDP multicast** TTL 1 no v1 (Iroh no plano persistente), **sem criptografia no v1** (só ids/posição; PSK com o ingresso), **opt-in** na rede no v1 (PIN/QR depois), **contagem "N em sync"** no v1 (lista com identidade depois) e a **sessão LAN na R2**. **Emenda 2 (unicast aprendido por broadcast) aceita pelo dono em 2026-12-14.**
- **Substitui, no escopo da sessão ao vivo, a parte LAN da [ADR-0022](0022-identidade-sincronizacao-e-backup.md).** A ADR-0022 continua valendo para identidade, Matrix, backup e chat (R2).
- **Gatilho:** é a próxima etapa da E-006 (controles de autonomia já entregues em local). Não é ADR preventiva: a execução começa com o aceite.
- **Requisito do dono (2026-12-10):** *"sessão na mesma rede, líder → seguidores, `{música, seção}`, com fallback local; sem conta, nuvem, servidor ou merge — todos leem"*.

## Contexto

O Kentron já tem a **sessão local** (`SessaoDePalco`: posição canônica × local, pausar, desligar sync, reSync, retomar — E-006 F2.6, 2026-12-11). Falta o **mesh**: a posição da banda sair do aparelho do líder e chegar aos seguidores na mesma rede.

A ADR-0022 (**aceita em 2026-12-11**) propõe **Matrix** (persistente, internet) + **Iroh** (LAN, efêmero), com portão **Spike S4** (Matrix/Push no iOS). Para a **sessão ao vivo** o plano Matrix não é necessário: o que circula é um **estado efêmero** (`{sessão, música, seção, pausa}`), sem conta, sem histórico e sem escrita no acervo. O Iroh, porém, é uma dependência nova e um crate a criar.

O usuário decidiu: **rede local, líder → seguidores, sem servidor**. Esta ADR fixa o **transporte mínimo** para essa decisão, sem arrastar Matrix/identidade.

## Decisão

1. **Transporte: UDP multicast no link local** (grupo privado, TTL 1), pacotes pequenos e **best-effort**.
   - **Por quê:** zero dependência nova (o `dart:io` já tem `RawDatagramSocket`), funciona em Android, iOS e macOS (com a permissão de rede local do iOS/macOS), latência de milissegundos e nenhum servidor.
   - **Alternativa rejeitada agora:** Iroh (ADR-0022) — mais robusto (QUIC, NAT, identidade), mas é crate/dependência nova e o Spike S4 continua aberto; fica para o plano persistente.
   - **Alternativa rejeitada:** TCP — exige servidor/serviço e não descobre; o estado é um datagrama.
   - **Alternativa rejeitada:** BLE como transporte — throughput insuficiente; fica para pareamento/descoberta numa fase futura.
2. **Papéis:** **líder** (publica o estado) e **seguidor** (escuta, aplica e responde ACK). O líder é o aparelho que **inicia a sessão** (Ensaio/Agenda). **Sem conta**: a identidade é um `device_id` efêmero na sessão; não há login nem permissão de servidor.
3. **Payload (v1):** `{v, sessao, lider, seq, musica_id, indice, secao?, pausado, emitido_em}`.
   - **Snapshot a 1 Hz** + **evento imediato** em mudança (música, seção, pausa); o seguidor **ignora `seq` atrasado** (idempotência).
   - **Sem cifra/letra no pacote** — só ids e posição; o conteúdo vem do pacote de agenda local. Isso mantém o pacote pequeno e não redistribui conteúdo.
4. **ACK:** o seguidor responde `{sessao, device, seq}` ao líder; a tela do líder mostra **quantos estão em sync** e quem ficou para trás. Sem ACK, o seguidor é mostrado **"sem sync"** — não se finge que chegou.
5. **Fallback e autonomia:** sem rede a **sessão local** continua (já entregue). **Desligar sync** no seguidor para de aplicar o estado; **ReSync** pede um snapshot ao líder; **Retomar com sync geral** = o líder publica `pausado: false` e os seguidores voltam juntos.
6. **Segurança (v1, declarada):** rede local confiável (mesma Wi-Fi), **opt-in explícito** para entrar na sessão, TTL 1 (não sai do link), **nenhum segredo no repositório**. **Sem criptografia no v1** — o que circula é id/posição, não a cifra. PSK por QR e ingressão autenticada ficam para a fase de ingresso (ADR-0022), sem bloquear o ensaio.
7. **Plataformas:** Android, iOS e macOS. **Web fica fora** (não faz LAN), como a ADR-0022 já declara.
8. **Fora do escopo:** Matrix, conta/SSO, chat, cloud, merge de biblioteca, backup. A LAN **não** cria um segundo formato de verdade: ela só move a posição da sessão.

## Consequências

- **Ganho:** a banda sincroniza no ensaio/culto **sem internet, conta ou servidor**; o músico mantém autonomia (já entregue).
- **Custo:** implementar o socket multicast nos três alvos, a permissão de rede local (iOS 14+/macOS), o ACK e a UI de "quem está em sync"; testar em rede real (dois aparelhos).
- **Risco:** multicast pode ser bloqueado em redes com isolamento de clientes (AP isolation); o fallback local cobre, e a tela diz "sem sync". Sem criptografia no v1, quem está na mesma rede vê ids/posição (declarado).
- **Reversibilidade:** o payload é versionado (`v`); trocar o transporte por Iroh/QUIC não muda a UX nem o estado da sessão.

## Pontos que o dono decide

| Ponto | Opções | Recomendação |
|---|---|---|
| **Transporte da sessão** | UDP multicast (v1) · Iroh já | **UDP multicast**; Iroh no plano persistente |
| **Criptografia do v1** | sem (só ids/posição) · PSK por QR já | **sem** no v1; PSK com o ingresso |
| **Ingresso na sessão** | aberto na rede (opt-in) · PIN/QR já | **opt-in** no v1; PIN/QR na fase de ingresso |
| **ACK na tela** | contagem "N em sync" · lista nominal | **contagem** no v1; lista com a identidade (ADR-0022) |
| **Release** | a sessão LAN entra na R2 (com o mesh) · fica para a R3 | **R2**, como ponte para o palco conectado |

## Validação exigida (ao implementar)

- **Dois aparelhos reais na mesma rede**: líder publica, seguidor aplica em < 200 ms; ACK chega; pausa/retomada e reSync refletem.
- **Rede com isolamento**: o seguidor mostra "sem sync" e a sessão local continua.
- **Testes:** unitários do payload/estado, widget da UI de sync e E2E em **macOS, Android e iOS** (como os controles locais).


## Implementação (2026-12-11)

- **Protocolo:** `sessao_mesh.dart` — `MensagemDeSessao` (estado/ACK, `v=1`), sem cifra/letra, `seq` para idempotência.
- **Transporte:** `TransporteDeSessao` com par em memória (testes) e `TransporteMulticast` (UDP, TTL 1, best-effort; erro de rota não derruba a sessão).
- **Papéis:** `PublicadorDeSessao` (snapshot 1 Hz + mudança, conta ACK por dispositivo) e `SeguidorDeSessao` (ignora `seq` atrasado, responde ACK).
- **Tela:** botão **Rede** no leitor → **Publicar / Entrar / Desligar**; o seguidor aplica a posição respeitando **Livre/Pausado**; "N em sync" / "sem sync".
- **Testes:** 5 do protocolo/papéis, 2 do leitor e **E2E em macOS, Android e iOS** (transporte injetado).
- **Medido com o app nas duas pontas (2026-12-14, Mac × VM Windows 11, mesma /24):** `integration_test/mesh_duas_pontas_test.dart`, oito rodadas, nenhum ACK perdido. A volta de cada mudança passou de 200 ms em **2 das 4 rodadas de broadcast** (as duas com a VM como líder; o UDP cru reproduz, com mediana de 172,5 a 326,7 ms contra 7,7 a 10,8 ms no unicast) e em **nenhuma das 4 de multicast**. **O aceite de < 200 ms não se confirma no broadcast** ([medição](../insights/2026-12-14-sessao-ao-vivo-com-o-app-nas-duas-pontas.md)); a causa do atraso não foi medida. **Depois, o app ganhou o `TransporteUnicast` e o aceite foi refeito sobre ele (2026-12-14):** o unicast passou nos dois sentidos (p95 da confirmação de 83 mudanças: 30,2 a 40,1 ms com o Mac liderando e 101,6 a 104,9 ms com a VM liderando), e o broadcast com a VM liderando reprovou nas duas rodadas (p95 de 310,1 e 314,6 ms) — [insight](../insights/2026-12-14-transporte-unicast-da-sessao-ao-vivo.md) e a emenda 2, abaixo. **Medido em 2026-12-19 (Android físico × macOS, app nas duas pontas, mesma Wi-Fi /24, unicast):** `mesh_duas_pontas_test` passou — mudanças 22,3 / 15,6 / 9,5 ms (p95 22,3 ms), RTT p95 22,9 ms (mediana 19,5 ms), 5/5 periódicos. **Aberto:** dois celulares, Wi-Fi com isolamento de clientes e o iOS físico sem o entitlement. O `mesh_multicast_test` (os dois soquetes no mesmo aparelho) não pula mais e passa no emulador Android, no simulador iOS, no macOS e no Windows 11, mas **não** é a prova de dois aparelhos.


## Emenda proposta (2026-12-11) — transporte medido

A validação com duas máquinas reais (host macOS × **VM Windows 11**, mesma /24 —
[medição](../insights/2026-12-11-mesh-medido-broadcast-vence-multicast.md))
mostrou que **multicast e unicast UDP não passam** do host para a VM
(`No route to host`, com `ping` de 4,3 ms) e que **broadcast passa nos dois
sentidos** (estado + ACK). A decisão de transporte do v1 **não sobrevive à
medição**. Emenda:

- **v1 envia em broadcast** da sub-rede (`192.168.6.255:40485` no caso medido, ou
  `255.255.255.255` no link local); o receptor escuta na mesma porta. Payload,
  `seq`, ACK e estados **não mudam**.
- **Multicast fica opcional**, quando a rede suportar (o transporte já existe no
  código).
- **Firewall:** no Windows o app precisa da regra inbound UDP 40485; no macOS, do
  gate de rede local. Entra no onboarding da sessão.
- **Risco:** broadcast é ruído para a sub-rede (pacote pequeno, 1 Hz); AP
  isolation continua bloqueando e o fallback local cobre.

**Status da emenda:** **ACEITA pelo dono em 2026-12-11** — v1 em **broadcast da sub-rede**; multicast opcional. O endereço de broadcast é derivado da interface (`/24` no v1; override por configuração quando o ingresso por QR existir — o endereço pode ir no QR).

**Implementado e medido (2026-12-11):** `TransporteBroadcast` (UDP `40485`, broadcast da sub-rede, `/24`); `PublicadorDeSessao`/`SeguidorDeSessao` como antes. O teste **`integration_test/mesh_broadcast_test.dart`** rodou do Terminal do dono com o **app macOS (líder)** e o **probe PowerShell na VM Windows 11** (seguidor/ACK): a VM recebeu `seq 1` e `seq 2` e respondeu; o app contou **`emSync=1`**. A prova com o **app nos dois nós** depende do build Windows (em preparação).

## Emenda 2 (2026-12-14) — unicast aprendido por broadcast

A medição com o app nas duas pontas ([insight](../insights/2026-12-14-sessao-ao-vivo-com-o-app-nas-duas-pontas.md)) mostrou que o **broadcast passa de 200 ms** quando a VM lidera (mediana de 172,5 a 326,7 ms no UDP cru contra 7,7 a 10,8 ms no unicast). A [ADR-0037](0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) já manda o líder publicar em unicast depois do pareamento. Emenda:

- **O transporte do v1 passa a ser o `TransporteUnicast`.** Descobre as pontas por broadcast da sub-rede (porta 40485, a cada 3 s enquanto não conhece ninguém) e, achado um par, publica em unicast para cada um; par calado por 10 s sai, no máximo 32. Payload, `seq`, ACK e estados **não mudam**.
- **O broadcast fica só para a descoberta** e como reserva quando um envio unicast falha; `TransporteBroadcast` e `TransporteMulticast` continuam no código e se escolhem injetando `SongReaderPage.abrirTransporte` (uma linha).
- **Aceite de < 200 ms refeito sobre o unicast** (Mac × VM Windows 11, 83 mudanças por rodada): passou nos dois sentidos; o broadcast com a VM liderando não passou. O critério do teste conta a confirmação como o primeiro ACK do estado ou de um mais novo, com p95 de até 200 ms e nenhuma mudança confirmada depois de 2 s (a [seção 3 do insight](../insights/2026-12-14-transporte-unicast-da-sessao-ao-vivo.md) conta por que mudou no meio da medição).
- **Não resolve:** o iOS físico, que ainda precisa do entitlement para a descoberta por broadcast até o pareamento semear os pares (E-006 F5.14); o Wi-Fi com isolamento de clientes (a descoberta também falha); a falta de cifra (ADR-0037).
- **Reversão:** trocar `TransporteUnicast.abrir` por `TransporteBroadcast.abrir` no padrão de `SongReaderPage`.

**Status da emenda:** **ACEITA pelo dono em 2026-12-14**, depois de implementada e medida (por pedido dele: "implemente"). O v1 passa a ser o **unicast aprendido por broadcast**; o broadcast fica só para a descoberta e como reserva.

## Revisão (2026-12-14)

A [ADR-0037](0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) (**aceita em 2026-12-14**) revisa a decisão 6: sessão cifrada por chave de banda, ingresso por QR com a aprovação do líder e unicast depois do pareamento, o que dispensaria o entitlement de multicast da Apple. **A decisão vale; o código a segue só no unicast** (emenda 2, acima): a sessão continua em claro e sem pareamento até a F5.11 e a F5.12 do [E-006](../epics/E-006-palco-conectado.md), e os pares vêm da descoberta por broadcast.
