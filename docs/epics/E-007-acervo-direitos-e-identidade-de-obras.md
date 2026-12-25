# E-007 · Acervo, direitos e identidade de obras

**Aberto em 2026-12-19** pela triagem do PENDING aprovada pelo dono ("Aproveite e também marque os encerrados para não inflar"). Responsável: dono (direção e decisões de direitos) + sessão de engenharia. Repositórios: `app-music` (`crates/kentron_ffi`, `apps/kentron_app`; ferramentas em `tools/`).

## Resultado e escopo

**Problema:** o repertório real do dono chega como planilha exportada (313 linhas, com link/ficha parcial), mas o app ainda não casa link → obra, não ingere o lote de áudio da ferramenta do usuário e não decodifica Opus sem alternativa; as fichas de domínio público/hinários e o fluxo de obra derivada ainda não têm tabela nem caminho de produto. O importador local do `.xlsx` já foi entregue em 2026-12-19 (`adcfd4d`), mas o catálogo precisa de identidade e direitos antes de crescer.

**Resultado observável:** importar o repertório real com títulos normalizados, resolver links em identidade de obra, ingerir lote de áudio e playlist de referências sem guardar conteúdo de terceiro, e auditar fichas de domínio público com veredito — cada um com teste e limite declarado.

**Inclusões:** fichas de hinários e tabela (autoria, tradutor, melodia, datas); obra derivada (`adaptador` × `obra_original`); normalização de título; link → identidade da obra e playlist de referências; lote de áudio do usuário; decodificação Opus/WavPack (ou recusa declarada); regra de cauda do yt-dlp; reconciliação da planilha parcial (`Duration`).
**Exclusões:** baixar áudio por conta do produto (o link é referência, o áudio é do usuário — [ADR-0013](../adr/0013-link-de-musica-referencia-playlist-e-fronteira-do-audio.md)); armazenar letra/conteúdo de terceiro no repositório; Spotify além do adiado por decisão do dono; termo de aceite (fica em [E-011](E-011-prontidao-de-entrega-conformidade-e-registro.md)).

## Origem e decisões

Triagem de 2026-12-19: itens 98, 121, 131, 132, 134, 135, 136, 149, 152, 153, 154 e 155 da lista do [PENDING](../PENDING.md). Decisões existentes: [ADR-0013](../adr/0013-link-de-musica-referencia-playlist-e-fronteira-do-audio.md) (link como referência, playlist, lote do usuário), [ADR-0058](../adr/0058-importacao-de-pasta-acervo-e-deduplicacao.md) (pasta acervo e deduplicação), [ADR-0012](../adr/0012-letra-fonte-alinhamento-e-limites.md) (procedência e limites de conteúdo). As decisões de direitos/fichas são do dono; a Fase B é código local, sem dependência de rede ou de E-006.

## Fases e dependências

| Fase | Entrega | Dependência | Estado |
|---|---|---|---|
| **A1 · Fichas e direitos** | tabela de fichas de hinários (autoria, tradução, melodia, datas), fichas ditadas pelo relatório, índice de autoria do Cantor Cristão e veredito de domínio público | decisão do dono sobre o que entra e revisão de conteúdo (não é decisão de engenharia) | aberto |
| **A2 · Obra derivada e normalização** | fluxo de criar versão nova a partir da existente com `adaptador`/`obra_original`; normalização de título (`(Ao Vivo)`, `(Live)`, `- Part. X`) antes do casamento; reconciliação da planilha parcial/`Duration` | A1 para conteúdo; a normalização de código pode começar já | **normalização entregue em 2026-12-21** (`titulo.rs`/`titulo_da_obra.dart`, 22 casos, nas duas pontas); **fluxo de obra derivada entregue em 2026-12-22** (`language`/`adaptador`/`obra_original` no ChordPro, ponte e `DadosDaObra`; Biblioteca → Nova versão copia a harmonia, cria id próprio e abre o editor; a original não muda); aberto: A1 (conteúdo/fichas); `Duration` reconciliado em 2026-12-22 (135 linhas: 50 `0:00` ignoradas + 85 válidas; ver PENDING)nciliação da planilha parcial/`Duration` contra o repertório real do dono |
| **B1 · Links e referências** | link → identidade da obra (título/artista/duração/versão por API oficial) e playlist como lista de referências (YouTube; Spotify adiado) | ADR-0013; chave/credencial por ambiente, nunca no repositório | aberto |
| **B2 · Ingestão em lote** | lote de áudio da ferramenta do usuário casado por nome/duração (`ExtraidaPeloUsuario`); Opus/WavPack (ou recusa declarada com motivo); regra de cauda do yt-dlp (vinheta/prévia: vão ≥ 0,3 s + conteúdo/tonalidade diferente ⇒ cortar ou marcar) | B1 e ADR-0058 | **entregue em 2026-12-21 na parte local**: lote casado por nome e duração (`acervo::casar_lote_de_audio`/`anexar_lote_casado`, tela no "+" da Biblioteca), Opus/WavPack recusados com motivo, regra de cauda do yt-dlp já existia (`cauda.rs`, 2026-11-29); aberto: B1 (link → identidade) e o teste com o lote real do dono |

## Aceites

- **(a)** Uma obra do repertório real (313 linhas) importada pelo `.xlsx` resolve identidade por link e ficha sem duplicar título de versão; a segunda importação é idempotente.
- **(b)** Lote de áudio do usuário ingerido por nome/duração com origem declarada; Opus tem caminho decodificado ou recusa explícita testada (sem fallback silencioso).
- **(c)** Ficha de hinário/obra derivada auditada com veredito e evidência; nenhuma letra/conteúdo de terceiro no repositório.
- **(d)** Testes de unidade/plataforma verdes; `flutter analyze` e `cargo test` limpos; `verificar_refs.py` e `documentation.py check` verdes.

## Entregas

- **2026-12-22 · A2 (parte local) — fluxo de obra derivada + idioma oficial:** `SongSummary`/`SongDetail`/`DadosDaObra` expõem `language` (lê `{language:}` e `{lang:}`), `idioma`, `adaptador` e `obra_original`; `definir_campos_da_obra` grava/limpa esses metadados sem virar revisão da cifra. A Biblioteca ganhou a ação **Nova versão (outra língua)**: pede título, idioma oficial e adaptador, copia o ChordPro da obra existente com `CifraEditavel`, grava `{language:}`, `{obra_original:}` e `{adaptador:}`, gera id único e abre o editor; a obra original não é tocada. O diálogo **Editar dados da obra** também edita os três campos. Testes Rust (`campos_da_versao_guardam_idioma_adaptador_e_obra_original`) e Dart (`library_page_test`: validação de idioma, texto copiado e metadados, gravação no id novo). **Decisão do dono (2026-12-22) registrada na E-006 F4.2:** cada música entra com letra e idioma oficiais; não se traduz; versão em outra língua é nova obra derivada.

- **2026-12-25 · B1 (parte sem tela) — link → identidade da obra:** novo `apps/kentron_app/lib/src/stage/identidade_do_link.dart`. Parser puro reconhece YouTube (`watch?v=`, `youtu.be/`, `/shorts/`, `/embed/`, `/live/`, `/v/`, hosts `www/m/music/youtube-nocookie`) e devolve URL canônica; rejeita host/caminho/id inválidos. O resolvedor usa a **YouTube Data API v3** (`videos?part=snippet,contentDetails&id=…`) com chave **por ambiente** (`KENTRON_YOUTUBE_API_KEY`; ausência falha alto, nunca no repositório), leitor HTTP e endpoint injetáveis; extrai título, artista (`channelTitle`), duração ISO-8601 em segundos e versão do título (`(Ao Vivo)`/`(Live)`), e sanitiza a chave em mensagens de erro. **Provas:** `apps/kentron_app/test/identidade_do_link_test.dart` — parser (11 entradas válidas e 9 inválidas), duração ISO-8601, servidor HTTP local real (requisição com `part`/`id`/`key`), título sem versão, chave ausente e link inválido sem rede, erro 403 sem vazar a chave, JSON/item/duração inválidos. **Pendente:** tela de colar/importar link e playlist como lista de referências (aguardam o padrão de UX do E-016; o dono será avisado pelo quadro) e execução ao vivo com a chave real do dono. **A1:** o asset `fichas_hinario.tsv`, `fichas.rs`, `--listar-fichas/--ficha-hino/--auditar-fichas` e o gate `verificar_fichas.py` já existem; o que falta é conteúdo/decisão do dono, não código novo.

## Encerramento

Fecha quando A1/A2/B1/B2 estiverem entregues ou explicitamente recusados pelo dono; registros em [CONCLUSION](../CONCLUSION.md) e CHANGELOG.
