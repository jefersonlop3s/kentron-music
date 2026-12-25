# ADR-0066: Agenda com hora, duração padrão e corte automático

**Status**: **ACEITA** pelo dono em 2026-12-23 (chat: *"deixe isso claro nas ADRs e sigo com a aprovação"*). Proposta no mesmo dia a partir das respostas do dono no chat e no caderno de 2026-12-23. O aceite registra que a ausência de OAuth agora não fecha a porta a Google/Apple/Microsoft no futuro (ver "Extensibilidade futura").
**Data**: 2026-12-23
**Repositório(s) afetado(s)**: kentron-music (`crates/notation_bundle`, `crates/kentron_ffi`, `apps/kentron_app`)
**Épico**: [E-012 — Banda: membros, funções, liderança e compartilhamento de agenda](../epics/E-012-banda-membros-funcoes-lideranca-e-compartilhamento.md)
**Emenda**: [ADR-0034](0034-backup-restauracao-e-agenda-no-calendario.md), decisão 7 e alternativa rejeitada "`.ics` com hora"
**Relaciona-se com**: [ADR-0068](0068-ics-kentron-calendario-e-compartilhamento-manual.md) (formato `.ics` com hora e corte derivado)

## Contexto

A agenda do Kentron conhece o **dia**, não o horário. O evento tem só `data: Option<String>` (`AAAA-MM-DD`) em todas as camadas: `Setlist` (`crates/notation_bundle/src/bundle.rs`), `SetlistFile` (`bundle_store.rs`), `EventoAgenda`/`salvar_evento_agenda`/`repetir_ultimo_evento` (`crates/kentron_ffi/src/bridge.rs`), `EventoDoPacote`/manifesto (`agenda_pacote.rs`), o editor (`agenda_editor_page.dart`, campo Data com `showDatePicker`) e o `.ics` (`DTSTART;VALUE=DATE`, dia inteiro).

Não foi esquecimento: a [ADR-0034](0034-backup-restauracao-e-agenda-no-calendario.md) decidiu "dia inteiro, sem fuso — a agenda não tem hora" e rejeitou "`.ics` com hora" porque inventar um horário criaria compromisso no horário errado.

O dono mudou a premissa em 2026-12-23:

> "A agenda possui data, porém não possui hora, precisa os corrigir isto."

E detalhou o uso real da banda:

- culto e ensaio têm **fim 4 h após o início** quando a hora de encerramento não é indicada;
- se no mesmo dia há um ensaio às 17h e um culto às 18h, o ensaio **encerra às 18h** (corte automático pelo próximo evento);
- `evento` tem início e fim livres (sem duração padrão nem corte);
- o corte em si **não** deve depender de gravar um fim artificial no evento — foi a recomendação apresentada e confirmada pelo dono ("Corte automático", "Correto").

## Decisão

1. **Campos aditivos no evento:** `hora_inicio` e `hora_fim`, ambos opcionais, formato `HH:MM` (24 h, dois dígitos), **hora local de parede, sem fuso** (como a data). Sem `data` não há hora; `hora_fim` só existe com `hora_inicio`; `hora_fim` explícita precisa ser posterior a `hora_inicio` no mesmo dia. Os campos entram com `#[serde(default)]` em `Setlist`/`SetlistFile` (`schema_version` continua **3**, como `tipo` e `participantes`), em `EventoAgenda`, `EntradaAgenda`, `salvar_evento_agenda`, `repetir_ultimo_evento` (copia a hora do evento anterior quando o novo evento tem data), `EventoDoPacote`/manifesto do pacote `.zip` e no espelho Dart. Agenda antiga (sem os campos) lê como **sem hora**.
2. **Dia inteiro preservado:** evento sem `hora_inicio` continua dia inteiro (`None` = sem hora); não ganha 4 h, não é cortado e não corta outro. O `.ics` sem hora continua `DTSTART;VALUE=DATE:AAAAMMDD`.
3. **Regra do fim efetivo** (calculada na exibição/exportação, **não persistida**):
   - `tipo == "evento"`: fim livre = `hora_fim` declarada (ou sem fim); não recebe 4 h e **não é cortado**.
   - `tipo == "culto"`, `tipo == "ensaio"` ou `tipo` ausente/desconhecido: fim base = `hora_fim` declarada ou `hora_inicio + 4 h`.
   - **Corte pelo próximo evento:** entre os demais eventos da **mesma data** com `hora_inicio` posterior à deste e com hora declarada (de qualquer tipo), vale o menor início; `fim_efetivo = menor(fim_base, menor_inicio)`. O corte vale **mesmo que a hora_fim declarada seja maior** (17h–19h com culto às 18h encerra 18h). Eventos sem hora não participam.
   - O fim base de 4 h pode atravessar a meia-noite; nesse caso o `.ics` põe `DTEND` na data seguinte. Eventos do dia seguinte não cortam o anterior (o corte é só dentro da mesma data).
   - A tela mostra o fim efetivo e o motivo quando cortado (ex.: "termina às 18h — início do culto"); `.ics`, pacote `.zip` e calendário usam o fim efetivo.
4. **Validação fail-loud:** a ponte recusa `hora_inicio`/`hora_fim` em formato inválido, `hora_fim` sem início, `hora_fim <= hora_inicio`, ou hora sem data; a tela oferece campos opcionais de hora (seleção de horário) e não grava inválido. Evento sem hora continua válido.
5. **Propagação nas telas e formatos:** editor (hora de início/fim opcionais; "fim padrão/automático" visível), cartão e detalhe da agenda (`HH:MM–HH:MM` ou "dia inteiro"), Ensaio, Início, `agenda_pacote` (`.zip`), Backup (o JSON já entra inteiro) e `.ics` (ADR-0068): com hora, `DTSTART:AAAAMMDDTHHMMSS` local (floating, sem `TZID`) e `DTEND:AAAAMMDDTHHMMSS` com o fim efetivo; sem hora, `VALUE=DATE`. Intervalos inválidos/idem para a data continuam fora do `.ics` como hoje.
6. **Emenda à ADR-0034:** a decisão 7 passa a ler: sem hora, dia inteiro (`VALUE=DATE`); com hora, `DTSTART`/`DTEND` com hora local e fim efetivo. A alternativa rejeitada "`.ics` com hora" cai para "hora inventada/inferida sem o músico declarar" — o `.ics` só ganha hora quando o evento tem hora.

## Extensibilidade futura (OAuth Google/Apple/Microsoft)

A decisão desta ADR não fecha a porta a OAuth Google/Apple/Microsoft no futuro: ela apenas não é necessária agora. Hora e corte são dados e regras locais, neutros de provedor; um provedor externo que venha a ser adotado no momento certo (por exemplo, para calendário na nuvem) espelha os mesmos campos por uma borda de adaptador (ADR-0068), sem mudar o armazenamento local, o `.ics` nem o funcionamento offline.

## Alternativas rejeitadas

- **Gravar o fim ajustado no evento:** se o culto das 18h for removido/movido depois, o ensaio continuaria truncado em 18h sem motivo; derivar mantém o arquivo como o músico declarou.
- **Sempre 4 h sem corte:** ensaio 17h e culto 18h gerariam sobreposição e `.ics`/calendário com compromisso invadindo o outro.
- **Fim padrão de 4 h para `evento`:** o dono definiu evento com início e fim livres.
- **Fuso/TZID por evento:** a agenda usa o relógio local (como a data); hora de parede floating é o que o usuário vê e digita, sem conversão.
- **Validar/auto-corrigir hora inválida:** recusar alto em vez de trocar o horário por palpite.

## Consequências

- **Ganhos:** o músico vê e exporta o horário real; ensaios e cultos do mesmo dia se encaixam sem sobreposição; evento mantém a liberdade; agenda antiga não quebra.
- **Custos/riscos:** um app antigo que reabra e salve o evento **ignora e apaga** a hora (não houve bump de `schema_version`, seguindo o padrão aditivo de `participantes`); no alpha se declara que atualizou e regravou em versão antiga pode perder a hora. A interpretação é sempre de dia local: mudar de fuso não desloca o horário (comportamento intencional, como a data).
- **Limites:** o corte só considera o mesmo dia e eventos com hora; recorrência (RRULE) continua fora; `hora_fim` explícita não atravessa a meia-noite (só o padrão de 4 h pode).

## Validação exigida (ao implementar)

- Rust: persistência/leitura dos campos aditivos com e sem hora, recusa de hora inválida/`fim <= início`/hora sem data; cálculo do fim efetivo (culto 4 h; ensaio 17h cortado pelo culto 18h; fim declarado maior cortado; evento livre não cortado e cortando culto anterior; sem hora não corta; outro dia não corta; meia-noite); `repetir_ultimo_evento` copia hora; pacote `.zip` leva/confere/aplica hora; `.ics` com/de hora (`VALUE=DATE` × `DATE-TIME`, `DTEND` efetivo).
- Flutter: editor valida e grava hora; cartão/Ensaio/Início mostram; corte indicado na tela; testes negativos de validação; ARBs pt/en/es.
- `flutter analyze`, `flutter test`, `cargo test --workspace`, clippy/fmt, `check_arb`/`verificar_l10n`, `verificar_refs` e auditoria de segurança quando houver exportação alterada.

## Referências

- [ADR-0034 — Backup e restauração e agenda no calendário do aparelho](0034-backup-restauracao-e-agenda-no-calendario.md)
- [ADR-0068 — `.ics` Kentron, calendário do aparelho e compartilhamento manual](0068-ics-kentron-calendario-e-compartilhamento-manual.md)
- [E-012 — Banda: membros, funções, liderança e compartilhamento de agenda](../epics/E-012-banda-membros-funcoes-lideranca-e-compartilhamento.md)
- Código: `crates/notation_bundle/src/{bundle,bundle_store}.rs`, `crates/kentron_ffi/src/{bridge,agenda_ics,agenda_pacote}.rs`, `apps/kentron_app/lib/src/stage/{agenda_editor_page,agenda_page,home_page,ensaio_page}.dart`.
- [E-016 — Experiência de uso](../epics/E-016-experiencia-de-uso.md) — o motivo do corte de horário do §3 fica à vista. Vínculo de 2026-12-25; não muda esta decisão.
