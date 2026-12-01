# ADR-0020 · Design das telas: as seis telas do app e o onboarding

- **Status:** **substituído pela [ADR-0023](0023-inventario-de-telas-e-navegacao.md) (2026-12-01)** — nunca chegou a ser aceito; o inventário maior do brief o absorveu. O que segue vivo desta decisão (onboarding, estados vazio/carregando/erro/sucesso, camada de design) passou para a ADR-0023 e a [E-004](../epics/E-004-previa-navegavel-das-telas.md).
- **Decisão do dono:** *"Vamos desenhar isso, ADR própria, épico próprio"* — o desenho das telas vira decisão própria, com épico próprio (E-003).

## Contexto

O `DESIGN.md` (raiz) fixa **tokens** — cor, tipografia, componentes e princípios —, mas **não** fixa telas nem fluxos. O app, porém, já tem **seis telas** em `apps/kentron_app/lib/src/stage/`:

| Tela | O que faz hoje |
|---|---|
| `HomeScreen` | cifra de exemplo; prova a ponte Rust ↔ Flutter |
| `library_page` | lista, adiciona e abre cifras da biblioteca local |
| `song_reader_page` | lê a cifra, transpor, projeta; é o centro do uso |
| `agenda_page` | lista eventos da agenda |
| `agenda_editor_page` | cria e edita evento |
| `projection_page` | projeção em segunda tela por URL |
| `uso_page` | relatório de uso do motor |

A ADR-0009 ainda diz *"o app tem uma tela (`HomeScreen`)"* — está **velha**. O onboarding de 3 telas (importar · criar agenda · declarar licença) está **aprovado e não implementado**; o importador do export (313 músicas) também. As strings de interface estão **hardcoded** fora dos ARBs. Sem uma decisão de telas, o onboarding, o importador e a l10n viram adivinhação.

## Decisão

1. **A fonte visual continua sendo o `DESIGN.md`** (tokens, paleta, tipografia, componentes). Esta ADR acrescenta a **camada de telas**: inventário, fluxos, estados e navegação.

2. **Inventário e fluxos:**
   - **Primeira execução:** onboarding de 3 telas — importar o repertório, criar a agenda, declarar a licença do conteúdo. Quem já tem repertório não digita cifra.
   - **Biblioteca:** lista, importa, abre; o vazio mostra o onboarding, não uma tela morta.
   - **Leitor:** cifra, transposição, compasso, seções; o botão de projetar.
   - **Agenda:** lista, cria, edita, abre o evento; o evento leva ao leitor.
   - **Projeção:** segunda tela por URL, modo palco.
   - **Uso:** relatório do motor, com o que foi medido e o que ficou de fora.

3. **Estados obrigatórios por tela:** vazio, carregando, erro e sucesso. O erro tem diagnóstico (não um "algo deu errado"); o vazio tem a ação seguinte (importar, criar, abrir).

4. **Navegação:** uma barra inferior com **Biblioteca · Agenda · Uso**; o leitor e a projeção abrem por cima (rota), com retorno explícito. O onboarding não tem barra: é um fluxo fechado.

5. **Modo Estúdio × Modo Palco:** o leitor e a projeção seguem o `DESIGN.md` (alto contraste, alvos de toque ≥ 48 px, tipografia mono para cifra); a biblioteca e a agenda usam o modo estúdio.

6. **Acessibilidade e l10n:** contraste e alvos do `DESIGN.md`; nenhuma string de interface fora do ARB; os três idiomas (pt-BR, en-US, es-419) com paridade.

7. **Implementação pelo épico E-003**, com as fases: inventário e fluxos → camada de design no Flutter → onboarding → estados → l10n → revisão.

## Consequências

- **Ganho:** o onboarding e o importador deixam de ser adivinhação; as seis telas ganham uma decisão única; a l10n e a acessibilidade passam a ter onde morar.
- **Custo:** o desenho cobre **seis telas + onboarding**, não três; a revisão do dono é necessária antes de implementar.
- **Risco assumido:** o desenho pode mudar depois do ensaio do alpha (R1-C); a ADR é revisável, mas o épico E-003 é o lugar da mudança.
- **Dívida:** as strings hardcoded e a ausência de estados vazio/erro são dívida visível; o E-003 as fecha.

## Referências

- [DESIGN.md](../../DESIGN.md) — tokens, paleta, tipografia e componentes.
- [ADR-0009](0009-portao-inicial-da-r1-alpha-antes-do-piloto.md) — R1-C, ensaio assistido.
- [ADR-0012](0012-letra-fonte-alinhamento-e-limites.md) — letra, licença e procedência.
- [ADR-0018](0018-presenca-web-do-produto.md) — presença web (frente separada).
- [E-003](../epics/E-003-design-das-telas.md) — épico de implementação.
