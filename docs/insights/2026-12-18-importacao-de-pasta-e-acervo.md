# Importação de pasta de músicas com pasta padrão e deduplicação (2026-12-18)

**Status:** entregue (ADR-0058) e validado em A/B com a biblioteca real de MP3 do dono.

## O que foi feito

- **Pasta padrão de import/export:** `<raiz>/acervo` (`~/.kentron/acervo`; nos testes, irmã de `library/`). O áudio copiado/movido fica em `<acervo>/<sha256>.<ext>`.
- **Deduplicação por sha256** (ADR-0025): conteúdo já na biblioteca, no acervo ou repetido no lote não entra de novo — `repetidas`.
- **Modos:** `Manter` (padrão; só metadados + vínculo ao caminho original), `Copiar` (duplica no acervo, avisando), `Mover` (tira do lugar, avisando que outros players podem perder o acesso). Copiar/mover pedem confirmação em diálogo.
- **Metadados:** ID3v2 (título/artista/álbum/ano/faixa) nos `.mp3` via `id3::ler_tags` e tags iTunes/MP4 (`moov/udta/meta/ilst`: `©nam`, `©ART`, `©alb`, `©day`, `trkn`) nos `.m4a`/`.mp4` via `id3::ler_tags_mp4` (tags de contêiner MP4, não ID3v2); sem tag, título do nome do arquivo sem `-(NNNk)` e artista da pasta-mãe. Varredura recursiva de mp3/m4a/flac/wav/ogg, ordenada.
- **Telas:** `ImportarPastaPage` (pasta padrão, escolher pasta, três modos, aviso, confirmação, resumo e erros), no passo 2 do onboarding e no “+” da Biblioteca.

## Validação A/B (pastas distintas)

Pasta de validação criada em `~/Music/kentron-validacao-import/` (`origem/` com 6 arquivos e `duplicadas/` com 2 cópias renomeadas + 1 arquivo novo). Biblioteca real `~/Music/MP3` = 81 arquivos.

| passo | pasta | biblioteca de prova | resultado |
|---|---|---|---|
| A | `~/Music/MP3` (81 arquivos) | `/private/tmp/kentron-ab-real/library` | **Manter**: 81 importadas · 0 repetidas · 0 falhas; títulos/artistas lidos do ID3; originais intactos |
| B | `~/Music/kentron-validacao-import/origem` | `/private/tmp/kentron-ab-copiar/library` | **Copiar**: 6 importadas · 6 copiadas · 0 repetidas; 6 arquivos `<sha256>.mp3` no acervo |
| B-m4a | `~/Music/MP3/Fernandinho (Ao Vivo no Mineirão)` (14 arquivos `.m4a`) | `/private/tmp/kentron-m4a-test/library` | **Manter**: 14 importadas, 0 falhas; título/artista/álbum/ano lidos do `ilst` MP4 (ex.: `Fernandinho, Caia Fogo (Ao Vivo no Mineirão) (Fernandinho (Ao Vivo no Mineirão), 2025)`) |
| B2 | `~/Music/kentron-validacao-import/duplicadas` (mesma biblioteca) | idem | **Copiar**: 1 importada · **2 repetidas** · 1 copiada (dedup por conteúdo entre pastas distintas) |
| B3 | `origem` (de novo) | idem | **Copiar**: 0 novas · **6 repetidas** · 0 copiadas |
| C | `duplicadas` | `/private/tmp/kentron-ab-mover/library` | **Mover**: 3 importadas · 3 movidas · 0 restantes na origem; 3 arquivos no acervo |

**Provas automatizadas:** `cargo test -p kentron_ffi acervo` (4: pasta padrão, manter/dedup/metadados, copiar/dedup, mover/dedup); `importar_pasta_page_test.dart` (3: pasta padrão/escolher/manter, copiar com aviso e confirmação/cancelar, mover com aviso). `flutter analyze` limpo; `verificar_l10n` no arquivo novo limpo; ARBs pt/en/es com 23 chaves novas (`pastaImportar*`).

## Limites

- `Mover` tira o arquivo do lugar original; não há como desfazer pelo app.
- O acervo nomeia por hash (dedup natural), não por artista/título.
- O importador do export `.xlsx` (313 linhas) e o mapeamento coluna a coluna continuam **não implementados**; o acervo é a pasta padrão de exportação, mas ainda não há ação de exportação para ela.
