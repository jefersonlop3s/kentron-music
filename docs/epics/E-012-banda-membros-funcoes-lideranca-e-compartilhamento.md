# E-012 · Banda: membros, funções, liderança e compartilhamento de agenda

**Aberto em 2026-12-19** pela triagem do PENDING aprovada pelo dono. Responsável: dono (regras de função/liderança e escopo de release) + sessão de engenharia. Repositórios: `app-music` (`crates/kentron_ffi`, `apps/kentron_app`, `crates/band_link`).

## Resultado e escopo

**Problema:** o app conhece obra e evento, não gente; a [ADR-0038](../adr/0038-funcao-do-musico-perfil-evento-e-lider.md) foi aceita com **nove pontos em aberto** e a liderança plural sobe antes das telas de pareamento. O compartilhamento de agenda (pacote de um evento + tabela agenda × cifra × playlist) e o modelo local de membros/escala ainda não existem, e o portão multi-usuário da release ([PENDING](../PENDING.md), item de governança) segue pendente.

**Resultado observável:** modelo local de membros/funções/escala funcionando offline; pacote de agenda que importa evento e obras faltantes sem sobrescrever; liderança plural e perfil do músico integrados à sessão pareada da E-006 quando a rede existir.

**Inclusões:** modelo `Membro`/`Atribuição`/papéis (vários papéis por membro e vários membros por papel), agenda v3, escala por evento e por música com substituto; tabela agenda × cifra × playlist e pacote `.zip` do evento (gerar/importar com conflito que pergunta); função do músico em três níveis, liderança plural e matriz de autoridade (ADR-0038); perfil do músico.
**Exclusões:** conta/homeserver Matrix e chat (R2+, ADR-0022); "enviar à banda" (ADR-0039, fatia da E-006); trocar o transporte/pareamento (E-006); definir regras de função sem resposta do dono.

## Origem e decisões

Triagem de 2026-12-19: itens 46, 48 e 49 da lista do [PENDING](../PENDING.md); o gate de escopo multi-usuário (item 42) fica no ROADMAP como decisão do dono. Decisões existentes: [ADR-0038](../adr/0038-funcao-do-musico-perfil-evento-e-lider.md) (aceita com nove pontos em aberto e folha de decisão), [ADR-0037](../adr/0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md) e sua emenda 2 (P3/P8 antes das telas), [ADR-0039](../adr/0039-enviar-a-cifra-a-banda.md), [ADR-0040](../adr/0040-versionamento-de-cifras-por-revisao.md), [ADR-0043](../adr/0043-historico-de-revisoes-do-evento.md).

## Fases e dependências

| Fase | Entrega | Dependência | Estado |
|---|---|---|---|
| **B0 · Decisões do dono** | respostas aos nove pontos da ADR-0038 (incluindo quem nomeia líderes, conflito entre líderes e perfil do músico) | decisão do dono | aberto (gate) |
| **B1 · Modelo local e escala offline** | `Membro` (nome, papéis, principal, usuário opcional), `Atribuição` (evento, música opcional, membro, papel); agenda v3 com leitura compatível; escala na tela, substituto e visão "neste culto você toca…" | B0 para regras; pode começar pelo modelo local | aberto |
| **B2 · Compartilhar agenda** | `agenda_pacote` (gerar `.zip` do evento com manifesto); importar adiciona evento + obras faltantes com conflito que pergunta; tabela agenda × cifra × playlist | B1; ADR-0043 | aberto |
| **B3 · Função, liderança plural e rede** | função em três níveis; vários líderes por área/grupo/evento; matriz de autoridade na tela; integração ao pareamento/sessão cifrada | B0–B1; E-006 (transporte, aprovação, telas) | aberto |

## Aceites

- **(a)** Modelo de membros/escala offline com testes de vários papéis, substituto, agenda v3 lendo v1/v2 e filtro "neste culto você toca…".
- **(b)** Pacote de agenda gerado/importado sem sobrescrever: conflito pergunta; obras faltantes entram; tabela agenda × cifra × playlist reflete o evento.
- **(c)** Regras da ADR-0038 cobertas por testes negativos (quem pode o quê, conflito entre líderes, líder que não vira instrumento); liderança plural só entra com o transporte da E-006 pareado.
- **(d)** Gates verdes e documentação de decisões do dono atualizada; nenhum papel presumido.

## Encerramento

Fecha quando B0–B3 estiverem entregues ou explicitamente adiados pelo dono; registros em [CONCLUSION](../CONCLUSION.md) e CHANGELOG.
