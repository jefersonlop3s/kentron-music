# ADR-0068: `.ics` Kentron — marcador próprio, metadados na descrição, calendário do aparelho e compartilhamento manual sem OAuth

**Status**: **ACEITA** pelo dono em 2026-12-23 (chat: *"deixe isso claro nas ADRs e sigo com a aprovação"*). Proposta no mesmo dia a partir das respostas do caderno/chat do dono de 2026-12-23. O aceite registra que a ausência de OAuth agora não fecha a porta a Google/Apple/Microsoft no futuro (ver "Extensibilidade futura").
**Data**: 2026-12-23
**Repositório(s) afetado(s)**: kentron-music (`crates/kentron_ffi`, `apps/kentron_app`, `packages/core_l10n`)
**Épico**: [E-012 — Banda: membros, funções, liderança e compartilhamento de agenda](../epics/E-012-banda-membros-funcoes-lideranca-e-compartilhamento.md)
**Emenda**: [ADR-0034](0034-backup-restauracao-e-agenda-no-calendario.md) (agenda no calendário do aparelho)
**Relaciona-se com**: [ADR-0066](0066-agenda-com-hora-duracao-padrao-e-corte-automatico.md) (hora/corte no `.ics`), [ADR-0067](0067-identidade-local-pessoas-dispositivos-formacoes-e-administracao.md) (pessoas/contatos no `.ics`), [ADR-0039](0039-enviar-a-cifra-a-banda.md)/E-012 B2 (pacote `.zip`)

## Contexto

Hoje `agenda_ics` (`crates/kentron_ffi/src/agenda_ics.rs`) gera um `.ics` válido com `PRODID:-//Kentron Music Hub//Agenda//PT`, `UID:<id>@kentron`, `DTSTART;VALUE=DATE` (sem hora), `SUMMARY`, `DESCRIPTION` só com o repertório e `CATEGORIES` do tipo. A tela da Agenda (`agenda_page.dart` → `agenda_ics_export.dart`) exporta esse arquivo: no desktop abre o diálogo de salvar; no celular grava em `<raiz>/exports/agenda-AAAA-MM-DD.ics` e abre a **folha de compartilhamento do sistema** (`share_plus`), exatamente o que aparece nos prints do dono (WhatsApp, Mensagens etc.). O "Compartilhar agenda" da E-012 B2 é outro artefato: `.zip` do evento com cifras e links, que só outro Kentron importa.

O que **não** existe: escrita direta no calendário do aparelho, leitura de `.ics` pelo app, identificador que diga que o arquivo é uma agenda Kentron, hora/links de reunião, metadados de músicas/cifras/contatos no arquivo. O `pubspec.yaml` tem `share_plus`/`file_selector`/`url_launcher`, mas não plugin de calendário nem de contatos; não há permissão de calendário/contatos no AndroidManifest/Info.plist.

O dono decidiu em 2026-12-23:

- só o `.ics` com **identificador próprio do Kentron** adiciona agenda no app, e ainda assim ele continua compatível com outros apps de agenda;
- o compartilhamento é o **manual, pela folha do sistema** (o usuário escolhe e-mail, WhatsApp, grupo/chat); sem OAuth e sem envio automático;
- o evento vai para o **calendário do usuário** e o Kentron vira **leitor de `.ics`** ("abrir no Kentron");
- links de reunião (Google Meet, Apple, Microsoft, Zoom etc.) como campos compatíveis, abrindo nos apps nativos;
- ao criar a agenda, a **descrição** leva dados das músicas + footprint (`sha256`, título, tags ID3/MP4) e metadados de contatos para a sincronização compartilhada;
- a marca Kentron deve ficar visível; **sem OAuth** e **sem Google Calendar/Meet API**.

## Decisão

1. **Marcador e versionamento:** o `.ics` Kentron leva, no `VCALENDAR`, `PRODID:-//Kentron Music Hub//Agenda//<versão>//pt-BR` (já existente, mantido), `X-KENTRON-AGENDA:1` e `X-KENTRON-SCHEMA:1`, além de `UID:<id>@kentron` estável por evento. **Só** arquivo com `X-KENTRON-AGENDA` em valor/versão conhecido é adicionado à agenda do Kentron; `.ics` sem o marcador é **recusado com mensagem explícita** ("não é uma agenda Kentron") e não adiciona evento. As propriedades `X-` são ignoradas por Google/Apple/Outlook etc. e os campos padrão (`VEVENT`, `DTSTART`, `SUMMARY`…) seguem RFC 5545 — os outros calendários continuam lendo normalmente. O marcador identifica formato, **não autentica**: um `.ics` de terceiro pode copiá-lo; a importação trata tudo como entrada não confiável.
2. **Conteúdo do `.ics` (um `VEVENT` por evento):**
   - `DTSTART`/`DTEND` conforme a ADR-0066: sem hora, `VALUE=DATE` (dia inteiro); com hora, `DATE-TIME` local (floating, sem `TZID`) e `DTEND` com o fim efetivo (4 h/corte automático), inclusive atravessando a meia-noite;
   - `SUMMARY` = nome do evento; `CATEGORIES` = tipo; `DESCRIPTION` = texto humano (repertório com tons, marca Kentron, aviso de origem) **+ bloco Kentron delimitado e versionado** com os metadados; `URL`/`CONFERENCE` para os links de reunião;
   - **Footprint das músicas**, por execução: `song_id`, título, `sha256` da cifra em uso (texto canônico/`song.cho`), `sha256` do áudio quando houver, tags ID3/MP4 relevantes (título/artista/álbum/artista do álbum etc.) e o que está disponível (cifra/gravação). Usa o **sha256 que já existe** (não há sha1 de música no núcleo). O `.ics` **não carrega o texto da cifra nem o áudio** — isso é do pacote `.zip` (E-012 B2); o footprint serve para identificar a lista de músicas/cifras e, na importação, casar por id/hash: hash divergente ou obra/cifra ausente é mostrado como conflito/falta, nunca sobrescrito ou descartado em silêncio;
   - **Metadados de contatos** (sync compartilhado = agenda): nome do integrante, telefones/e-mails, funções/papel principal e, se fizer parte do que foi escolhido, a formação/participantes; **nunca** chaves de aparelho, credenciais, tokens ou caminhos locais. Só vão os contatos que o admin **escolher explicitamente (opt-in)** para aquele compartilhamento, com aviso de que o bloco fica visível na descrição para qualquer app de calendário e para quem receber o arquivo. O tamanho do bloco é limitado; o parser valida formato/limites e recusa alto dados malformados (não importa parcialmente).
   - **Marca visível:** `Kentron Music Hub` no rodapé da descrição/notas (e no `PRODID`), além do marcador invisível.
3. **Links de reunião (sem OAuth):** o evento ganha uma lista aditiva e opcional de links `http(s)` (`links_reuniao` no JSON/agenda, vazia por padrão). Na exportação, o primeiro vai em `URL` e em `CONFERENCE;VALUE=URI;FEATURE=VIDEO` (RFC 7986) e os demais no texto da descrição; na importação, lê `CONFERENCE`, `URL` e `X-GOOGLE-CONFERENCE` quando presentes. A tela do evento mostra os links e abre no app nativo/browser (`url_launcher`). O app **não gera** Meet/Zoom/Teams nem chama API/OAuth; o usuário cola o link que criou no serviço escolhido.
4. **Calendário do aparelho:** ação explícita "Adicionar ao calendário do aparelho" grava o evento no calendário nativo (Android `CalendarContract` com `READ_CALENDAR`/`WRITE_CALENDAR`; iOS EventKit com `NSCalendarsUsageDescription`), com título, data/hora + fim efetivo, descrição/notas com a marca e os links. A permissão é pedida no momento da ação; recusa/falha mostra erro e mantém a exportação `.ics` disponível. O app guarda localmente o vínculo evento ↔ id do calendário para atualização/remoção explícitas e evitar duplicata; não há sync em segundo plano. Sem OAuth e sem APIs Google/Apple/Microsoft/Zoom.
5. **Leitura de `.ics` ("abrir no Kentron"):** o app se registra como handler de `.ics` no Android (intent filter `text/calendar`) e iOS (tipo de documento). Ao abrir, verifica o marcador; sem marcador/versão desconhecida recusa dizendo o motivo; com marcador, mostra prévia e adiciona o evento à agenda Kentron (conflito por id/`UID` pergunta, não sobrescreve), reconcilia os metadados de contatos/formações da ADR-0067 sem apagar locais. O parser lê um `VEVENT` por arquivo (formato que o Kentron gera), com `DTSTART`/`DTEND`/dia inteiro, `SUMMARY`, `DESCRIPTION`, `URL`/`CONFERENCE`, `CATEGORIES`, `UID`; recorrência (`RRULE`) e `.ics` de terceiros não são suportados nesta entrega (recusa explícita).
6. **Distribuição manual:** a distribuição é sempre pela folha de compartilhamento do sistema (`share_plus`) com o `.ics` ou o `.zip`; o usuário escolhe e-mail, WhatsApp, grupo/chat etc. e envia. Sem servidor, sem envio automático pelo app, sem OAuth, sem RSVP/roster vivo e sem atualização automática — cada arquivo é uma **foto** do estado; reenviar é o meio de atualizar (como já registrado no insight de banda/convites). "Grupos do Kentron" (formações) escolhem quem está na agenda e quais contatos entram no bloco, não são destino de mensagem.

## Extensibilidade futura (OAuth Google/Apple/Microsoft)

A ausência de OAuth agora é decisão de escopo e não fecha a porta a Google/Apple/Microsoft no futuro. O `.ics` Kentron, o marcador, os campos de hora/corte, `links_reuniao`, o footprint e a marca foram desenhados neutros de provedor: um adaptador OAuth futuro (Google Calendar/Meet, Apple Calendar, Microsoft Graph/Outlook/Teams) pode ler/escrever o mesmo evento e convidar contatos por APIs externas mantendo o modelo local e o `.ics` como fonte/interoperabilidade; o compartilhamento manual continua funcionando sem conta. Nada na estrada exige migrar dados quando o provedor for adotado.

## Alternativas rejeitadas

- **Só `PRODID`/`UID@kentron` como identificador:** outros apps reescrevem/descartam `PRODID` e `UID`; uma propriedade `X-` explícita e versionada é o marcador inequívoco e continua ignorada pelos demais (compatibilidade).
- **Importar qualquer `.ics` de terceiro:** o dono decidiu "só esse identificador adiciona agenda no App"; o leitor geral fica fora, com recusa explícita.
- **OAuth Google/People/Calendar/Meet:** descartado pelo dono ("Sem OAuth"); exigiria conta, internet, verificação do Google e contradiz o local-first/privacidade.
- **Sincronização automática/enviar para todos os e-mails/chats:** exige SMTP/API/WhatsApp Business/servidor; fora do local-first. A folha do sistema resolve o envio manual.
- **Carregar cifras/áudio no `.ics`:** iCalendar não é contêiner de arquivos; o pacote `.zip` já leva as cifras; o `.ics` só identifica (footprint/hashes).
- **Criar sha1 novo:** o núcleo já usa `sha256` para revisão/cifra e áudio; reaproveitar evita segundo identificador.
- **Metadados em propriedades `X-` em vez da descrição:** o dono pediu o campo descrição; além disso calendários podem descartar `X-` ao reexportar. O custo é a visibilidade — mitigado por opt-in/aviso e limite de tamanho.
- **Calendário compartilhado da banda/roster vivo:** exige Google Calendar API/servidor; descartado nesta entrega.

## Consequências

- **Ganhos:** o `.ics` continua abrindo em qualquer calendário; o Kentron só importa o que é seu; hora/corte, links de reunião e marca visível funcionam offline; evento no calendário do usuário sem conta; músicas/cifras/contatos são identificados pelo hash que já existe.
- **Custos/riscos:** a descrição fica mais longa e **visível** (telefones/e-mails de contatos só com opt-in, mas sempre legíveis no arquivo); `X-` pode ser perdido se o arquivo passar por outro calendário que reexporte (o `.ics` original ou o `.zip` preservam); o marcador é falsificável (é formato, não autenticação — a importação é segura por validação/limites/perguntas); novas permissões e textos de privacidade no Android/iOS; parser `.ics` é superfície de entrada não confiável (testes negativos, limites, sem rede/FS); `.ics` não transfere cifras (o `.zip` continua necessário quando o destinatário não tem a obra); sem envio automático/RSVP.
- **Pressuposto declarado:** o `.ics` é compartilhado manualmente e o destinatário usa um app de calendário ou o Kentron; o calendário nativo pode alterar/descartar campos ao copiar; o arquivo é uma foto, não sync vivo.

## Validação exigida (ao implementar)

- Rust: marcador presente/ausente/versão desconhecida (aceita só o marcado); `.ics` com e sem hora e com corte; `DESCRIPTION` com bloco delimitado (round-trip, sha256 de cifra/áudio, tags, conflito/falta); nenhuma chave/credencial no `.ics`; contatos só quando opt-in; links `URL`/`CONFERENCE`/`X-GOOGLE-CONFERENCE` (Google Meet/Apple/Microsoft/Zoom); parser de `.ics` com limites, dados malformados, descrição gigante, tags/escape RFC 5545 e recusa de RRULE; `UID`/conflito não sobrescreve.
- Flutter: botão "Adicionar ao calendário" grava no calendário nativo (dublê + teste real em Android/iOS), permissão negada/falha explícita; "abrir no Kentron" com `.ics` marcado e não marcado; tela do evento mostra links e abre; fluxo de share sheet continua manual; ARBs pt/en/es; privacidade/Info.plist/AndroidManifest.
- Gates e auditoria: `flutter analyze`/`flutter test`/`cargo test --workspace`, `check_arb`/`verificar_l10n`, `verificar_refs`, auditoria de segurança (exportação/entrada `.ics` e permissões) em `docs/audit/`.

## Referências

- [ADR-0034 — Backup e restauração e agenda no calendário do aparelho](0034-backup-restauracao-e-agenda-no-calendario.md)
- [ADR-0066 — Agenda com hora, duração padrão e corte automático](0066-agenda-com-hora-duracao-padrao-e-corte-automatico.md)
- [ADR-0067 — Identidade local: pessoas, dispositivos, formações e administração](0067-identidade-local-pessoas-dispositivos-formacoes-e-administracao.md)
- [E-012 — Banda: membros, funções, liderança e compartilhamento de agenda](../epics/E-012-banda-membros-funcoes-lideranca-e-compartilhamento.md)
- Insights: [compartilhar a agenda e a tabela](../insights/2026-12-10-compartilhar-agenda-e-tabela.md), [banda a partir de contatos e convites](../insights/2026-12-10-banda-contatos-e-convites.md)
- Código: `crates/kentron_ffi/src/{agenda_ics,agenda_pacote,bridge}.rs`, `apps/kentron_app/lib/src/stage/{agenda_page,agenda_ics_export,agenda_pacote_arquivo}.dart`.
