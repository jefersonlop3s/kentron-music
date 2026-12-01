# ADR-0025 · Vínculo áudio ↔ obra: as gravações anexadas à obra

**Status:** Proposto — aguarda o aceite do dono (as decisões abaixo são dele, 2026-12-01). **Data:** 2026-12-01. **Repositório:** kentron-music.

## Contexto

O motor MIR analisa um áudio e separa os stems, mas o app **não liga** o áudio à obra da biblioteca. Medido em 2026-12-01: a análise (E-005 F1.3) é gravada sob um id **derivado do nome do arquivo** (`analises/<slug>.json`) e os stems sob o hash do conteúdo (`stems/<sha256>/`); a **biblioteca lista cifras** (`SongId`) e não conhece o áudio. A consequência é que **duas** coisas ficam sem chão:

- **E-005 F2.2b** — o badge "stems prontas" **por música** não tem de onde sair;
- **E-005 F1.3** — "reabrir a música mostra a análise" não tem como saber **qual** obra.

O modelo já tem as peças: a **obra** é o `SongId` da biblioteca/agenda, e a agenda já modela **obra + versão** (`Execucao { song, versao, tom }`). O que falta é o **contrato** do vínculo.

## Decisão

**A chave é a obra (`SongId`); o áudio é um fonograma referenciado e identificado pelo conteúdo.**

1. **Cardinalidade (D1):** uma obra tem **N gravações** (fonogramas) — estúdio, ao vivo, ensaio —, cada uma com um **rótulo de versão** opcional, que reusa o conceito `versao` da agenda.
2. **O vínculo mora no manifesto do bundle (`meta.json`) — D2.** O bundle passa a declarar `gravacoes: [{ hash, caminho, rotulo }]`. É a escolha do dono, contra a alternativa de um sidecar à parte: significa que o bundle deixa de ser **só** a cifra e passa a **carregar seus fonogramas**, o que exige um `schema_version` novo com migração (estende a [ADR-0006](0006-song-bundle-v1.md)).
3. **O áudio é referenciado por caminho + `sha256` — D3** — e **não** copiado para a biblioteca ([ADR-0013](0013-link-de-musica-referencia-playlist-e-fronteira-do-audio.md): o áudio é do usuário). Condição declarada: se o arquivo mudar de lugar, o vínculo fica **inválido** e o app pede **relocalizar** — nunca finge que sumiu.
4. **Análise e stems são endereçados por conteúdo — D4:** `analises/<sha256>.json` e `stems/<sha256>/`. O mesmo áudio anexado a duas obras **não** re-analisa nem re-separa. (Isto move a F1.3 de `analises/<slug>.json` para `analises/<sha256>.json`.)
5. **Áudio avulso é permitido — D5** — mas o import **prefere anexar** a uma obra (existente ou nova): é o que cria o vínculo.

**Fora de escopo:** tocar/transmitir o áudio; sincronizar fonogramas entre dispositivos ([ADR-0022](0022-identidade-sincronizacao-e-backup.md)); deduplicar por similaridade (só por conteúdo exato).

## Consequências

- **O domínio ganha um tipo novo** (`Gravacao { hash, caminho, rotulo }`) e o bundle um `schema_version` novo, com migração — bundle antigo carrega **sem** gravações. **O lado ruim, aceito pelo dono:** `notation_bundle` — hoje só cifra/notação — passa a **conhecer o áudio**. A alternativa (sidecar fora do bundle) foi apresentada e **recusada**.
- **Destrava:** o badge por obra (F2.2b), o "reabrir mostra a análise" (F1.3) e a **fila de separação** por obra.
- **Dedup por conteúdo:** o custo pesado (a separação) é pago **uma vez** por áudio, mesmo em várias obras.
- **Risco declarado:** vínculo por caminho quebra quando o arquivo se move — mitigado pelo hash (identidade) e pela relocalização (o app pede, não inventa).
- **Migração sem dado em produção:** a análise de hoje (`<slug>`) vira `<hash>`; não há biblioteca publicada a migrar.

## Referências

- [ADR-0006](0006-song-bundle-v1.md) — o bundle e o `schema_version` (esta decisão o estende).
- [ADR-0012](0012-letra-fonte-alinhamento-e-limites.md) — obra × fonograma (procedência em dois eixos).
- [ADR-0013](0013-link-de-musica-referencia-playlist-e-fronteira-do-audio.md) — o áudio é do usuário; o produto não baixa nem copia.
- [E-005](../epics/E-005-integracao-do-motor-no-app.md) — F1.3 e F2.2b, que este contrato destrava.
