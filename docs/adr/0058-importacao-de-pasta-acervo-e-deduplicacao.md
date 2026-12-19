# ADR-0058: Importação de pasta de músicas com pasta padrão de import/export e deduplicação

- **Status:** **Aceito** por direção do dono em 2026-12-18 ("Pode usar minha biblioteca de mp3, crie uma pasta para validação… Se o usuário quiser copiar a pasta inteira para uma padrão do app, avisar que duplica… opção de mover, avisando que poderá tornar o conteúdo inacessível a outros players… opção de manter onde está, porém copiando os metadados… O ideal é o app ter uma pasta padrão para import/export com deduplicação").
- **Data:** 2026-12-18
- **Repositório(s) afetado(s):** kentron-music
- **Relaciona-se com:** [ADR-0025](0025-vinculo-audio-obra.md) (a identidade do áudio é o sha256; gravação é vínculo de caminho), [ADR-0013](0013-link-de-musica-referencia-playlist-e-fronteira-do-audio.md) (o produto não baixa de provedor), [ADR-0012](0012-letra-fonte-alinhamento-e-limites.md) (repertório é entrada do usuário) e [ADR-0034](0034-backup-restauracao-e-agenda-no-calendario.md) (Backup é separado).

## Contexto

A importação existente é uma cifra/arquivo ou um áudio só (`AudioImportPage`), e não há como trazer uma pasta inteira de músicas com os metadados sem duplicar/arrastar arquivos. O dono pediu uma pasta padrão de import/export com deduplicação, três modos com avisos (manter/copiar/mover) e um teste A/B entre pastas distintas. O material de validação foi criado em `~/Music/kentron-validacao-import/` (origem + duplicadas) e a biblioteca real do dono em `~/Music/MP3` (81 arquivos) serviu à medição em modo `manter`.

## Decisão

1. **Pasta padrão:** `<raiz>/acervo` (`~/.kentron/acervo` no uso real; `<pai de base_dir>/acervo` nos testes), ao lado de `library/`. É o destino padrão de importação (cópia/movimento) e a pasta padrão de import/export do app. Função exposta: `kentron_ffi::acervo::pasta_padrao_do_acervo`.
2. **Deduplicação por conteúdo:** sha256 do arquivo (ADR-0025). Um conteúdo já presente na biblioteca, no acervo ou em outra cópia do lote não é copiado/movido nem indexado de novo — conta em `repetidas`. No acervo o arquivo é guardado como `<sha256>.<ext>` (dedup natural).
3. **Três modos**, com aviso explícito na tela e **confirmação em diálogo** para copiar/mover:
   - **Manter onde está** (recomendado): o áudio fica no caminho original; a biblioteca copia só os metadados e o vínculo.
   - **Copiar:** copia para o acervo; o original fica onde está (duplica).
   - **Mover:** move para o acervo; o original sai do lugar; aviso de que outros players de música podem deixar de encontrá-lo.
4. **Metadados:** lê ID3v2 (título/artista/álbum/ano/faixa) dos `.mp3` e as tags iTunes/MP4 (`moov/udta/meta/ilst`: `©nam`, `©ART`, `©alb`, `©day`, `trkn`) dos `.m4a`/`.mp4` (`id3::ler_tags` e `id3::ler_tags_mp4`); sem tag, título do nome do arquivo (sem o sufixo `-(NNNk)`) e artista da pasta-mãe (quando não é a raiz da origem). Formatos varridos: mp3, m4a, flac, wav, ogg (recursivo, ordenado).
5. **Tela:** `ImportarPastaPage` (pasta padrão, escolher pasta, rádio dos modos, aviso, confirmação, resumo/erros), acessível pelo passo 2 do onboarding e pelo “+” da Biblioteca.

## Consequências

- **Ganho:** importa a biblioteca do usuário sem digitação e sem duplicar por padrão; copiar/mover são escolhas explícitas com o custo dito (duplicação × acesso de outros players); o mesmo conteúdo nunca entra duas vezes.
- **Custo / limites:** `Mover` retira o arquivo do lugar original (é irreversível pelo app); o acervo usa o hash como nome (não é um catálogo legível por humanos); o mapeamento coluna a coluna do export `.xlsx` (313 linhas) continua **fora** desta entrega; o acervo é a pasta de exportação por decisão, mas ainda não há ação de exportar catálogo/cifras para ela.
- **Validação A/B:** `~/Music/kentron-validacao-import/{origem,duplicadas}` e `~/Music/MP3`: Manter (81 importadas, 0 repetidas, 0 falhas, metadados ID3 lidos); Copiar na origem (6 importadas/copiadas); Copiar em pasta distinta com duplicadas (1 importada, 2 repetidas, 1 copiada); reimportar (0 novas, 6 repetidas); Mover (3 movidas, 0 na origem). Testes Rust (`acervo.rs`: 4) e Flutter (`importar_pasta_page_test.dart`: 3), mutações/erros.

## Referências

- [PENDING](../PENDING.md) (importador do export) · [CHANGELOG](../../CHANGELOG.md) · [Insight](../insights/2026-12-18-importacao-de-pasta-e-acervo.md)
- Código: `crates/kentron_ffi/src/acervo.rs`, `crates/kentron_ffi/src/id3.rs` (`ler_tags`), `apps/kentron_app/lib/src/stage/importar_pasta_page.dart`.
- [E-007 — Acervo, direitos e identidade de obras](../epics/E-007-acervo-direitos-e-identidade-de-obras.md) — vínculo criado na triagem do PENDING de 2026-12-19.
