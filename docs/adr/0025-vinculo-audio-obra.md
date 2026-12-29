# ADR-0025 · Vínculo áudio ↔ obra: a versão é a unidade, a obra é o agrupador

**Status:** **Aceito pelo dono em 2026-12-01** — revisado no mesmo dia (a primeira redação decidia uma lista plana de gravações no manifesto da obra; o dono a derrubou ao exigir **N versões com arranjo/tom/instrumentos/notação próprios**). **Data:** 2026-12-01. **Repositório:** kentron-music.

## Contexto

O motor MIR analisa um áudio e separa os stems, mas o app **não liga** o áudio à obra da biblioteca. Medido em 2026-12-01: a análise (E-005 F1.3) é gravada sob um id derivado do nome do arquivo (`analises/<slug>.json`) e os stems sob o hash do conteúdo (`stems/<sha256>/`); a **biblioteca lista cifras** (`SongId`) e não conhece o áudio. Sem isso, **duas** coisas ficam sem chão: o badge "stems prontas" **por música** (E-005 F2.2b) e o *"reabrir a música mostra a análise"* (E-005 F1.3).

**A primeira redação desta ADR** (uma lista de gravações no manifesto da obra, com rótulo) foi **derrubada** por um ataque estruturado, e o dono o confirmou com **casos reais**:

- ***Espelhos Mágicos*** (Oficina G3) — **uma obra, quatro versões**: 1996 (rock); 1999 (acústico/estúdio); acústico ao vivo; misto acústico+rock.
- ***Ousado Amor*** — **uma obra, versões de intérpretes diferentes** (Nivea Soares, Isaías Saad, Juninho Afram), **modulando tom e arranjo**.

Uma lista plana de áudios **achata** exatamente o que distingue as versões. E o próprio domínio **já trata** a versão como a unidade que tem o tom: a agenda grava `Execucao { song, versao, tom }` por evento. O par **obra × fonograma** já foi nomeado na [ADR-0012](0012-letra-fonte-alinhamento-e-limites.md).

## Decisão

**A unidade é a VERSÃO (a manifestação); a OBRA é o agrupador (a composição).** É o modelo *work → manifestation*.

1. **Obra = composição.** Identidade lógica (`obra_id`, ex.: `espelhos-magicos`), com os atributos da composição (título, compositores, derivação `obra_original`/`adaptador` — reusa o modelo de **fichas** da ADR-0012 quando precisar). **Não** é um arquivo por si só: é a **chave de agrupamento**.
2. **Versão = manifestação, e é o BUNDLE.** Cada versão é um `SongBundle` — mantém a [ADR-0006](0006-song-bundle-v1.md) intacta ("bundle = uma notação"). O manifesto da versão declara: `obra` (o agrupador), `interprete`, `ano?`, `tom?`, `arranjo?`, `instrumentos?` e a **gravação**.
3. **O vínculo áudio ↔ notação mora no manifesto DA VERSÃO** — 1:1. O áudio é **referenciado** por **caminho + `sha256`** (não copiado; [ADR-0013](0013-link-de-musica-referencia-playlist-e-fronteira-do-audio.md)). Se o arquivo mudar de lugar, o vínculo fica **inválido** e o app pede **relocalizar**.
4. **Análise e stems são endereçados por conteúdo:** `analises/<sha256>.json` e `stems/<sha256>/`. O mesmo áudio em N versões **não** re-analisa nem re-separa.
5. **A biblioteca entra pela OBRA e as versões aparecem dentro** — o agrupamento é por `obra`. Áudio **avulso é permitido**, mas o import **prefere anexar** (a uma versão existente ou nova).

**Emenda 1 (2026-12-29), no celular a biblioteca guarda a gravação.** No Android
e no iOS o seletor entrega uma cópia no cache do app, que o sistema apaga quando
quer: o vínculo ficava inválido sozinho, sem a pessoa ter mexido em nada. No
celular, anexar copia o arquivo para `<biblioteca>/audio/<versão>/` e referencia
essa cópia; as gravações já anexadas passam para lá na abertura do app, e o
áudio sai junto quando a música é apagada de vez. No computador o áudio continua
referenciado onde está. O arquivo da pessoa não é movido nem apagado. Decisão do
dono: *"Sim, corrija a gravação no cache antes de convidar os testadores"*.

**Fora de escopo:** tocar/transmitir o áudio; sincronizar entre dispositivos ([ADR-0022](0022-identidade-sincronizacao-e-backup.md)); deduplicar por similaridade (só por conteúdo exato); resolver a **composição** de um cover (a autoria viaja nas fichas — ADR-0012).

## Consequências

- **A biblioteca passa a ter dois níveis:** **obra** (agrupador) e **versão** (bundle). A tela da obra lista as versões — preserva a coesão de "um item por obra" que a alternativa contêiner daria, sem transformar o `notation_bundle` num hub de performance.
- **O domínio ganha campos na versão** (`obra`, `interprete`, `ano`, `tom`, `arranjo`, `instrumentos`) e o **vínculo da gravação** no manifesto — `schema_version` novo, com migração (uma versão-bundle por obra hoje, `obra` derivada do id).
- **Cobre os casos reais:** as 4 versões de *Espelhos Mágicos* e os covers de *Ousado Amor* caem como **versões da mesma obra**, cada uma com seu tom/arranjo/notação/gravação.
- **Destrava:** o badge por obra (F2.2b), o "reabrir mostra a análise" (F1.3) e a fila de separação por versão.
- **Lado ruim, aceito:** mais um nível de navegação; a "obra" precisa de uma **identidade estável** (o `obra_id`) que hoje não existe — os bundles de hoje viram versões com o `obra` derivado.
- **Dedup por conteúdo:** a separação é paga **uma vez** por áudio, mesmo em várias versões.

## Referências

- [ADR-0006](0006-song-bundle-v1.md) — o bundle e o `schema_version` (a decisão o estende por versão).
- [ADR-0012](0012-letra-fonte-alinhamento-e-limites.md) — obra × fonograma; as fichas da composição.
- [ADR-0013](0013-link-de-musica-referencia-playlist-e-fronteira-do-audio.md) — o áudio é do usuário; o produto não baixa nem copia.
- [E-005](../epics/E-005-integracao-do-motor-no-app.md) — F1.3 e F2.2b, que este contrato destrava.
