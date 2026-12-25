# E-011 · Prontidão de entrega: conformidade, l10n nativa e registro

**Aberto em 2026-12-19** pela triagem do PENDING aprovada pelo dono. **Fechado em 2026-12-25** (C2 por aceite assistido; C3 dispensado pelo responsável; C1 e C4 já fechados). Responsável: dono (decisões de escopo e registro) + sessão de engenharia (gate/ferramentas). Repositórios: `app-music` (`tools/`, `docs/`, `packages/core_l10n`, `apps/kentron_app`) e o que for de loja/contas do dono.

## Resultado e escopo

**Problema:** para o alpha chegar a testadores e depois às lojas, faltam peças curtas e gates humanos: o inventário de segurança não cobre `revisoes.rs`/`acervo.rs`; há chaves novas sem revisão nativa (pt/en/es); o termo de aceite do usuário não existia; e o registro final de verificação de desenvolvedor do Android seguia pendente. O que é específico da banda/lojas continua na [E-006](E-006-palco-conectado.md) F5.15. **Decisão do responsável (2026-12-25): o termo de aceite foi dispensado** — sem termo ou cláusulas contratuais, apenas o e-mail de contato; a responsabilidade é inferida do dono do repositório e da publicação na loja.

**Resultado observável:** *(gate de segurança derivado do `rust_input` com prova negativa: entregue em 2026-12-20)*; revisão das chaves novas em pt-BR/en-US/es-419 registrada como **aceite assistido do responsável** (2026-12-25; não é revisão nativa); **C3 dispensado**: só o e-mail `kentronapp@proton.me` em [docs/legal/termo-de-uso.md](../legal/termo-de-uso.md), sem termo de uso; registro Android concluído (2026-12-24).

**Inclusões:** GAP do inventário de auditoria (código); revisão das chaves e da ficha de 2026-12-19; contato mínimo (e-mail) no lugar de termo de aceite (decisão de 2026-12-25); registro final na verificação de desenvolvedor do Android.
**Exclusões:** parecer jurídico por agente; declarar revisão nativa sem revisor; termo de uso ou cláusulas contratuais (dispensado); duplicar F5.15 (lojas/dossiê da banda) ou o relatório de auditoria de cada entrega.

## Origem e decisões

Triagem de 2026-12-19: itens 94, 95 e 130 e o item novo **N** (GAP de código do inventário de auditoria, achado em 2026-12-19 ao registrar `anotacao.rs`) da lista do [PENDING](../PENDING.md). Referências: runbook de [revisão nativa](../runbooks/2026-12-13-revisao-nativa-l10n.md), [ficha de revisão nativa do compasso](../runbooks/2026-12-19-ficha-revisao-nativa-compasso.md), [dossiê das lojas](../runbooks/2026-12-15-dossie-das-lojas-da-banda.md), [ADR-0021](../adr/0021-estagios-de-entrega-build-alpha-release.md) (estágios alpha × V1 produtiva). A revisão "nativa" virou **aceite assistido** (decisão do responsável em 2026-12-25; ver C2) e o **C3 foi dispensado** no mesmo dia (só e-mail de contato).

## Fases e dependências

| Fase | Entrega | Dependência | Estado |
|---|---|---|---|
| **C1 · GAP do inventário de auditoria** | derivar `PONTES` do `rust_input` (não lista à mão), provar no sentido negativo (módulo novo no yaml fora do inventário reprova) e ler `revisoes.rs`/`acervo.rs` por caminho sem `id_de_arquivo` | GAP de Código; sem ADR | **fechado em 2026-12-20** — `PONTES` vem do `rust_input` (3 → 5 arquivos), com prova nos dois sentidos no `--autoteste`; `revisoes.rs` tem o guard nas 7 funções (teste + 3 mutações) e a leitura de `acervo.rs` achou e corrigiu o laço de link simbólico na varredura ([CONCLUSION](../CONCLUSION.md)) |
| **C2 · Revisão nativa l10n** | revisão das chaves novas (`revisao*`, compasso, prévia, etc.) por falante/revisor nos três idiomas; ficha datada | pessoas do dono; não inventar revisor | **fechado em 2026-12-25 por aceite assistido** — decisão do responsável: 610 chaves novas desde `3249ec4` lidas em pt-BR/en-US/es-419; **43 correções em es + 2 em pt, 0 em en**; runbook [`2026-12-25-revisao-assistida-l10n.md`](../runbooks/2026-12-25-revisao-assistida-l10n.md); **não é revisão nativa**, en-US/es-419 seguem sem falante nativo declarado |
| **C3 · Termo de aceite** | *(dispensado)* — apenas e-mail de contato | decisão do responsável | **dispensado em 2026-12-25** — sem termo ou cláusulas; `docs/legal/termo-de-uso.md` mantém só o contato (`kentronapp@proton.me`) e o caminho histórico; responsabilidade inferida do dono do repositório e da publicação na loja |
| **C4 · Registro Android** | registro final na verificação de desenvolvedor do Android | conta/credencial do dono | **fechado em 2026-12-24** — confirmado pelo dono (Google Play / registro já realizados) |

## Aceites

- **(a)** Gate de segurança descoberto do `rust_input`, com mutação de módulo novo reprovando e nenhum caminho sem `id_de_arquivo` nos módulos cobertos. **Atendido em 2026-12-20.**
- **(b)** Revisão das chaves novas registrada com revisor/data/idioma; nenhuma chave declarada revisada sem evidência. **Atendido por decisão do responsável em 2026-12-25 como aceite assistido** (não nativo; runbook datado e assinado); o critério de "falante nativo" não é satisfeito e isso fica declarado.
- **(c)** C3 dispensado pelo responsável em 2026-12-25 (só e-mail de contato; sem termo); registro Android concluído e comprovado (confirmado pelo dono em 2026-12-24).
- **(d)** `ci-local.sh`/gates verdes; `documentation.py check` e `verificar_refs.py` limpos.

## Encerramento

Fecha por fase; registros em [CONCLUSION](../CONCLUSION.md) e CHANGELOG. O que for decisão externa entra como gatilho registrado até o desfecho do dono.

- **2026-12-25 · C2 fechado (aceite assistido).** O responsável escolheu o caminho assistido em vez de indicar falantes nativos. As 610 chaves novas foram revisadas em pt-BR/en-US/es-419; 43 chaves em es e 2 em pt foram corrigidas, 0 em en; testes/gates verdes (ver runbook). O registro não alega revisão nativa.
- **2026-12-25 · C3 dispensado.** O responsável informou que **não é pessoa jurídica** e **não contratou advogados**, e decidiu que o registro jurídico não é necessário: *"Melhor constar apenas o email para contato.. a responsabilidade já é inferida por meio do dono do repositório e publicação na loja"*. O texto v1.0 foi retirado; `docs/legal/termo-de-uso.md` virou página de contato (só `kentronapp@proton.me`, com o caminho mantido por compatibilidade) e `docs/legal/README.md` registra a decisão. **Consequência:** não há aceite de termo a registrar no app (E-008 F3 perde essa dependência) nem cláusulas de declaração do usuário. O épico fecha com C1/C4 em 2026-12-20/24, C2 por aceite assistido e C3 dispensado.
