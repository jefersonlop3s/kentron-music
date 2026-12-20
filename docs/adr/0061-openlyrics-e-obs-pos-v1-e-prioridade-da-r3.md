# ADR-0061: OpenLyrics e OBS em épico próprio depois da V1; R3 e dependentes replanejados

**Status**: **Aceita pelo dono** em 2026-12-19 — decisão no chat: *"Toda a parte de Olyrics + OBS precisaremos de um épico a parte esse épico entrará como pending. Não conseguiremos entregar isso na V2, logo, vamos despriorizar estes tópicos dos quais entram a parte após termos a v1. O que depende destes itens precisa ser replanejando para após, e isto vale para qualquer épico. Que criamos após E-006. Antes destes, priorizaremos o R3 e épicos relacionados a eles."*

**Data**: 2026-12-19
**Repositório(s) afetado(s)**: kentron-music
**Épico**: [E-013 · OpenLyrics, Holyrics/OpenLP e OBS — interoperabilidade pós-V1](../epics/E-013-openlyrics-holyrics-openlp-e-obs-pos-v1.md)
**Relaciona-se com**: [E-006](../epics/E-006-palco-conectado.md), [E-004](../epics/E-004-previa-navegavel-das-telas.md), [ADR-0002](0002-primeira-release-cifra-e-projecao.md), [ADR-0005](0005-escopo-da-r1.md), [ADR-0010](0010-piloto-automatizado-antes-do-uso-ao-vivo.md), [ADR-0015](0015-alvos-desktop-e-tela-de-palco-por-url.md), [ADR-0023](0023-inventario-de-telas-e-navegacao.md), [ADR-0060](0060-anotacao-pessoal-por-obra-no-estudo.md)

## Contexto

Depois da triagem do PENDING (2026-12-19), a fila de trabalho ainda espalhava a interoperabilidade com mídia/consumidores externos por vários lugares: o export OpenLyrics/OpenLP e a matriz de compatibilidade com Holyrics na R1-B, o contêiner de exportação e os túneis de mídia em E-006 (F1.3 e F4.3), a integração OBS (`obs-websocket`) na etapa R3.3 do ROADMAP e um resíduo de OBS no piloto automatizado da R1-D. Parte disso já foi entregue e provada (exportador OpenLyrics 0.9, JSON do Holyrics validado pelo dono, variante OpenLP, projeção por URL, Browser Source manual em `piloto-obs.sh`); o que resta está bloqueado por instalação/VM/medição, por decisão de escopo ou por produto ainda não existente.

O dono decidiu que **toda a parte de OpenLyrics + OBS não entra na V1 produtiva**: vira um épico próprio, fica **pending** (despriorizado) e só é planejado para **depois de termos a V1**. Antes dela, a prioridade é **R3 (Palco ao Vivo) e épicos relacionados**. O dono também fixou a regra de dependência: o que depender destes itens é replanejado para depois, e isso vale para qualquer épico criado após a E-006.

## Decisão

1. **Épico próprio e pending.** OpenLyrics/OpenLP/Holyrics (compatibilidade e exportação) e OBS (controle/integração, túneis de mídia, resíduo do piloto) passam para [E-013](../epics/E-013-openlyrics-holyrics-openlp-e-obs-pos-v1.md), **aberto como pending, depois da V1**, sem trabalho ativo e fora da fila da V1. O que já foi entregue e provado fica no histórico (R1-B/R1-D, ADR-0002/0005/0010/0015) — não é reaberto nem recontado como pendência da V1.
2. **Migrados de E-006 para E-013:** F1.3 (pacote de exportação com OpenLyrics/PDFs/`.ics`), F4.3 (túneis de mídia OpenLyrics/OpenLP/Holyrics/OBS) e a etapa R3.3 do ROADMAP (integração OBS via `obs-websocket`). O resíduo OBS do piloto da R1-D (transposição dentro do OBS) também vai para E-013 e deixa de ser pendência da R1-D.
3. **Dependentes replanejados para depois da V1:** tudo o que depende destes itens, inclusive em épicos criados após a E-006. Auditoria feita em 2026-12-19: a família **Projeção & FOH** da E-004 F8.2 (mock que depende dos túneis/OBS) passa a depender também da E-013 e fica para depois da V1; as três linhas vivas do PENDING que estavam em E-006 (matriz R1-B, contêiner zip de exportação e matriz de versões Holyrics) passam para E-013. **E-007–E-012** foram auditados e **não dependem** de OpenLyrics/OBS; permanecem como estão. A R1-B, a R1-D e o restante da E-006 não são reescritos no que já foi entregue.
4. **Prioridade declarada:** **R3 (Palco ao Vivo)** e as fases/épicos relacionados vêm **antes** da E-013 e de seus dependentes. Na E-006, ficam à frente F3 (Master Clock e cues) e F4.1/F4.2/F4.4 (projeção/telão, bilíngue e FOH) — sem antecipar F3/F4 para dentro do alpha da banda, cujo escopo segue como decidido em 2026-12-13/14.
5. **Sem nova frente de código agora:** a decisão é de escopo/sequência; a implementação de E-013 só começa quando o dono liberar depois da V1. A dívida de compatibilidade continua registrada como pending no PENDING, não desaparece.

## Consequências

**Ganhos**
- A fila da V1 deixa de carregar interoperabilidade de mídia externa e foco vai para R3 e o alpha/piloto; os épicos E-007–E-012 não perdem prioridade por dependência inexistente.
- Um único dono (E-013) para OpenLyrics/OpenLP/Holyrics/OBS, com escopo delimitado e sem misturar com o contrato da R3.
- Nenhum item é apagado: os três itens vivos do PENDING continuam abertos e rastreáveis sob E-013; o que já foi entregue permanece como histórico.

**Custos e riscos**
- A matriz de compatibilidade com Holyrics/OpenLP, o contêiner de exportação e o controle remoto do OBS ficam **sem data** até depois da V1; consumidores externos (equipe de multimídia) esperam mais.
- O resíduo de transposição dentro do OBS e a família Projeção & FOH da prévia (F8.2) deixam de fechar junto com a R1-D/R3 e passam a depender da E-013.
- Se o dono quiser antecipar algum item (por exemplo, uma versão específica do Holyrics), precisa de decisão nova que mova só aquele item, sem reabrir o épico inteiro.
- O vocabulário do dono menciona "V2" e "depois de termos a V1"; o registro normativo é: **não entra na V1 produtiva, entra depois dela**, sem fixar número de versão futura (coerente com a ADR-0021 e a decisão de 2026-12-14).

**Validação**
- Documentos: `PENDING` (92 abertos preservados; 3 linhas migradas para E-013), `ROADMAP` (nova prioridade e etapas R1-B/R1-D/R3 ajustadas), `epics/README` e links inversos ADR↔E-013; `documentation.py check`, `verificar_refs.py` e `verificar_adr.py` verdes.
- Sem código de produção alterado nesta decisão.

## Referências e evolução

- [E-013 · OpenLyrics, Holyrics/OpenLP e OBS — interoperabilidade pós-V1](../epics/E-013-openlyrics-holyrics-openlp-e-obs-pos-v1.md)
- [E-006 · Palco conectado](../epics/E-006-palco-conectado.md) — F1.3 e F4.3 migrados; F3/F4.1/F4.2/F4.4 permanecem e sobem de prioridade.
- [ROADMAP](../ROADMAP.md) — ordem vigente, R3 e etapa OBS.
- [PENDING](../PENDING.md) — itens vivos de E-013 (R1-B matriz Holyrics, contêiner zip, matriz de versões Holyrics) e registro da decisão.
- [CONCLUSION](../CONCLUSION.md) e [CHANGELOG](../../CHANGELOG.md) — registro desta decisão.
- Emenda ou reversão: só por decisão posterior do dono, com motivo e item delimitado; preservar esta ADR e E-013 como histórico.
