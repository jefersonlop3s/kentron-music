# ADR-0067: Identidade local — pessoas, dispositivos, formações e administração

**Status**: **ACEITA** pelo dono em 2026-12-23 (chat: *"deixe isso claro nas ADRs e sigo com a aprovação"*). Proposta no mesmo dia a partir das respostas do dono no caderno/chat de 2026-12-23. O aceite registra que a ausência de OAuth agora não fecha a porta a Google/Apple/Microsoft no futuro (ver "Extensibilidade futura").
**Data**: 2026-12-23
**Repositório(s) afetado(s)**: kentron-music (`crates/notation_bundle`, `crates/kentron_ffi`, `crates/band_link`, `apps/kentron_app`)
**Épicos**: [E-012 — Banda: membros, funções, liderança e compartilhamento de agenda](../epics/E-012-banda-membros-funcoes-lideranca-e-compartilhamento.md) · [E-006 — Palco conectado](../epics/E-006-palco-conectado.md)
**Relaciona-se com**: [ADR-0037](0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) e emenda 2 (âncora/host, autoridade e sucessão), [ADR-0038](0038-funcao-do-musico-perfil-evento-e-lider.md) (função, liderança e perfil), [ADR-0063](0063-varias-bandas-por-musico.md) (vários grupos por músico), [ADR-0068](0068-ics-kentron-calendario-e-compartilhamento-manual.md) (metadados de contatos no `.ics`)

## Contexto

**O app hoje conhece aparelho, não pessoa.** Na banda, `MembroVisto` (`crates/kentron_ffi/src/banda.rs:125`) é a chave pública X25519 do aparelho + `id` + `nome` + `eh_host` + `desde` + `capacidades`; o `nome` é o **nome do aparelho** (`nomeDoAparelho`, default o hostname da máquina — no aparelho do dono aparece `localhost` em "Seu nome na banda"). Aprovar um pedido no pareamento cria um membro por aparelho. Não existe id de pessoa, nem N dispositivos por pessoa; dois músicos no mesmo aparelho também não existem (a [ADR-0063](0063-varias-bandas-por-musico.md) deixou "multiusuário no mesmo aparelho" e "chaves por banda" fora de escopo). A [ADR-0037](0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) prende autoridade ao host/âncora por aparelho; a [ADR-0038](0038-funcao-do-musico-perfil-evento-e-lider.md) separa função, papel e liderança, mas tem nove pontos em aberto.

**Na agenda, pessoa é texto livre.** `Participante` (`bundle.rs:1204`)/`ParticipanteAgenda` (`bridge.rs:4228`) é só `nome` + `papeis`; `Execucao.atribuicoes` casa por nome em minúsculas. Não há vínculo participante ↔ contato ↔ aparelho, nem lista reutilizável de quem toca.

O dono decidiu em 2026-12-23 (caderno e chat):

- **Pessoa/contato único**, com várias formas de contato (telefone, e-mail); uma pessoa pode ter **vários dispositivos** (smartphone, tablet, PC, notebook); **um dispositivo pertence a uma pessoa só** (sem compartilhar aparelho agora).
- Uma pessoa pode exercer **várias funções** e participar de mais de um grupo. A **banda/ministério** tem todos; dentro dela há **formações** (o "grupo" do caderno: uma **lista de pessoas** que estará em dado culto/evento/ensaio), reutilizáveis; a banda pode ter N formações. Ex.: 9 pessoas, 3 aptas a bateria, 3 a baixo, 2 a guitarra, 4 a violão, 3 a voz, 2 a teclado, 3 ministros, 3 líderes; a formação escolhe quem toca e a escala reveza por evento/música. Todos têm um **papel principal** por pessoa; o evento pode alterar, e sem alteração vale o principal.
- A identidade é **local**; contatos vêm do **picker do aparelho**; tudo offline.
- **Líder** é função na banda/grupo; **administrador** é quem adiciona membros/contatos e gere o host/âncora, podendo haver mais de um e passar o "bastão"; o **âncora** no evento é designado pelo líder/administrador ao criar a agenda, de preferência entre quem está na agenda (se um líder/diretor musical estiver escalado, ele), com até **2 substitutos** para emergência. Se o âncora e os substitutos não estiverem disponíveis no início do evento, abre-se **votação dentro do app** para outro assumir.

## Decisão

1. **Pessoa local (`Pessoa`/`Integrante`)**: id local estável (aleatório, nunca o nome do aparelho), nome de exibição e lista de **meios de contato** (`telefone`/`email`, vários de cada). Pode ter vínculo em várias bandas/grupos; o id local não é credencial de segurança nem é enviado como prova. A identidade de segurança da banda continua sendo a chave X25519 do **aparelho** (`band_link`), agora mapeada a uma pessoa.
2. **Dispositivos por pessoa**: uma pessoa pode ter N dispositivos; cada dispositivo (chave do aparelho) pertence a no máximo **uma** pessoa por vez — não há dispositivo compartilhado entre pessoas. No pareamento/aprovação, o admin **associa o dispositivo a um Integrante já cadastrado** (ou cria o Integrante, se não existir); nunca cria um membro duplicado com o hostname. Remover/revogar o dispositivo não apaga a pessoa nem seus outros dispositivos; trocar um dispositivo de pessoa exige revogá-lo da pessoa anterior antes. O custo de correlação entre bandas por usar a mesma chave de aparelho segue o já declarado na ADR-0063.
3. **Vínculo na banda e funções**: `IntegranteDaBanda` liga `pessoa_id` à banda e guarda `funcoes`/papéis (vários, ex.: teclado, guitarra, violão, baixo, bateria, voz, ministro, líder — vocabulário aberto) e o **principal** (um deles). As funções são do vínculo com a banda (a mesma pessoa pode ter funções diferentes noutra banda); `principal` é o padrão do evento, alterável na formação/escala por evento e por música sem mudar o cadastro. Liderança e administração são tratadas à parte (item 6), não se misturam com a função musical.
4. **Formações reutilizáveis**: `Formacao` da banda = id, nome e lista de `pessoa_id` **pertencentes àquela banda** (subconjunto; não é outra banda e não inclui gente de fora). Pode haver N por banda; o evento/agenda escolhe ou carrega uma formação existente ("adicionar grupo existente") e pode ajustar quem está nele. O evento **guarda o próprio recorte** (ids + nomes + funções) para o histórico e o envio não mudarem quando a formação for editada depois; o id do integrante entra como campo aditivo no JSON da agenda/`.zip`, e a importação casa por id/contato/nome sem sobrescrever em silêncio.
5. **Contatos do aparelho**: a seleção usa o **picker nativo** (Android/iOS) — sem varredura ampla da agenda de contatos e sem upload. O app copia localmente o nome, telefones e e-mails escolhidos e pode guardar um vínculo opcional ao contato do smartphone (identificador local, não exportado). Google/iCloud APIs e OAuth ficam fora. Permissões e textos de uso (Android/iOS) e a Política de Privacidade são atualizados; recusa de permissão não vira lista vazia silenciosa, diz o motivo.
6. **Líder, administrador e âncora**:
   - **Líder** = função de liderança com escopo (banda/área/evento), conforme ADR-0038; pode ou não ser administrador.
   - **Administrador** = permissão de gestão da banda (integrantes, contatos, designação de âncora/substitutos, permitir entrada/saída). Pode haver mais de um; é transferível ("passar o bastão") e **nunca pode ficar zero**: o último admin designa outro antes de sair/transferir; a mudança é registrada localmente (quem/quando).
   - **Âncora** = papel técnico do aparelho que hospeda a sessão (ADR-0037). Para um evento/agenda, o líder ou administrador designa o âncora ao criar a agenda e até **2 substitutos**, em ordem. Preferência: um dos integrantes presentes na formação do evento; se houver líder ou diretor musical escalado, ele (podendo ou não tocar). Se no início do evento o âncora designado e os substitutos não estiverem disponíveis, o app abre **votação** entre os integrantes/dispositivos presentes na formação para eleger outro âncora; a votação vale só para aquele evento, não altera administrador, líder nem o vínculo. A implementação segura da votação (votos autenticados pela chave do par, quórum/maioria, empate, prazo e falha explícita sem quórum) é fatia da autoridade/sessão da E-006 (ADR-0037 emenda 2) e precisa de prova negativa antes de entrar; nada de queda silenciosa de autoridade.
7. **Persistência e privacidade**: pessoas, contatos e formações são dados locais do usuário, entram no Backup como o restante da biblioteca e **não são enviados** a servidor. A sincronização compartilhada (`sync`) é sempre um arquivo `.ics`/pacote gerado e compartilhado manualmente pelo usuário, com metadados de contatos selecionados e opt-in (ADR-0068); nunca leva chaves de aparelho, credenciais ou tokens. Contatos de terceiros só saem por ação explícita e com aviso de que ficam visíveis no arquivo.

## Extensibilidade futura (OAuth Google/Apple/Microsoft)

"Sem OAuth" é escopo desta fase, não decisão permanente: o dono quer a estrada pavimentada para Google/Apple/Microsoft no futuro. O modelo local de Pessoa, meios de contato, dispositivos, formações e papéis é a fonte offline e não tem dependência de provedor; um provedor futuro entra como **adaptador opcional** (OAuth/People API/Calendar API) que importa ou associa contatos/calendário e mantém o modelo local autoritativo. Nada aqui impede adicionar um provedor externo e a credencial no cofre no momento certo; nada disso é requisito para o app funcionar sem rede.

## Alternativas rejeitadas

- **Conta/OAuth (Google etc.) como identidade** (pergunta do dono respondida em 2026-12-23): exige internet/conta para todos, exclui offline/alpha, não vincula aparelhos sozinho, não autentica pareamento/sessão e desloca a fronteira de dados; o dono decidiu identidade local e "sem OAuth".
- **Nome do aparelho = membro** (situação atual): impede N aparelhos por pessoa, duplica pessoas e não distingue aparelho de integrante.
- **Dispositivo compartilhado entre pessoas**: fora de escopo por decisão explícita do dono; reabre com caso de uso (aparelho da igreja) e ADR própria.
- **Formação como banda/grupo independente**: formação é subconjunto de pessoas da banda, não um novo grupo com chaves/sessão próprias; confundir os dois foi o que o dono corrigiu no caderno.
- **Ler toda a agenda de contatos (READ_CONTACTS amplo) ou subir contatos**: o picker nativo atende e preserva a privacidade.
- **Administrador = host/âncora**: separa pessoa/permissão (admin, transferível) de papel técnico (âncora, escolhido no evento) — evita que trocar de aparelho troque o dono da banda.
- **Votação de emergência sem autenticação/sem quórum**: permitiria personificação; a votação só entra com provas negativas e ligada à sessão cifrada da E-006.

## Consequências

- **Ganhos:** uma pessoa aparece uma vez na banda com todos os seus aparelhos e funções; a formação/escala reflete a realidade (9 pessoas, 3 bateristas revezando); aprovar um aparelho não cria "outro Jeferson"; contatos ficam no aparelho e acessíveis offline; administração e âncora deixam de ser a mesma coisa.
- **Custos:** modelo/JSON/ponte novos (Pessoa, meios de contato, IntegranteDaBanda, Formacao); associação dispositivo↔pessoa no fluxo de aprovação; migração de agendas antigas (nome texto → snapshot com id quando possível); permissões/pickers e privacidade em Android/iOS; registro de mudanças de admin; a votação de emergência depende de transporte, sessão e autoridade da E-006.
- **Limites e riscos:** a identidade local não prova entre aparelhos sozinha que são da mesma pessoa — o vínculo é administrado localmente no pareamento; contatos no `.ics` são visíveis (opt-in/adr-0068); funções/aptidões são vocabulário aberto (sem taxonomia fechada agora); o perfil global da ADR-0038 e os nove pontos de B0 continuam onde estão, exceto o que aqui foi decidido; sync entre aparelhos é por arquivo (foto) ou sessão LAN, não em tempo real.
- **Pressuposto declarado:** um dispositivo pertence a uma pessoa por vez; um músico pode ter vários aparelhos; o admin local é confiável no aparelho onde edita; não há conta nem servidor.

## Validação exigida (ao implementar)

- Rust: persistência/leitura de Pessoa, contatos múltiplos, vínculo na banda/funções/principal e Formacao; um dispositivo nunca associado a duas pessoas (recusa/revincula só após revogar); N dispositivos na mesma pessoa; remover dispositivo preserva pessoa; formação só aceita integrante da banda; evento guarda snapshot da formação e padrão principal, overrides por música; id local não vira caminho/credencial.
- Administração/âncora: nunca zero admins; transferência de bastão; designação de âncora + 2 substitutos; ordem de tentativa; votação de emergência (quando implementada) com voto autenticado, dupla votação recusada, quórum e empate definidos, falha explícita sem rede/quórum; revogado não vota; resultado restrito ao evento.
- Contatos: picker real em Android/iOS (sem leitura ampla), cancelamento/recusa diz; nenhum contato sai do aparelho; `.ics`/Backup só com o que foi escolhido e sem chaves/credenciais (ADR-0068).
- Flutter: tela Banda/Membros com integrante, dispositivos, funções/principal e contato; aprovação associa a integrante; formação reutilizável e "adicionar grupo existente"; escala com papel padrão e alteração por evento/música; ARBs pt/en/es; auditoria de segurança (skill `auditoria-de-seguranca`) e privacy declarations.

## Referências

- [ADR-0037 — Pareamento da banda por QR e sessão cifrada](0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) (emenda 2: host/condutor/autoridade e sucessão)
- [ADR-0038 — A função do músico e a liderança da banda](0038-funcao-do-musico-perfil-evento-e-lider.md)
- [ADR-0063 — Várias bandas por músico](0063-varias-bandas-por-musico.md)
- [ADR-0068 — `.ics` Kentron, calendário do aparelho e compartilhamento manual](0068-ics-kentron-calendario-e-compartilhamento-manual.md)
- Insights: [membros e papéis](../insights/2026-12-10-membros-e-papeis.md), [banda a partir de contatos e convites](../insights/2026-12-10-banda-contatos-e-convites.md), [ideias para o futuro](../insights/2026-12-10-ideias-para-o-futuro.md)
- Código: `crates/kentron_ffi/src/banda.rs`, `crates/band_link/src/{host,musico,identidade}.rs`, `apps/kentron_app/lib/src/stage/{banda_page,banda_no_app,pareamento_da_banda,agenda_editor_page,escala_da_agenda}.dart`.
- [E-016 — Experiência de uso](../epics/E-016-experiencia-de-uso.md) — a decisão 5 pergunta sobre os nomes do §6, e o [PENDING](../PENDING.md) registra que o §7 ainda não vale no backup. Vínculo de 2026-12-25; não muda esta decisão.
