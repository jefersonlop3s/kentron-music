# E-012 · Banda: membros, funções, liderança e compartilhamento de agenda

**Aberto em 2026-12-19** pela triagem do PENDING aprovada pelo dono. Responsável: dono (regras de função/liderança e escopo de release) + sessão de engenharia. Repositórios: `app-music` (`crates/kentron_ffi`, `apps/kentron_app`, `crates/band_link`).

## Resultado e escopo

**Problema:** o app conhece obra e evento, não gente; a [ADR-0038](../adr/0038-funcao-do-musico-perfil-evento-e-lider.md) foi aceita com nove pontos em aberto (**respondidos pelo dono em 2026-12-27**, emenda 2) e a liderança plural sobe antes das telas de pareamento. O compartilhamento de agenda (pacote de um evento + tabela agenda × cifra × playlist) e o modelo local de membros/escala ainda não existem, e o portão multi-usuário da release ([PENDING](../PENDING.md), item de governança) segue pendente.

**Resultado observável:** modelo local de membros/funções/escala funcionando offline; pacote de agenda que importa evento e obras faltantes sem sobrescrever; liderança plural e perfil do músico integrados à sessão pareada da E-006 quando a rede existir.

**Inclusões:** modelo `Membro`/`Atribuição`/papéis (vários papéis por membro e vários membros por papel), agenda v3, escala por evento e por música com substituto; tabela agenda × cifra × playlist e pacote `.zip` do evento (gerar/importar com conflito que pergunta); função do músico em três níveis, liderança plural e matriz de autoridade (ADR-0038); perfil do músico.
**Exclusões:** conta/homeserver Matrix e chat (R2+, ADR-0022); "enviar à banda" (ADR-0039, fatia da E-006); trocar o transporte/pareamento (E-006); definir regras de função sem resposta do dono.

## Origem e decisões

Triagem de 2026-12-19: itens 46, 48 e 49 da lista do [PENDING](../PENDING.md); o gate de escopo multi-usuário (item 42) fica no ROADMAP como decisão do dono. Decisões existentes: [ADR-0038](../adr/0038-funcao-do-musico-perfil-evento-e-lider.md) (aceita; os nove pontos respondidos em 2026-12-27, emenda 2), [ADR-0037](../adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) e sua emenda 2 (P3/P8 antes das telas), [ADR-0039](../adr/0039-enviar-a-cifra-a-banda.md), [ADR-0040](../adr/0040-versionamento-de-cifras-por-revisao.md), [ADR-0043](../adr/0043-historico-de-revisoes-do-evento.md). **Decisão aceita (pedido do dono, 2026-12-21):** [ADR-0063](../adr/0063-varias-bandas-por-musico.md) (**ACEITA** pelo dono em 2026-12-21: *"Faça o push, ADR aceita.. de prosseguimento"*) — várias bandas por músico (vínculo por banda, papéis por vínculo e cifras entre bandas por ação do músico). **Entregue em 2026-12-21:** `BandasNoApp`, «Minhas bandas e corais», tipo de grupo, cifras/caixa por grupo, envio a vários grupos e limites do coral (96/16/256/32); ver [CONCLUSION](../CONCLUSION.md).

**ADRs aceitas em 2026-12-23 (extensibilidade futura para OAuth Google/Apple/Microsoft registrada; implementação em aberto):** [ADR-0066](../adr/0066-agenda-com-hora-duracao-padrao-e-corte-automatico.md) — agenda com hora, duração padrão de 4 h para culto/ensaio e corte automático pelo próximo evento do mesmo dia; [ADR-0067](../adr/0067-identidade-local-pessoas-dispositivos-formacoes-e-administracao.md) — identidade local Pessoa × N dispositivos, contatos pelo picker, formações reutilizáveis e administração/âncora (E-006); [ADR-0068](../adr/0068-ics-kentron-calendario-e-compartilhamento-manual.md) — `.ics` com marcador Kentron, footprint (sha256 de músicas/cifras), metadados de contatos na descrição, calendário do aparelho e links de reunião, sem OAuth e com compartilhamento manual pela folha do sistema.

## Fases e dependências

| Fase | Entrega | Dependência | Estado |
|---|---|---|---|
| **B0 · Decisões do dono** | respostas aos nove pontos da ADR-0038 (incluindo quem nomeia líderes, conflito entre líderes e perfil do músico) | decisão do dono | **entregue em 2026-12-27** (ADR-0038, emenda 2); quatro leituras a confirmar antes da fatia que depender delas |
| **B1 · Modelo local e escala offline** | `Membro` (nome, papéis, principal, usuário opcional), `Atribuição` (evento, música opcional, membro, papel); agenda v3 com leitura compatível; escala na tela, substituto e visão "neste culto/ensaio/evento você toca… (conforme o tipo da agenda)" | B0 para regras; pode começar pelo modelo local | em parte (2026-12-21/22): escala por evento/música (`Participante` com vários papéis, `Execucao.atribuicoes`), substituto derivado, escala na tela e no pacote de agenda entregues; **visão "neste culto/ensaio/evento você toca… (conforme o tipo da agenda)" e filtro "só as músicas em que eu toco" entregues em 2026-12-22** (`EventoDaAgendaPage` + `papeisDaPessoaNoEvento`); `Membro` global (`principal`/`usuario`) e visão "neste culto/ensaio/evento você toca… (conforme o tipo da agenda)" já não dependem de B0. **Entram aqui (decisão de 2026-12-27):** tabela de funções em Ajustes › Pessoas, escolhida no cadastro do integrante; função principal como padrão do evento; recusa como ausência no evento; Palco pela função (só canta: letra; os outros: cifra completa) |
| **B2 · Compartilhar agenda** | `agenda_pacote` (gerar `.zip` do evento com manifesto); importar adiciona evento + obras faltantes com conflito que pergunta; tabela agenda × cifra × playlist; importação visível e instruída para quem recebe; excluir evento criado | B1; ADR-0043 | **entregue (2026-12-21; evoluído em 2026-12-24)** — ver [CONCLUSION](../CONCLUSION.md) e [CHANGELOG](../../CHANGELOG.md) |
| **B3 · Função, liderança plural e rede** | função em três níveis; vários líderes por área/grupo/evento; matriz de autoridade na tela; conflito mostrado, valendo o líder do evento; perfil compartilhado com a banda; convite por líder de louvor ou do evento; convidado que sai sozinho no fim do evento, com agradecimento; integração ao pareamento/sessão cifrada | B0–B1; E-006 (transporte, aprovação, telas) | aberto |

## Aceites

- **(a)** Modelo de membros/escala offline com testes de vários papéis, substituto, agenda v3 lendo v1/v2 e filtro "neste culto/ensaio/evento você toca… (conforme o tipo da agenda)".
- **(b)** Pacote de agenda gerado/importado sem sobrescrever: conflito pergunta; obras faltantes entram; tabela agenda × cifra × playlist reflete o evento.
- **(c)** Regras da ADR-0038 cobertas por testes negativos (quem pode o quê, conflito entre líderes, líder que não vira instrumento); liderança plural só entra com o transporte da E-006 pareado.
- **(d)** Convidado sai da banda no fim do evento, sem cortar a música em curso e sem afetar os outros membros; quem não abriu o Palco não é afirmado como faltoso.
- **(e)** Gates verdes e documentação de decisões do dono atualizada; nenhum papel presumido.

## Entregas

- **2026-12-21 · B2 — Compartilhar agenda (entregue):** `crates/kentron_ffi/src/agenda_pacote.rs` (`criar`/`conferir`/`aplicar`/`tabela`), ponte (`agenda_pacote_criar/conferir/importar`, `tabela_da_agenda`), `EventoDaAgendaPage` (tabela `# | música | tom | cifra | áudio | ouvir`, botão **Ouvir**, **Compartilhar agenda**), `ImportarAgendaPage` (prévia, conflitos de evento/obra em switches, aplicar) e **Importar agenda** na Agenda. O pacote leva um evento (ordem, versões, tons, escala/participantes) e as cifras em bundle de texto sem gravação/áudio/stems; manifesto próprio `agenda.json` (distinto do Backup); conflito pergunta (manter local × receber); obra faltante entra; gravação local válida é preservada. Provas: 11 testes Rust, 2 de integração real na ponte e 12 de tela; `flutter test` 1132 verdes (6 pulados), `cargo test -p kentron_ffi -p notation_bundle` 526 verdes (1 ignorado); auditoria `docs/audit/2026-12-21-agenda-pacote-e-tabela.pdf` (0 crítico/alto/médio/baixo; N-33/N-34 informativos; N-32 segue). **Fora:** OAuth Spotify/Deezer (só link, decisão de 2026-12-10).
- **2026-12-21 · B1 — escala offline (em parte):** o modelo local já tinha `Participante` (nome + vários papéis), `Execucao.atribuicoes` por música, substituto derivado (`resumoDoPapelNaMusica`) e escala na tela; o pacote de agenda agora leva escala e participantes. Faltam `Membro` global (`principal`, `usuario`), a visão "neste culto/ensaio/evento você toca… (conforme o tipo da agenda)" e o filtro "só as músicas em que eu toco", que dependem do perfil do músico (B0, ADR-0038).

## Entregas

- **2026-12-22 · B1 (parte local) — visão "neste culto/ensaio/evento você toca… (conforme o tipo da agenda)":** em `EventoDaAgendaPage`, o músico escolhe o próprio nome entre os participantes do evento e vê, música a música, os papéis que exerce — usando a escala própria da música quando existe, senão a escala do evento — e pode filtrar a tabela com **Só as músicas em que eu toco**. A regra é local (`papeisDaPessoaNoEvento` em `escala_da_agenda.dart`), sem perfil global nem liderança. Teste de tela (`evento_da_agenda_page_test`: papéis por música, "não escalado" e filtro). **Segue aberto:** `Membro` global (`principal`, `usuario`) e as regras de liderança (B0/B3, ADR-0038).

- **2026-12-24 · B2 (evolução) — importar agenda para quem recebe e excluir evento:** botão **Importar agenda** visível na agenda vazia (com a dica de importar `.zip`/`.ics`) e acima da lista com eventos; o `.zip` compartilhado leva `agendaShareImportHint` com o caminho (`Agenda › Importar agenda`). Nova ponte `remover_evento_agenda(base_dir, id)` apaga só `setlists/<id>.json` com `id_de_arquivo`/`SetlistId` e falha alto para id inválido ou evento ausente; `EventoDaAgendaPage` ganhou **Excluir evento** com confirmação e retorno à agenda recarregada; ARBs pt/en/es (+ pt_PT). Provas: Rust 2/2, Flutter 70/70 (agenda/evento/ponte), analyze/ARB verdes, integração macOS real e auditoria sem achados. Limites: abrir `.zip` direto pelo sistema não registrado (usar o botão); sem lixeira/desfazer; físico Android não rodou (aparelho desconectado).

- **2026-12-24 · Decisão para o alpha (ADR-0070):** para o líder presente, o dono indicou a **pessoa marcada como líder/administração na formação local** (resposta 6); o detalhamento dos nove pontos da ADR-0038 fica para a frente E-012 ("no momento apropriado").

- **2026-12-27 · B0 — Decisões do dono (entregue):** as respostas aos nove pontos estão na [ADR-0038](../adr/0038-funcao-do-musico-perfil-evento-e-lider.md), emenda 2, com a tabela de quem pode o quê. Mudaram a recomendação: no conflito vale o líder do evento; o vice nomeia com o ok do líder; líder de louvor e do evento convidam músicos. Pedidos novos: tabela de funções em Ajustes › Pessoas e convidado temporário. Só documentos; nenhum código.

## Encerramento

Fecha quando B0–B3 estiverem entregues ou explicitamente adiados pelo dono; registros em [CONCLUSION](../CONCLUSION.md) e CHANGELOG.
