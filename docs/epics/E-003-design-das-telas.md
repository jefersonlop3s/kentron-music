# E-003 · Design das telas: seis telas e o onboarding

**Aberto em 2026-11-29 por decisão do dono** — *"Vamos desenhar isso, ADR própria, épico próprio"*. A decisão está na [ADR-0020](../adr/0020-design-das-telas.md); este épico guarda o **trabalho de implementação**, as fases e os aceites.

**Encerrado na triagem de 2026-12-19:** absorvido pela [E-004](E-004-previa-navegavel-das-telas.md)/[ADR-0023](../adr/0023-inventario-de-telas-e-navegacao.md); o trabalho de telas seguiu na E-004 e o que dependia de E-006/R3 está nas filas da E-004/E-006. Sem trabalho aberto próprio.

## Objetivo

Dar ao app um **desenho de telas** coerente com o `DESIGN.md`: as seis telas existentes (`HomeScreen`, biblioteca, leitor, agenda, editor de agenda, projeção, uso), o **onboarding de 3 telas** (importar · criar agenda · declarar licença) e os **estados** vazio/carregando/erro/sucesso. Sem isto, o onboarding, o importador e a l10n continuam sendo adivinhação.

## Estado medido

- **Seis telas já existem** em `apps/kentron_app/lib/src/stage/`; a ADR-0009 ainda diz "uma tela" — está velha.
- **`DESIGN.md`** fixa tokens (Sovereign Emerald, Slate Ink, IBM Plex, Chord Card, touch targets ≥ 48 px), mas **não** fixa telas nem fluxos.
- **Onboarding de 3 telas** aprovado e **não implementado**; o **importador** do export (313 músicas) também.
- **Strings de interface hardcoded** fora dos ARBs; a l10n dos 3 idiomas está pendente.
- **Estados vazio/erro** não são sistemáticos; o leitor tem `erro_do_nucleo.dart`, mas a biblioteca e a agenda não têm um padrão único.

## Fases

1. **Inventário e fluxos** — mapa das seis telas, rotas, barra inferior e o onboarding; aprovar com o dono.
2. **Camada de design no Flutter** — tokens do `DESIGN.md` em `ThemeData`; componentes (Chord Card, cabeçalho, estados); sem reinventar o que o Material já dá.
3. **Onboarding** — 3 telas (importar, criar agenda, declarar licença); primeira execução; o vazio da biblioteca leva ao onboarding.
4. **Estados** — vazio, carregando, erro com diagnóstico e sucesso em cada tela; o erro nunca é "algo deu errado".
5. **l10n** — strings hardcoded → ARB; paridade nos 3 idiomas; `check_arb` verde.
6. **Revisão** — o dono revisa o desenho antes do ensaio do alpha (R1-C); o E-003 fecha com o desenho aprovado.

## Aceite

- **(a)** ADR-0020 aprovada pelo dono.
- **(b)** As seis telas + onboarding com rotas, estados e barra inferior definidos.
- **(c)** Tokens do `DESIGN.md` aplicados; sem cor/tipografia solta.
- **(d)** Strings de interface nos ARBs; `check_arb` verde; os 3 idiomas com paridade.
- **(e)** O vazio da biblioteca leva ao onboarding; o erro tem diagnóstico.

## Dependências

- **ADR-0020** (decisão de telas) — aprovada antes de implementar.
- **ADR-0012** (letra, licença e procedência) — o onboarding declara a licença do conteúdo.
- **Importador** — o onboarding depende do mapeamento do export do dono.
- **Alpha (R1-C)** — o ensaio valida o desenho; o E-003 fecha antes dele.

## Referências

- [ADR-0020](../adr/0020-design-das-telas.md) — decisão de design.
- [DESIGN.md](../../DESIGN.md) — tokens e princípios.
- [ADR-0012](../adr/0012-letra-fonte-alinhamento-e-limites.md) — licença e procedência.
- [ADR-0009](../adr/0009-portao-inicial-da-r1-alpha-antes-do-piloto.md) — R1-C.
