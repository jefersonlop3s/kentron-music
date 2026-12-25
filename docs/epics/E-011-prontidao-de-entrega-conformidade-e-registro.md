# E-011 · Prontidão de entrega: conformidade, l10n nativa e registro

**Aberto em 2026-12-19** pela triagem do PENDING aprovada pelo dono. Responsável: dono (termo, revisão nativa, conta/registro) + sessão de engenharia (gate/ferramentas). Repositórios: `app-music` (`tools/`, `docs/`, `packages/core_l10n`, `apps/kentron_app`) e o que for de loja/contas do dono.

## Resultado e escopo

**Problema:** para o alpha chegar a testadores e depois às lojas, faltam peças curtas e gates humanos: o inventário de segurança não cobre `revisoes.rs`/`acervo.rs`; há chaves novas sem revisão nativa (pt/en/es); o termo de aceite do usuário não existe; e o registro final de verificação de desenvolvedor do Android segue pendente. O que é específico da banda/lojas continua na [E-006](E-006-palco-conectado.md) F5.15.

**Resultado observável:** *(gate de segurança derivado do `rust_input` com prova negativa: entregue em 2026-12-20)*; revisão das chaves novas em pt-BR/en-US/es-419 registrada como **aceite assistido do responsável** (2026-12-25; não é revisão nativa); termo de aceite v1.0 com decisões do responsável aplicadas e pendente do aceite formal/registro no app; registro Android concluído (2026-12-24).

**Inclusões:** GAP do inventário de auditoria (código); revisão nativa das chaves e da ficha de 2026-12-19; termo de aceite do usuário; registro final na verificação de desenvolvedor do Android.
**Exclusões:** parecer jurídico por agente; declarar revisão nativa sem revisor; duplicar F5.15 (lojas/dossiê da banda) ou o relatório de auditoria de cada entrega.

## Origem e decisões

Triagem de 2026-12-19: itens 94, 95 e 130 e o item novo **N** (GAP de código do inventário de auditoria, achado em 2026-12-19 ao registrar `anotacao.rs`) da lista do [PENDING](../PENDING.md). Referências: runbook de [revisão nativa](../runbooks/2026-12-13-revisao-nativa-l10n.md), [ficha de revisão nativa do compasso](../runbooks/2026-12-19-ficha-revisao-nativa-compasso.md), [dossiê das lojas](../runbooks/2026-12-15-dossie-das-lojas-da-banda.md), [ADR-0021](../adr/0021-estagios-de-entrega-build-alpha-release.md) (estágios alpha × V1 produtiva). O termo é do dono e a revisão nativa é de falante/revisor humano.

## Fases e dependências

| Fase | Entrega | Dependência | Estado |
|---|---|---|---|
| **C1 · GAP do inventário de auditoria** | derivar `PONTES` do `rust_input` (não lista à mão), provar no sentido negativo (módulo novo no yaml fora do inventário reprova) e ler `revisoes.rs`/`acervo.rs` por caminho sem `id_de_arquivo` | GAP de Código; sem ADR | **fechado em 2026-12-20** — `PONTES` vem do `rust_input` (3 → 5 arquivos), com prova nos dois sentidos no `--autoteste`; `revisoes.rs` tem o guard nas 7 funções (teste + 3 mutações) e a leitura de `acervo.rs` achou e corrigiu o laço de link simbólico na varredura ([CONCLUSION](../CONCLUSION.md)) |
| **C2 · Revisão nativa l10n** | revisão das chaves novas (`revisao*`, compasso, prévia, etc.) por falante/revisor nos três idiomas; ficha datada | pessoas do dono; não inventar revisor | **fechado em 2026-12-25 por aceite assistido** — decisão do responsável: 610 chaves novas desde `3249ec4` lidas em pt-BR/en-US/es-419; **43 correções em es + 2 em pt, 0 em en**; runbook [`2026-12-25-revisao-assistida-l10n.md`](../runbooks/2026-12-25-revisao-assistida-l10n.md); **não é revisão nativa**, en-US/es-419 seguem sem falante nativo declarado |
| **C3 · Termo de aceite** | termo cobrindo o que o usuário declara ao acionar a transcrição, escopo privado do grupo, o que o app não licencia/promete, trilha do ato e canal de titular | decisão e texto do dono (+ revisão jurídica se ele quiser) | **texto v1.0 pronto em 2026-12-25** — responsável **pessoa física** (Jeferson Lopes), **sem advogado contratado** (decisão registrada); lacunas preenchidas e texto alinhado ao local-first; **falta** o aceite formal da v1.0 pelo responsável e o registro do aceite no app (E-008 F3) |
| **C4 · Registro Android** | registro final na verificação de desenvolvedor do Android | conta/credencial do dono | **fechado em 2026-12-24** — confirmado pelo dono (Google Play / registro já realizados) |

## Aceites

- **(a)** Gate de segurança descoberto do `rust_input`, com mutação de módulo novo reprovando e nenhum caminho sem `id_de_arquivo` nos módulos cobertos. **Atendido em 2026-12-20.**
- **(b)** Revisão das chaves novas registrada com revisor/data/idioma; nenhuma chave declarada revisada sem evidência. **Atendido por decisão do responsável em 2026-12-25 como aceite assistido** (não nativo; runbook datado e assinado); o critério de "falante nativo" não é satisfeito e isso fica declarado.
- **(c)** Termo aprovado pelo responsável; registro Android concluído e comprovado (registro confirmado pelo dono em 2026-12-24; **termo v1.0 em 2026-12-25 aguardando aceite formal e registro no app**).
- **(d)** `ci-local.sh`/gates verdes; `documentation.py check` e `verificar_refs.py` limpos.

## Encerramento

Fecha por fase; registros em [CONCLUSION](../CONCLUSION.md) e CHANGELOG. O que for decisão externa entra como gatilho registrado até o desfecho do dono.

- **2026-12-25 · C2 fechado (aceite assistido).** O responsável escolheu o caminho assistido em vez de indicar falantes nativos. As 610 chaves novas foram revisadas em pt-BR/en-US/es-419; 43 chaves em es e 2 em pt foram corrigidas, 0 em en; testes/gates verdes (ver runbook). O registro não alega revisão nativa.
- **2026-12-25 · C3 — texto v1.0 preparado.** O responsável respondeu que **não é pessoa jurídica** e **não contratou advogados**. `docs/legal/termo-de-uso.md` passou a v1.0 com Jeferson Lopes (pessoa física), as cinco lacunas preenchidas (retenção local, canal kentronapp@proton.me, processamento local, foro do domicílio do responsável) e cláusulas de conta/servidor alinhadas ao produto local-first; `docs/legal/README.md` registra a decisão. **Em aberto:** aceite formal do texto pelo responsável e registro do aceite no app (E-008 F3), além da publicação do termo quando o aceite for implementado.
