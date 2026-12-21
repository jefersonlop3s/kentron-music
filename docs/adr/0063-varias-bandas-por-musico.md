# ADR-0063: Várias bandas por músico — vínculo por banda, papéis por banda e cifras entre bandas

**Status**: **PROPOSTA** (aguardando o aceite do dono, 2026-12-21)
**Data**: 2026-12-21
**Repositório(s) afetado(s)**: kentron-music (`crates/band_link`, `crates/kentron_ffi`, `apps/kentron_app`)
**Épicos**: [E-006 · Palco conectado](../epics/E-006-palco-conectado.md) (pareamento, transporte e sessão da banda) e [E-012 · Banda: membros, funções, liderança e compartilhamento de agenda](../epics/E-012-banda-membros-funcoes-lideranca-e-compartilhamento.md) (membros, papéis e perfil)
**Revisa**: o pressuposto **um aparelho = uma banda** que a fatia E da [ADR-0037](0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) implementou no app (a ADR em si não o decidiu como regra de produto). Não altera o protocolo do fio, a chave de sessão por par, a geração, a sucessão nem a autoridade da ADR-0037 e da emenda 2.

## Contexto

**Requisito do dono (2026-12-21):**

> *"Precisamos de liberdade para que um membro possa estar em mais de uma banda. Até mesmo compartilhar cifras entre elas. Também, ele pode ser líder de uma banda e apenas membro em outra."*

O protocolo da banda já é **por banda**: a [ADR-0037](0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) faz o `band_id` ser o hash da chave Ed25519 da banda (16 bytes, autocertificado), o `Host` guarda as chaves de par dos membros daquela banda e a `Filiacao` do músico carrega a credencial e a chave de par **daquela** banda (`crates/band_link/src/{identidade,host,musico}.rs`). O que é **único no app** é o estado em volta:

- `apps/kentron_app/lib/main.dart` cria **uma** `BandaNoApp` e o `BandaScope` é global ("o `main` cria **uma** banda e o app inteiro a usa, porque o transporte da sessão vive com a banda, não com a tela" — `banda_scope.dart`).
- O cofre do sistema guarda a identidade do aparelho em `aparelho` e **um único** estado da banda em `estado` (`BandaNoApp`: `_chaveDoAparelho = 'aparelho'`, `_chaveDoEstado = 'estado'`), um `BandaGuardada` que é `ancora(HostDaBanda)` **ou** `membro(FiliacaoDaBanda)` (`cofre_da_banda.dart`, `banda_no_app.dart`).
- `criarBanda` e `entrarNaBanda` recusam quando o aparelho já tem estado ("este aparelho já está numa banda"); o papel é global (`PapelNaBanda { nenhum, ancora, membro }`), não por banda.
- A caixa de cifras da âncora mora num arquivo único (`<raiz>/.banda_caixa.json`, `caixa_da_banda_em_disco.dart`) e o estado das cifras recebidas/sincronizadas/pendentes e o envio à banda são globais (`cifras_da_banda.dart`, `cifras_sincronizadas.dart`, `cifras_recebidas.dart`, `enviar_a_banda.dart`).
- A tela Banda (captura de 2026-12-21 no Motorola: "teste · 2 na banda", membros "mcbk-m5.local" e "localhost", "Cifras da banda", "Sair da banda") mostra uma banda só; não há lista, escolha de ativa nem "entrar em outra" sem sair.

A identificação do músico já é uma chave X25519 por aparelho (`ChaveDoAparelho`, `identidade.rs`), e a credencial é assinada por banda. O que falta é a **liberdade de vínculos**: o mesmo músico, com a mesma identidade, em várias bandas, podendo ter papéis diferentes em cada uma e levando cifras do seu acervo de uma para outra — sem servidor, sem conta e sem misturar as bandas.

## Decisão

1. **Identidade única do músico/aparelho; vínculos por banda.** A chave X25519 do aparelho (`kentron.banda.aparelho`) continua **única** — é o mesmo músico em todas as bandas. O que se multiplica são os **vínculos**, um por banda: `banda_id` (16 bytes, 32 hex; o hash da chave da banda), nome da banda, **papel local** (`ancora` ou `membro`) e o **estado durável daquela banda** (o `HostDaBanda` se este aparelho é a âncora; a `FiliacaoDaBanda` se é músico). O aparelho pode ter N vínculos de qualquer combinação — em particular **âncora/líder de A e membro de B** ao mesmo tempo. O papel é por vínculo, não global.

2. **Cofre e migração.** No cofre do sistema (nada em arquivo/preferência/log; falha do cofre continua bloqueando a banda, sem plano B):
   - `kentron.banda.aparelho` — a identidade X25519 (como hoje).
   - `kentron.banda.indice` — JSON com a lista de vínculos `{banda_id (hex de 32), nome, papel, visto_em}` (sem segredos; teto de 32 vínculos; `banda_id` fora de 32 hex é recusado, não é nome de chave).
   - `kentron.banda.estado.<banda_id_hex>` — os bytes que `HostDaBanda.paraOCofre()` ou `FiliacaoDaBanda.paraOCofre()` já devolvem, um por banda.
   - **Migração na primeira abertura** (preserva a banda atual, ex.: "teste" no aparelho do dono): sem `indice` e com o `estado` legado, ler o `BandaGuardada`, extrair o `banda_id` do host/filiação, gravar `estado.<id>`, gravar o índice com um vínculo e só então apagar o `estado` legado. Sem estado legado, o índice nasce vazio. O `aparelho` não é reescrito.

3. **Gerenciador, banda ativa e telas.** O `main` cria um **gerenciador** (`BandasNoApp`, exposto pelo `BandaScope`) com um `BandaNoApp` por vínculo e a **banda ativa** (persistida no índice). A tela Banda vira **Minhas bandas**: lista (nome, papel âncora/líder × membro, nº de membros, estado de contato), selecionar a ativa, **Criar uma banda** (novo vínculo de âncora), **Entrar em outra banda** (QR; acrescenta um vínculo de membro sem tocar nos existentes; a mesma banda já vinculada é recusada com o motivo), e, na banda ativa, as ações de hoje (convite/QR, pedidos/aprovação, membros, condutor, sucessor, encerrar se âncora, **Sair desta banda** se membro). Sair, ser removido ou encerrar apaga **só** o vínculo, as chaves e o estado **daquela** banda (e a caixa local se era âncora); a identidade e as outras bandas ficam. A recusa "este aparelho já está numa banda" sai; o que resta é "já existe um vínculo com esta banda" (idempotência/recusa explicada).

4. **Transporte, sessão e autoridade, por vínculo.** Cada vínculo tem o seu `Host`/`Filiacao`, o seu transporte (porta/rota do QR daquela banda), a sua caixa, a sua geração e sucessão (ADR-0037, emenda 2) — nada se mistura. Ao abrir, todos os vínculos são restaurados (âncora reabre e renova; membro fala com a âncora dele); a falha de um vínculo é dita na tela e não derruba os outros. A **banda ativa** comanda o Modo Palco/sessão e o envio à banda: o músico conduz ou ouve **uma** banda por vez (a sessão de palco não roda em duas ao mesmo tempo). O QR/convite é sempre de uma banda (o da ativa; a âncora de A pode gerar o convite de A). O host de B vê a chave do aparelho do músico — a mesma que o host de A vê —, então hosts que cooperem poderiam correlacionar o mesmo aparelho entre bandas; sem servidor, ninguém mais vê isso, e o trade-off fica declarado (ver Alternativas).

5. **Cifras entre bandas.** O acervo de obras e o histórico de revisões continuam **do músico** (não da banda). Cada banda tem a sua caixa (na âncora) e o seu estado de cifras: a caixa da âncora passa a `<raiz>/.bandas/<banda_id_hex>/caixa.json` (o arquivo `.banda_caixa.json` legado migra para a banda migrada); recebidas, pendentes e sincronizadas são **por banda** (chaveadas por `banda_id`); o "Cifras da banda" mostra a da ativa (e a origem por banda onde houver lista unificada). O envio **"Enviar à banda"** escolhe o destino (padrão: a ativa; com várias, um seletor) e sela na caixa **daquela** banda. **Compartilhar uma cifra de uma banda com outra** é ação explícita do músico: uma cifra recebida de A já vira revisão no acervo local (como hoje, ADR-0040) e pode ser enviada a B pelo mesmo envio, como revisão nova/atualização de B, com o histórico local preservado. **Não há transferência automática** de A para B: as caixas e as sessões são isoladas e o músico é o elo. Os limites de tamanho, cota por autor e recusa da ADR-0039 valem por caixa/banda.

6. **O que não muda.** O protocolo Noise `XK`, o AEAD, a chave de sessão por par, a geração/sucessão, a autoridade da emenda 2, o `banda_id` autocertificado, os limites de membros/pedidos/tentativas, a biblioteca, o Backup e o "Compartilhar agenda" (E-012 B2), o `conteúdo` de uma obra e a procedência (ADR-0012/0013). **Fora desta ADR:** conta/Matrix (ADR-0022, R2+), convite online, perfil do músico em três níveis e liderança plural (ADR-0038, B0–B3), mais de um host/âncora **na mesma** banda (segue um, com sucessão pela emenda 2), multiusuário no mesmo aparelho, chaves por banda/pseudônimos.

## Alternativas rejeitadas

- **Uma banda ativa e "trocar" (sair/entrar):** apagaria o vínculo/estado a cada troca, não permitiria ser âncora de A e membro de B ao mesmo tempo, e perderia pedidos/cifras/estado de A. Rejeitada pelo requisito.
- **Um "perfil"/conta separado por banda no app:** duplicaria identidade, cofre e acervo; o dono falou do **mesmo membro**, não de contas. Rejeitada.
- **Chave do aparelho por banda (pseudônimo por banda):** evitaria a correlação entre bandas, mas quebra a identidade única do músico e o vínculo com o perfil (ADR-0038); o aparelho teria N chaves e N identities. Fica como opção futura para o perfil, não agora.
- **Servidor/Matrix para a lista de bandas e o compartilhamento:** resolveria o catálogo e a cópia entre bandas, mas é o R2+ (ADR-0022), exige conta e não é necessário: a lista é local e o músico é o elo. Rejeitada para esta entrega.
- **Compartilhar cifras automaticamente entre bandas:** sem servidor; e o conteúdo de terceiro/obra protegida (ADR-0012/0013) e o consentimento pedem ação do músico. Rejeitada.

## Consequências

**Ganhos.** O músico fica em quantas bandas quiser, com o mesmo aparelho e a mesma identidade; pode ser líder/âncora de uma e membro de outra; sair/remover/encerrar uma não toca nas outras; o acervo de obras serve a todas e a cifra recebida de A pode ser oferecida a B com um envio explícito; a migração preserva a banda atual sem apagar nada; as bandas continuam isoladas criptograficamente (chaves de par, caixa, geração e sessão por banda).

**Custos e riscos.**
- **Refatoração no app:** `BandaNoApp` hoje mistura uma banda com estado global; `main.dart`, `BandaScope`, `BandaPage`, `EnviarÀBanda`, `CifrasDaBanda`/`CifrasRecebidas`/`CifrasSincronizadas`, `caixa_da_banda_em_disco` e os testes de banda precisam passar a trabalhar por vínculo/ativa. É a maior parte do custo.
- **Cofre com índice + N estados:** nova chave `indice`, uma chave de estado por `banda_id`, migração do par legado (`aparelho` + `estado`), e a regra de que o índice não contém segredos e o id não vira caminho arbitrário (hex de 32). O caminho da caixa em `.bandas/<id>/caixa.json` usa o mesmo id validado.
- **N transportes/renovações ao abrir:** cada vínculo restaurado é uma âncora (porta) ou um membro (renovação com o host). O teto de 32 vínculos limita o custo; uma porta em uso/falha de rede é dita por vínculo e não derruba os outros; a sessão de palco é só da ativa.
- **Correlação entre bandas:** com a identidade X25519 única, hosts de bandas diferentes que cooperem podem reconhecer a mesma chave pública do aparelho; sem servidor, não há quem cruze isso fora dos hosts. Declarado; pseudônimo por banda foi rejeitado agora.
- **Cifras entre bandas:** o envio de A para B é uma revisão nova (o músico), não uma transferência automática; quem tem o aparelho vê/leva o conteúdo do acervo — é o mesmo risco de hoje com o Backup/biblioteca local. A caixa de A não é lida por B; recebidas/pendentes são por banda; o histórico local não perde a origem.
- **Privacidade do índice:** nomes de banda no cofre do sistema (não em `ajustes.json` nem em arquivo comum); "apagar" continua sendo sair de cada banda/encerrar; a Política de Privacidade (termo §12.1) precisa citar as várias bandas e os nomes no aparelho.

**Segurança (a auditar antes de entregar).** A mudança toca o cofre e o pareamento: exige a skill `auditoria-de-seguranca` e testes negativos de isolamento — datagrama de A não decifra na sessão de B; a chave de par de A não abre B; o índice recusa `banda_id` que não seja 32 hex; a remoção/saída em A apaga só as chaves/estado de A; um vínculo corrompido não impede os outros; a migração não deixa o estado legado para trás nem perde a banda.

## Validação exigida (ao implementar)

- **Cofre/migração:** índice + `estado.<id>`; estado legado vira vínculo e é apagado só depois; índice ilegível/ausente; falha do cofre não cria banda; id inválido recusado; nada em arquivo/log.
- **Gerenciador (Rust/Dart com a ponte real, loopback):** criar A e entrar em B sem sair de A; A como âncora e B como membro; restaurar as duas; a ativa comanda a sessão de palco e troca de ativa; sair/remover/encerrar em A não muda B; remover A não derruba o transporte de B; a mesma banda de novo é recusada explicando; a migração preserva a banda "teste".
- **Cifras:** caixa/estado por banda; enviar cifra de A para B (revisão nova no acervo, caixa de B, caixa de A intacta); recebidas/pendentes por banda; a UI escolhe a banda; nenhuma caixa de A é lida por B.
- **Negativos:** datagrama de A não decifra na sessão de B; chave de par de A não abre B; `banda_id` fora de 32 hex; vínculo corrompido isolado; o índice não cresce além do teto.
- **Gate:** `cargo test --workspace`, `flutter test`, `flutter analyze`, clippy/fmt, `check_arb`/`verificar_l10n` (textos novos de "Minhas bandas"), `verificar_refs`/`verificar_adr`, `scripts/ci-local.sh` e a auditoria de segurança em `docs/audit/`. A prova em aparelho físico de um caso real com duas bandas (uma no Motorola e outra noutro aparelho da LAN) fica com o dono, enquanto depender do segundo aparelho.

## Referências

- [ADR-0037 — Pareamento da banda por QR e sessão cifrada](0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) e emendas 1 e 2 (banda, chave por par, host/condutor/autoridade, sucessão).
- [ADR-0038 — Função do músico, perfil e liderança](0038-funcao-do-musico-perfil-evento-e-lider.md) (perfil do músico e liderança plural: fora desta ADR, continua em B0/B3).
- [ADR-0039 — Enviar a cifra à banda](0039-enviar-a-cifra-a-banda.md) (caixa, cota por autor, envio explícito) e [ADR-0040 — Versionamento de cifras por revisão](0040-versionamento-de-cifras-por-revisao.md).
- [ADR-0022 — Identidade, sincronização e backup](0022-identidade-sincronizacao-e-backup.md) (R2+, fora) e [ADR-0013 — Link como referência e fronteira do áudio](0013-link-de-musica-referencia-playlist-e-fronteira-do-audio.md).
- [E-006 · Palco conectado](../epics/E-006-palco-conectado.md) e [E-012 · Banda](../epics/E-012-banda-membros-funcoes-lideranca-e-compartilhamento.md); [PENDING](../PENDING.md) (item aberto da proposta) e [ROADMAP](../ROADMAP.md).
- Código: `crates/band_link/src/{identidade,host,musico,banda}.rs`; `apps/kentron_app/lib/main.dart`, `apps/kentron_app/lib/src/stage/{banda_no_app,banda_scope,banda_page,cofre_da_banda,caixa_da_banda_em_disco,cifras_da_banda,cifras_sincronizadas,cifras_recebidas,enviar_a_banda}.dart`.
