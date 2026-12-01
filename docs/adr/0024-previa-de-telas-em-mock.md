# ADR-0024 · Prévia de telas em mock (execução do inventário antes da integração)

- **Status:** **aceito por instrução direta do dono** (2026-11-30, nesta sessão: *"Implemente, como mocks, TODAS as telas de como o App deverá ser… sem divergências contratuais"*). O aceite cobre a **prévia descartável**; a promoção das telas a produto continua dependendo da [ADR-0023](0023-inventario-de-telas-e-navegacao.md) e das frentes E-005/E-006.
- **Repositórios/contratos afetados:** `apps/kentron_app` (novo diretório `lib/src/preview/`, entrada `lib/main_preview.dart`, `assets/fonts/`, testes).
- **Relação:** executa o inventário da [ADR-0023](0023-inventario-de-telas-e-navegacao.md); consome o contrato visual do brief (pacote *Acoustic Precision* — tokens de cor e tipografia; fora do repositório).

## Contexto

O brief fixa **onze famílias de telas** (57 desenhos) e o dono pediu a implementação **imediata e integral** como mocks, para revisão do desenho — antes de qualquer integração real (ffi de áudio, mesh, FOH). As frentes reais (E-005/E-006) são grandes; sem uma prévia navegável, a revisão do desenho ficaria presa ao calendário delas, e o onboarding/importador (aprovados na ADR-0020) continuariam sem tela.

Três riscos precisam de regra escrita:

1. **Contaminação do produto por dado de mentira** — um mock que se mistura ao domínio vira dívida invisível (números falsos no relatório, nomes reais no bundle).
2. **Conteúdo de terceiro** — os desenhos do brief mostram **fragmentos de letras protegidas**; o repositório não pode carregar conteúdo de terceiro (ADR-0012, e a lição medida de 2026-11-27: duas letras de portal entraram no repo e foram removidas).
3. **l10n** — a ADR-0020 decidiu "nenhuma string de interface fora do ARB"; a prévia nasce em pt-BR e não pode mentir sobre isso.

## Decisão

1. **A prévia é um artefato isolado e rotulado**, não uma evolução do produto:
   - Vive em `apps/kentron_app/lib/src/preview/` (tema, modelos, dados de fixture, widgets e telas), com entrada própria `lib/main_preview.dart` (`flutter run -t lib/main_preview.dart`);
   - **não importa `src/rust/` nem `kentron_ffi`** — zero FFI, zero banco real, testes herméticos;
   - o app atual ganha **um caminho de acesso** (botão "Prévia de telas" na `HomeScreen`), sem alterar nenhum fluxo existente.

2. **Regra de fidelidade (o que a prévia deve e o que não pode):**
   - **Deve:** seguir os tokens do brief (cores, tipografia IBM Plex/JetBrains Mono empacotadas em `assets/fonts/` sob OFL, alvos ≥ 48 px, modos estúdio/palco) e cobrir **todas** as famílias de telas da ADR-0023, com estados navegáveis (o "índice de telas" da própria prévia mostra cada família e seus estados);
   - **não pode:** reproduzir **letra de terceiro** (todo texto cantado da prévia é linha de exemplo inventada, marcada como demonstração); declarar número do motor como se fosse medição (telemetria da prévia é **fixture rotulada de exemplo**); criar contrato novo de domínio (os DTOs da prévia são modelos de *apresentação*, sem tocar `crates/`).

3. **Dívida de l10n declarada:** as strings da prévia são **pt-BR, hardcoded e rotuladas** como dívida; a fase de l10n da [E-004](../epics/E-004-previa-navegavel-das-telas.md) (strings → ARB, paridade pt-BR/en-US/es-419, `check_arb` verde) é **portão para a tela virar produto** — nenhuma tela sai da prévia sem passar por ela.

4. **Critério de remoção (a prévia é descartável):** quando uma tela é ligada ao dado real (E-005/E-006), a tela da prévia **sai** no mesmo commit que a substitui (ou vira teste dourado da tela real, se útil). Enquanto o app tiver prévia, `main_preview.dart` e `lib/src/preview/` ficam identificados no `README` do diretório e no `PENDING`.

5. **Validação:** a prévia entra na bateria do app (`flutter analyze` limpo; `flutter test` com teste de fumaça que percorre a barra de 5 abas e o índice de telas) e **não** altera nenhum gate: `crates/`, ARBs e o restante do pipeline ficam como estão.

## Consequências

- **Ganho:** o desenho completo fica **navegável hoje**, no mesmo idioma visual do brief, sem tocar o domínio; a revisão do dono (ADR-0023) ganha instrumento; o onboarding/importador deixam de ser adivinhação; e as frentes de integração têm alvo visual para copiar.
- **Custo:** ~3 MB de fontes empacotadas (OFL) e um conjunto de telas que será descartado tela a tela; strings pt-BR fora do ARB **por decisão declarada**, com fase de pagamento definida (E-004).
- **Risco assumido:** a prévia "parecer" produto e desviar prioridade — mitigação: rotulagem na própria UI ("Prévia — dados de exemplo"), isolamento de diretório e critério de remoção.
- **Reversibilidade:** total — basta não construir a entrada `main_preview.dart`.

## Referências e evolução

- Brief: `brief - kentron/stitch_pending_project_brief/` (fora do repositório) — o `DESIGN.md` do pacote *Acoustic Precision* é o contrato de tokens.
- [ADR-0023](0023-inventario-de-telas-e-navegacao.md) — o inventário que a prévia executa.
- [E-004](../epics/E-004-previa-navegavel-das-telas.md) — dono da implementação e da dívida de l10n.
- [ADR-0012](0012-letra-fonte-alinhamento-e-limites.md) — letra de terceiro fica fora do repositório.
- [ADR-0020](0020-design-das-telas.md) — estados vazio/carregando/erro/sucesso, mantidos.
