# ADR-0052: Gravar o link do áudio no ID3 do arquivo do usuário — só sob comando explícito

**Status**: **Aceito pelo dono em 2026-12-18** ("Siga com todos estes… encontrando qualquer gap ou problema, corrija nesta frente", sobre a opção 2 da frente aberta: escrever ID3 do link do áudio). A regra de produto já era do dono (2026-12-10/12: só sob comando explícito, nunca automático). Implementado.
**Data**: 2026-12-18
**Repositório(s) afetado(s)**: kentron-music
**Relaciona-se com**: [ADR-0026](0026-afinador-por-corda.md) (o `id3.rs` da ponte), [ADR-0034](0034-backup-restauracao-e-agenda-no-calendario.md) (o arquivo de áudio é dado do usuário) e [ADR-0040](0040-versionamento-de-cifras-por-revisao.md) (links como metadado da obra).

## Contexto

O leitor já lia `WOAS`/`WOAF` do ID3v2 do áudio do usuário (`links_do_audio`, `ler_links`) e permitia **editar** os `{audio_*}` da obra no `song.cho`. Faltava a outra ponta: gravar o link escolhido **no próprio arquivo de áudio** para que outros players e outro app mostrem o equivalente oficial. O PENDING registrava "Falta: escrever ID3 — só sob comando explícito, nunca automático".

O arquivo é mídia do usuário: uma escrita descuidada pode perder tags (título, artista, capa, letra) ou corromper o áudio. Não há biblioteca de ID3 no projeto; o `id3.rs` já lê com tolerância (v2.2/2.3/2.4, byte de codificação, UTF-16, `WAS`/`WAF`).

## Decisão

### 1. Escrita no núcleo, meu quadro mínimo e seguro

- Novo `id3::escrever_links(caminho, &LinksDaObra)` (e a ponte `escrever_links_do_audio` / `escreverLinksDoAudio` no Dart).
- **Formato de saída:** mantém a versão existente (v2.3 ou v2.4; v2.2 é recusada com erro legível); sem tag, cria **ID3v2.3**. Recusa **unsynchronisation** (0x80), cabeçalho/quadro malformado e tag truncada — nunca reescreve uma tag que não entendeu.
- **Preserva** todos os quadros que não sejam links de plataforma conhecida (inclusive `TIT2`, imagens, letra e quadros de host desconhecido, como `https://exemplo.com/...`). Só dropa/reescreve os quadros `WOAS`/`WOAF`/`WAS`/`WAF` cujo texto é de host conhecido, e acrescenta: YouTube → `WOAF`, Deezer/Spotify → `WOAS` (ISO-8859-1 sem byte de codificação). Campo `None`/vazio remove só o link daquela plataforma.
- **Valida antes:** URL `http(s)://`, ASCII imprimível (sem controle) e host da plataforma do campo (`validar_link`) — não grava URL arbitrária no `WOAS`/`WOAF`.
- **Troca atômica:** escreve num temporário da **mesma pasta** (nome único por processo/tentativa), copia o áudio em streaming (não carrega o arquivo inteiro em memória), preserva as permissões, `sync_all` e só então renomeia sobre o original. Erro antes do rename remove o temporário e deixa o original intacto (testes nos dois sentidos). No Windows, `rename` não sobrescreve: remove o destino já com a cópia nova sincronizada e então renomeia (se falhar, o temporário fica para não perder os bytes).
- **Idempotente:** gravar os mesmos links não duplica quadros; limpar todos os links remove a tag criada e devolve o áudio puro.

### 2. Comando explícito na tela

- No diálogo de links (`editarLinksDeAudio`) aparece "Gravar no arquivo de áudio…" quando o leitor fornece o escritor; **escolher o arquivo** e confirmar num diálogo ("O arquivo … será reescrito com estes links (as demais tags são preservadas)") são passos obrigatórios — Salvar no diálogo continua gravando **só** no `song.cho`.
- Sucesso mostra `linksGravadoNoArquivo` e atualiza os campos com o que foi relido; falha mostra `linksGravarFalhou: erro` no `SnackBar` (fail-loud) e **não apaga os campos** nem o original.
- `SongReaderPage.escreverLinksNoArquivo` é injetável (default núcleo); `escolherArquivoAudio` já era.

## Consequências

**Ganhos**

- O botão "Ouvir" de outros players passa a ver o equivalente exato que o músico cadastrou; o mesmo link volta a preencher o diálogo via "Ler do arquivo".
- Falha de escrita é segura (original intacto) e legível; o núcleo não depende de crate novo.

**Custos e limites declarados**

- ID3v2.2 existente e tags com unsynchronisation são **recusadas** para escrita (leitura continua suportada); raras em arquivos atuais.
- **Só `.mp3`**: a escrita recusa (com erro legível) qualquer extensão que não seja `.mp3`, em vez de prefixar ID3v2 em M4A/FLAC/OGG/WAV e corromper o container. A leitura continua aceitando os formatos que o seletor oferece.
- Só ID3v2; ID3v1, MP4/M4A, FLAC, OGG e WAV não recebem tags.
- Não há backup automático do arquivo reescrito; a confirmação orienta a fazer cópia.
- Aparelhos físicos/LAN seguem em N-4/D2.

## Validação exigida (e feita)

- **Rust (`id3::tests`, 8 testes no total; +4 de escrita):** grava do zero preservando o áudio e é idempotente (limpar remove a tag); preserva `TIT2` e quadro de host desconhecido, troca o link conhecido; recusa link de outro host/controle sem tocar no arquivo e sem temporário sobrando; recusa tag truncada e v2.2; teste de ponte `escreve_os_links_no_id3_do_arquivo_de_audio`.
- **Widget (`song_reader_page_test`, +2):** "Gravar no arquivo" só chama depois de escolher e confirmar (Cancelar não grava); grava os campos recortados e mostra o sucesso; falha mostra o motivo e mantém os campos.
- **Plataforma:** `integration_test/links_audio_plataforma_test.dart` estendido grava via FFI real, relê, confere o áudio intacto depois do ID3 e o erro para link de host errado (Android 16/iOS 27.2).
- **Gates:** `cargo test -p kentron_ffi` (217+), `flutter analyze`, ARBs/l10n, refs/ADR/docs e `scripts/ci-local.sh`.

## Referências

- [ADR-0026](0026-afinador-por-corda.md) · [ADR-0034](0034-backup-restauracao-e-agenda-no-calendario.md) · [ADR-0040](0040-versionamento-de-cifras-por-revisao.md)
- [Insight da frente](../insights/2026-12-18-frentes-abertas-sem-o-dono.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
