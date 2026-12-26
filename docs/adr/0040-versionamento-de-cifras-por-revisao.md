# ADR-0040: Versionamento de cifras: cada gravação da cifra é uma revisão que fica, e a obra aponta qual está em uso

**Status**: **Aceito** pelo dono em 2026-12-15 ("ADR-0040 aceita, siga as recomendações"): vale a redação, e os sete pontos ficam **decididos como recomendados**. Proposto no mesmo dia, a pedido do dono ("Precisamos de um método de versionamento de cifras"), que citou dois itens abertos do PENDING: a cifra colada com título que já existe e a cifra gerada da análise de áudio. **Implementada nas cinco fatias em 2026-12-15** (ver "Estado da implementação"); o que não está provado e o que ficou em aberto estão ditos no fim de cada fatia.
**Data**: 2026-12-15
**Repositório(s) afetado(s)**: kentron-music
**Épico**: [E-006 · Palco conectado](../epics/E-006-palco-conectado.md) (F5.1, o conteúdo do evento)
**Relaciona-se com:** [ADR-0006](0006-song-bundle-v1.md) (o bundle e o manifesto como inventário), [ADR-0025](0025-vinculo-audio-obra.md) (a **versão** é a manifestação musical: gravação, arranjo, tom; esta ADR usa outra palavra de propósito, ver ponto 1), [ADR-0034](0034-backup-restauracao-e-agenda-no-calendario.md) (o Backup leva o diretório da obra) e [ADR-0039](0039-enviar-a-cifra-a-banda.md) (a cifra que chega e difere da do músico fica retida).

**Nota de execução (2026-12-26, E-016, F4.4; não muda a decisão):** na tela, “revisão” se escreve **versão**. Cada uma diz em frases o que mudou, e a comparação desenha como cifra só as linhas que mudam. O limite de 20 e as regras de fixar e apagar são os mesmos.

## Contexto

Hoje a cifra de uma obra é **um texto só**, e toda gravação o troca. Medido no código em 2026-12-15:

- **Quem grava, sobrescreve.** `salvar_na_biblioteca` (colar, importar de arquivo, receber da banda), `salvar_cifra_texto` (o editor), `salvar_cifra_da_analise` (a cifra gerada do áudio), `salvar_musicxml_na_biblioteca` e `editar_obra` regravam a música do bundle. O id da obra sai do título; **colar uma cifra com título que já existe cai em cima da obra**, sem aviso e sem volta. É o primeiro item que o dono citou.
- **A cifra gerada tem o mesmo destino.** Ao gerar, o app grava a música que o motor produziu no lugar do que a obra tinha. Se a obra tinha uma cifra escrita por alguém, ela se perde. É o segundo item que o dono citou.
- **Não existe identidade de conteúdo nem história.** O aparelho só sabe comparar **texto igual com texto igual** (`atual == envio.conteudo`, em `cifras_recebidas.dart`). Diante de um texto diferente da banda ele **não sabe se é mais novo, mais velho ou outro caminho**, e por isso trata tudo como "retida" e pergunta. A saída que a ADR-0039 §5 e a tela de hoje usam é uma **cópia** `<id>-minha` guardada antes da troca, ou seja, versionar por duplicar a obra.
- **O "manter a minha" não é lembrado depois de reabrir o app**, porque não há onde guardar a decisão (PENDING).
- **Quatro dos escritores acima destruíam a obra ao regravar uma que já existia** (a gravação vinculada, a partitura e as tablaturas se perdiam, e a biblioteca inteira deixava de abrir por `store.manifest.undeclared_file`). Foi corrigido no mesmo dia, em dois commits, e as provas estão no CONCLUSION. **Esta ADR não depende dessa correção, mas só faz sentido sobre ela**: um histórico de cifras sobre uma obra que se corrompe ao regravar seria um histórico que se perde.

O que já existe e esta ADR **não muda**: o bundle (`song.cho`, `meta.json`, `score.musicxml`, `tabs/`), o manifesto como **inventário que reprova em voz alta** (arquivo no disco que ele não declara não é ignorado) e a cadeia de migração de um passo por versão do esquema (hoje o esquema é o 3).

**Vocabulário.** Na ADR-0025 a **versão** é a manifestação musical (uma gravação, um arranjo, um tom), que mora em **outro bundle** agrupado pelo campo `obra` ("Espelhos Mágicos", quatro versões). Isso é diferente de **o histórico do texto de uma mesma cifra**. Para não misturar, esta ADR chama o segundo de **revisão**.

## Decisão

### 1. A revisão é um retrato imutável do texto, identificado pelo seu conteúdo

- Uma **revisão** é o ChordPro canônico da obra (o texto que o núcleo escreve) naquele momento. Seu identificador é o **hash** (sha256) desse texto. Texto igual é a mesma revisão: não existe "revisão vazia" nem duplicada.
- Cada revisão guarda: o **pai** (a revisão de que ela partiu; nenhuma na primeira), a **origem** (`digitada`, `colada`, `arquivo`, `gerada` (da análise de áudio), `banda`, `musicxml`), o **autor** (a chave curta do membro, ou "eu"), a **data** (o núcleo não tem relógio: quem chama informa) e um **rótulo** opcional ("domingo de manhã", "tom D").
- A obra guarda também **qual revisão está em uso**, a `atual`. É a que o leitor abre, a que a sessão da banda toca e a que "Enviar à banda" manda.
- O histórico é, na prática, uma **linha** (cada gravação tem um pai). Ele vira uma árvore quando duas revisões partem da mesma, o que acontece quando a banda manda uma versão diferente: as duas ficam, e nenhuma é descartada em silêncio.

### 2. Onde fica, sem mexer em quem lê `song.cho`

- O `song.cho` **continua sendo o texto da revisão atual**. O leitor, a projeção, a exportação OpenLyrics, o parser e todo teste que lê `song.cho` seguem iguais.
- Cada revisão vive em `revisoes/<hash>.cho`, e o `meta.json` ganha a lista (`revisoes`: hash, pai, origem, autor, data, rótulo) e o campo `atual`. **Todo arquivo de `revisoes/` entra em `files`**: o inventário continua reprovando em voz alta o que não declara.
- O esquema vai de **3 para 4**. A migração do 3 para o 4 não mexe em arquivo: a obra antiga é lida como **uma única revisão** (o `song.cho` que ela já tem, origem `anterior ao histórico`), e o histórico só passa a existir na **próxima gravação**.
- Um app antigo que lê uma obra do esquema 4 **recusa** (`UnsupportedSchema`), como o núcleo já faz para esquema desconhecido. Não há volta de versão do app sem perder o histórico; está nos custos.

### 3. Toda gravação da cifra passa por um único caminho

- Os escritores da seção Contexto deixam de montar o bundle cada um do seu jeito: chamam **uma só operação** do núcleo, "gravar esta cifra com esta origem e este autor", que: (1) confere se o texto é o da atual (se for, não faz nada); (2) cria a revisão com pai na atual; (3) move a `atual`, **ou não**, conforme a regra do ponto 4.
- Partitura, tablaturas e a versão (gravação vinculada) **não participam**: seguem como o núcleo já preserva hoje.

### 4. O que vira `atual`

| Quem grava | A revisão nova | A `atual` |
|---|---|---|
| O músico digita no editor, cola, importa de arquivo ou de MusicXML | entra com a origem certa | **passa a ser a nova**, e a tela avisa que a anterior ficou guardada e dá um toque para voltar |
| O app gera a cifra da análise de áudio | entra com a origem `gerada` | **só passa a ser a nova se a obra ainda não tinha cifra** (a obra nasceu de uma gravação); se tinha uma revisão escrita por alguém, a gerada fica ao lado e o músico escolhe. **O app nunca troca trabalho humano por cifra gerada sozinho.** |
| A banda manda uma cifra diferente (ADR-0039) | entra **sempre**, com a origem `banda` e o autor de quem mandou | **não muda** sem o músico decidir (ponto 5) |
| O músico volta a uma revisão antiga | nenhuma (já existe) | passa a ser a escolhida |

**A oferta de "Enviar à banda" acompanha a revisão que o músico torna atual** (colar, importar, editar, ou adotar a gerada). Isso responde o segundo item do dono: a cifra gerada entra na oferta **quando o músico a adota**, e não ao ser gerada.

### 5. A banda deixa de precisar de cópia

- O envio passa a levar o **hash** da revisão e o hash do **pai** (campos novos e aditivos no JSON do envio). **O histórico não viaja**: só a revisão que se manda e a referência ao pai.
- Quem recebe sabe agora o que tem: (a) **já tenho essa revisão** (em qualquer ponto do meu histórico): nada acontece; (b) **o pai dela é a minha atual**: ela parte da minha, é uma atualização; (c) **não parte da minha**: é um outro caminho.
- Em todos os casos a revisão recebida **entra no histórico**, e portanto **nada se perde por receber**. O que o músico decide é só **qual fica em uso**: "Usar a da banda" move a `atual`; "Manter a minha" não move, e **a decisão fica gravada** (a revisão da banda segue no histórico marcada como não adotada, e a pergunta não volta para a mesma revisão). Isso fecha, por construção, o limite do PENDING de que o "manter a minha" só vale com o app aberto.
- A **cópia `<id>-minha` deixa de ser criada** nas decisões novas **de obra** (as cópias já feitas seguem como obras comuns; o **evento** segue com a comparação por texto e a cópia, ponto 7). O diálogo de decidir da ADR-0039 §5 continua, mostrando as duas revisões lado a lado, com o caso (b) já destacado como atualização.
- Um aparelho que ainda manda sem hash (app antigo) cai no comportamento de hoje: sem pai conhecido, é o caso (c).

### 6. Quanto cabe

- O histórico guarda as **últimas 20 revisões por obra** e **sempre**: a atual, as recebidas da banda ainda não decididas e as marcadas pelo músico como fixas. O corte é um número a confirmar (ponto 4).
- Não medi o tamanho de uma biblioteca real: os 7 arquivos `.cho` do repositório são fixtures (mediana de 253 bytes, maior de 554) e **não representam** uma cifra de verdade. Como **estimativa, não medida**: 5 KB por revisão × 20 × 313 obras (o repertório do dono) dá cerca de **31 MB**, pequeno diante dos stems, que o Backup já trata como o que pesa (ADR-0034).

## Os sete pontos, decididos como recomendados

O dono aceitou a recomendação de cada ponto em 2026-12-15 ("siga as recomendações"): vale o que está escrito abaixo e na Decisão.

1. **A palavra.** "Revisão" (proposta, para não colidir com a "versão" da ADR-0025) ou outra que o dono prefira na tela.
2. **Colar sobre uma obra que existe.** Proposta: a nova passa a ser a atual e a tela avisa que a anterior ficou guardada, com um toque para voltar (a tabela do ponto 4). A alternativa é **perguntar antes** de trocar, o que é mais seguro e mais chato.
3. **A cifra gerada nunca substitui trabalho humano sozinha** (proposta).
4. **Retenção**: 20 revisões por obra; o músico pode **apagar** uma revisão que não é a atual nem está fixa? Proposta: sim, uma a uma, com confirmação.
5. **Aceitar sozinho a atualização da banda** quando ela parte da minha (caso (b)). Proposta: **desligado por padrão**, como configuração do músico. Ligado, a atualização que parte da atual entra como atual sem perguntar; o caso (c) sempre pergunta.
6. **O autor aparece na revisão** com o nome do membro da banda. Proposta: sim, na lista de revisões, porque é o que diz "quem mudou isso".
7. **Evento e agenda** (a mesma ideia para o evento que a banda recebe, hoje também retido por texto igual): ficou **fora desta ADR** e ganhou a [ADR-0043](0043-historico-de-revisoes-do-evento.md) em 2026-12-18 (revisão por conteúdo, decisão persistente, sem cópia `-minha`).

## Fatias (as cinco feitas em 2026-12-15)

1. **Núcleo (Rust, `notation_bundle`), feita**: o modelo da revisão, o esquema 4 com a migração, a operação única de gravar, o inventário declarando `revisoes/`, provas negativas e mutações.
2. **Ponte e escritores, feita**: os cinco escritores passam pela operação única; funções para listar, ler e voltar (a comparação lado a lado ficou para a tela, ver abaixo); bindings regerados.
3. **Telas, feita**: a lista de revisões da obra (quem, quando, origem; usar, comparar, fixar, apagar), o aviso ao gravar com o toque para voltar, a adoção da cifra gerada e o comparar linha a linha.
4. **Banda, feita**: `hash` e `pai` no envio, a decisão por ancestralidade no lugar da cópia, o "manter a minha" gravado, a oferta acompanhando a atual e a opção de aceitar sozinha a atualização (ponto 5).
5. **Backup, feita**: o teste de que o `.zip` leva e devolve o histórico, **e a biblioteca**: recriar o `library.json` ao restaurar e conferir que cada obra do `.zip` abre antes de gravar (os achados N-23 e N-22 da fatia 2, abaixo).

## Estado da implementação

### Fatia 1, o núcleo em Rust (2026-12-15)

Feita em `crates/notation_bundle` (`revisao.rs` novo, `bundle.rs`, `bundle_store.rs`). A ponte, as telas, a banda e o Backup **não foram tocados**: nada do que o músico vê mudou, e as obras existentes seguem lendo e gravando como antes até que a fatia 2 ligue os escritores à operação única.

**O que ficou como esta ADR decidiu:** a revisão é o texto canônico identificado pelo sha256; texto igual é a mesma revisão (não nasce revisão vazia nem repetida); cada revisão guarda `pai`, `origem`, `autor`, `em` e `rotulo`; a obra guarda a `atual`; `song.cho` é o texto da `atual`, byte a byte; o histórico nasce na primeira gravação, com o texto que a obra já tinha como revisão `anterior`; a cifra gerada entra no histórico sem mover a `atual`; a da banda entra **pendente** e não sai por limite; o limite é 20, e a `atual`, as fixas e as pendentes nunca saem (se só sobram elas, o histórico passa de 20: proteger vale mais que o número). Apagar uma a uma recusa a `atual` e a fixa. As sete origens têm código estável (`anterior`, `digitada`, `colada`, `arquivo`, `gerada`, `banda`, `musicxml`).

**Três desvios do texto desta ADR, os três para o lado mais seguro:**

1. **O esquema 4 vale só para o manifesto, e só quando a obra tem histórico.** A ADR dizia "esquema 3 para 4" sem separar o que muda. O índice da biblioteca (`library.json`) e as agendas **seguem no 3**, e uma obra sem histórico continua gravada no 3, byte a byte como antes. Efeito: um app antigo só recusa as obras que ganharam histórico, e não a biblioteca inteira; a migração do 3 para o 4 continua sem tocar em arquivo. O custo é que a versão do arquivo passa a dizer "o formato que o conteúdo usa", e não "o formato do build".
2. **A ordem de gravação** de uma obra que já existe é as revisões, o manifesto e por último o `song.cho` (a obra nova segue gravando o `song.cho` primeiro, como sempre, para que um corte deixe um diretório sem `meta.json`, que o chamador lê como "não existe"). Um corte entre o manifesto e o `song.cho` deixa o `song.cho` na revisão anterior; a leitura **reconhece** isso (o texto é o de outra revisão do histórico) e passa a tratá-la como a em uso, em vez de recusar a obra. Um `song.cho` que não é o texto de nenhuma revisão é **recusado**, sem adivinhar.
3. **`revisoes/` é a única pasta que o salvamento limpa sozinho.** O histórico tem limite, então a revisão que sai leva o arquivo, mas só arquivo com nome de revisão (`<sha256>.cho`) e só depois de o manifesto que não a declara estar em disco. Um `<sha256>.cho` que o manifesto não declara é sobra de uma gravação cortada e **não impede a leitura** (o nome é o hash, então não contradiz nada); qualquer outro nome em `revisoes/` é recusado, como já era com `tabs/`.

**As duas pendências de desenho, decididas:** o hash é o **sha2 0.10**, o mesmo que `mir_engine` e `kentron_ffi` já usam (nenhum pacote novo no `Cargo.lock`, só a ligação); o `autor` é um **texto curto que quem chama informa** (a chave curta do membro quando a revisão veio da banda, "eu" quando é do próprio músico), que o núcleo não valida nem interpreta, e vazio vale como "não declarado".

**O que a leitura confere** (cada regra tem teste que reprova sem ela, e mutação que o prova): o texto de cada revisão tem de ter o hash do próprio nome; toda revisão do manifesto tem arquivo declarado, e todo arquivo declarado tem entrada; a origem tem de ser uma das sete; a `atual` existe no histórico; nenhum pai volta a si mesmo (o pai **podado** não é erro); e o `song.cho` é o texto da `atual` (ou o de outra revisão, no caso do corte acima).

**Limites conhecidos, sem esconder:**
- Se a gravação que **poda** a revisão que era a `atual` for cortada entre o manifesto e o `song.cho`, o `song.cho` fica com um texto que já não está no histórico e a leitura **recusa** a obra (alto, e não silencioso). É a coincidência de dois eventos raros; não foi tratada.
- **A leitura da biblioteca agora abre até 20 arquivos por obra**, além dos de hoje. *(Medido na fatia 2, ver abaixo.)*
- A ordem de gravação e a escolha de gravar o `song.cho` antes do manifesto numa obra nova **não são provadas por mutação** (trocá-las não muda nenhum resultado sem um corte no meio da escrita, e nenhum teste corta a escrita). O que se prova é a outra metade, a leitura que se recupera do corte.
- O "texto canônico" depende de `chordpro::write` dar o mesmo texto ao ler o que escreveu; isso é conferido nas fixtures de ChordPro do repositório (cinco arquivos), não em todo texto possível.

### Fatia 2, a ponte e os escritores (2026-12-15)

Feita em `crates/kentron_ffi` (módulo novo `revisoes.rs`, `bridge.rs` e `backup.rs`) e nos pontos do núcleo que ela exigiu; no app só mudou a **origem** que as telas passam ao escritor. As telas, a banda e as traduções **não foram tocadas**: o que o músico vê é o que via, e o que muda é o que o disco guarda.

**O que ficou como esta ADR decidiu:** os cinco escritores terminam numa função só (`gravar_a_cifra`, a operação única): `salvar_na_biblioteca` (origem padrão `colada`; importar de arquivo passa `arquivo`), `salvar_cifra_texto` (padrão `digitada`, a do editor), `salvar_musicxml_na_biblioteca` (`musicxml`), `salvar_cifra_da_analise` (`gerada`) e `editar_obra`. Cada um devolve um `ResultadoDaCifra`: o resumo da obra, o efeito (`criada`, `repetida` ou `sem_cifra`), a revisão, se ela ficou **em uso**, se a obra **tinha cifra** e a **revisão anterior**, que é o que a tela precisa para o "voltar em um toque". Cinco funções novas: listar, ler, usar (voltar move a em uso), fixar e apagar, todas com o `id` validado antes de qualquer caminho e o `rev` só procurado dentro do histórico da obra.

**Decisões que a ADR não tinha, e que tomei para o lado de menos surpresa (o dono pode reabrir qualquer uma):**

1. **A primeira cifra de uma obra sem cifra é a primeira revisão, com a origem verdadeira**, sempre em uso e sem pai: não há "anterior" a guardar. Uma obra nova nasce só com o título e a cifra entra pela operação única; um texto só com título (sem letra nem acorde) não cria revisão (`sem_cifra`), só muda os dados.
2. **A gerada só assume onde não há trabalho do músico**: numa obra sem cifra ou quando a que está em uso é ela mesma gerada (regerar). Senão entra **guardada**, e a em uso não muda. Uma cifra de antes do histórico conta como do músico.
3. **Ajustar só os dados da obra (artista, links, tom da ficha) não empilha revisão.** Se a música (as seções) é a mesma, a revisão em uso é **trocada no lugar** (mesma origem, pai, autor, hora e rótulo; os filhos passam a apontar para a nova). Sem isso, cada link editado gastaria uma das 20. A troca recusa a revisão fixa (nasce outra, e a fixa fica como estava) e, se o texto novo já é o de outra revisão, só adota essa. Esta regra **não está na ADR**.
4. **A origem `anterior` não se declara**: só o núcleo a cria, para a cifra que a obra já tinha. Pedi-la na ponte é erro.
5. **Mudar o tom pela análise (graus) grava uma revisão `gerada`; transpor pela ficha grava `digitada`**; a cifra de antes fica guardada, com o desfazer.

**Comparar ficou fora da ponte.** A ADR listava "listar, comparar e voltar". `ler_revisao_da_cifra` devolve o texto de qualquer revisão; o lado a lado (e as linhas que mudam) é da tela, na fatia 3, onde se decide como mostrar. Não há função de diff na ponte.

**Custo de ler a biblioteca com o histórico (medido, `crates/notation_bundle/examples/custo_do_historico.rs`).** A fatia 1 deixou isto em aberto. 313 obras (o repertório do dono) de cifra de ~2 KB, `load_library` com a mediana de 7 leituras, SSD com cache quente:

| revisões por obra | arquivos | disco | leitura | por obra |
|---|---|---|---|---|
| 0 | 627 | 0,8 MiB | 14,5 ms | 0,05 ms |
| 5 | 2 505 | 5,4 MiB | 75,8 ms | 0,24 ms |
| 20 (o limite) | 6 887 | 16,4 MiB | 210,9 ms | 0,67 ms |

O pior caso, **toda** obra no limite, é **14,6 vezes** a leitura de hoje; o realista (a maioria com poucas revisões) fica perto de 5 vezes. **Não medi num celular** (a leitura fria de um aparelho de verdade pode ser várias vezes mais lenta), e **cada escritor relê a biblioteca inteira** (`indice_atual`), então cada salvar paga essa leitura. Se a medida num aparelho passar de uns 300 ms, o caminho é não abrir o texto das revisões para listar (conferir o hash só em `ler`); não fiz isso agora porque não há medida que o exija.

**Achados da fatia 2** (relatório em `docs/audit/2026-12-15-historico-de-revisoes-da-cifra.pdf`):

- **N-21, média, corrigido nesta fatia.** A restauração do Backup pergunta por **arquivo**, e a lista das revisões (`meta.json`), o texto em uso (`song.cho`) e `revisoes/*` só fazem sentido juntos. Medido antes de corrigir: com um backup de duas revisões e o aparelho já na terceira, marcar só o `meta.json` deixava a obra sem abrir (*song.cho is not the text of any revision*) e, como a biblioteca é lida de uma vez, **nenhuma obra abria**. Agora marcar um dos três leva os que diferem dos outros, quando a obra tem histórico de **qualquer** dos lados; a partitura e as tablaturas seguem por conta própria e uma obra sem histórico segue arquivo a arquivo como antes.
- **N-23, baixa, anterior a esta entrega, para a fatia 5.** Restaurar num aparelho novo **não recria o `library.json`**: o catálogo só lista as pastas das obras, a agenda e os stems (o comentário do módulo diz que leva o índice, e não leva), e a restauração não reindexa. Medido por uma sonda: as obras ficam no disco e `listar_biblioteca` devolve *missing file … library.json*. Pede a decisão de reconstruir o índice a partir das pastas.
- **N-22, baixa, anterior, para a fatia 5.** `load_library` aborta no primeiro bundle que o núcleo recusa, e a conferência do backup valida caminho e hash, **não a coerência da obra**; um backup de outra pessoa pode trazer uma obra que derruba a leitura da biblioteca. Verificado no código; não montei o ZIP.
- **N-24, informativa, para a fatia 4.** A origem e o autor da revisão são o que o app declara. Na banda eles vêm da chave autenticada do par.

**Provas:** `kentron_ffi` com 176 testes verdes (eram 148), o arquivo do histórico no núcleo com 63 (eram 49), três testes do app com o `cdylib` de verdade e a suíte do app verde. Duas baterias de mutação: **91** no núcleo (`tools/mutacoes_revisoes_da_cifra.py`, com as 13 do ajuste de dados) e **51** na ponte e na regra da restauração (`tools/mutacoes_escritores_de_cifra.py`, nova). **A bateria do núcleo deixou escapar 5 de 91** na primeira rodada (a troca no lugar perdia origem, pai, hora, autor e rótulo sem que nenhum teste notasse, e a troca pelo mesmo texto não tinha caso); o teste foi fortalecido e um caso novo escrito, e as cinco passaram a ser pegas. **A bateria da ponte errou uma vez:** terminou "vermelha depois de restaurar", porque a mutação que tira o guard do `id` faz o escritor gravar **fora** da biblioteca de teste, e o resíduo (`$TMPDIR/escapa`) reprovou o teste de contenção seguinte; era a prova do guard funcionando, e o defeito era da bateria, que agora dá a cada rodada o próprio diretório temporário.

**O que não está provado, e dito:**
- `pendente` e `autor` não têm escritor na ponte (a banda é a fatia 4): trocar o mapeamento deles não muda nenhum resultado que um teste da ponte consiga produzir, então **não há mutação para isso**; o que existe é o teste do núcleo.
- A **ordem** de gravação continua sem prova contra um corte no meio da escrita.
- As mensagens do app ainda diziam "salva" ou "cifra gerada" **mesmo quando a gerada ficou guardada ao lado**: **fechado na fatia 3**, que as monta a partir do `ResultadoDaCifra`.
- A leitura num celular, e o tamanho de uma cifra de verdade (as da medida são sintéticas, de ~2 KB).

### Fatia 3, as telas (2026-12-15)

Feita em `apps/kentron_app` (`lib/src/stage/aviso_da_cifra.dart`, `diferenca_de_cifra.dart` e `revisoes_da_cifra_page.dart`, novos; `library_page.dart` e `audio_import_page.dart`, alterados) e em `packages/core_l10n` (40 chaves `revisao*` em pt, en e es, mais o `revisaoOrigemArquivo` do pt-PT). **Nenhum Rust foi tocado e nenhum binding foi regerado**: as telas só chamam o que a fatia 2 expôs. A banda e o Backup seguem como estavam (fatias 4 e 5).

**O que o músico passa a ver:**

1. **O histórico da cifra**, no menu da obra (só quando a obra tem cifra): da revisão mais nova para a mais velha, com a origem (digitada, colada, de arquivo, gerada, da banda, MusicXML, "anterior"), quem e quando (sem autor lê "este aparelho"; sem data lê "sem data"), o rótulo do músico e as etiquetas *Em uso*, *Fixada* e *Da banda esperando você*. Cada revisão tem o seu menu: **usar esta** (não aparece na que já está em uso), **comparar com a em uso**, **fixar** ou **soltar**, e **apagar**, com confirmação, **desligado na que está em uso e na fixada, com o motivo escrito embaixo**. Isto responde à pergunta do dono, "existe a possibilidade de remover versões?": sim, uma a uma, e nunca a que está em uso.
2. **O aviso ao gravar.** Colar sobre uma obra que já tem cifra já guardava a de antes desde a fatia 2, mas o músico não era avisado; agora a barra diz "A cifra de X foi trocada. A anterior ficou guardada." e oferece **Voltar**, por 10 segundos, que reabre a revisão de antes. Se a cifra colada é igual à que já está em uso, a barra diz que **essa cifra já é a que a obra usa**, sem botão. Se a cifra **gerada** da análise ficou **guardada ao lado** (porque há trabalho do músico na obra, ponto 2 da fatia 2), a barra diz isso e oferece **Usar a gerada**; na tela de importar áudio o mesmo botão aparece no lugar de "Cifra salva na obra", que seria falso.
3. **Comparar**, linha a linha, a cifra em uso com a revisão escolhida: o que **sai** (−) e o que **entra** (+), e o botão **Usar esta** no pé. Duas cifras iguais dizem que não há diferença.

**Decisões que a ADR não tinha, tomadas para o lado de menos surpresa (o dono pode reabrir qualquer uma):**

1. **O aviso nasce do `ResultadoDaCifra`, numa tabela só** (`avisoDaGravacao`): sem cifra, depois a revisão que **não** ficou em uso (ao lado), depois a que trocou a em uso (com anterior), depois a repetida, e só então a primeira. A ordem importa e tem teste: uma gravação repetida que também trocou a em uso é "trocada", não "já em uso".
2. **O "Voltar" usa a revisão anterior que o escritor devolveu** (`revAnterior`), e o "Usar a gerada" usa a revisão nova (`rev`): nenhum dos dois cria revisão, só move o ponteiro "em uso" (a operação `usar`). Se a obra foi ajustada no meio (o ajuste de dados troca a revisão em uso no lugar, decisão 3 da fatia 2) e a anterior deixou de existir, o toque falha **em voz alta** (a barra mostra o erro) e não volta para a cifra errada.
3. **Colar sobre uma obra que já existe agora diz o que fez e não oferece à banda.** Antes, esse caminho era mudo (sem barra e sem oferta). A oferta de "enviar à banda" continua só para a obra **nova**, como a ADR-0039 a definiu; a oferta acompanhar a revisão **atual** é a fatia 4, que depende de `hash` e `pai` no envio.
4. **O histórico só aparece no menu de obra com cifra** (`sections > 0`): numa obra só com gravação, o item não faz sentido. Uma obra de **antes** do histórico mostra a lista vazia com uma frase que diz que o histórico nasce na próxima troca (ela ainda não tem revisões; a primeira gravação cria a revisão `anterior` e a nova).
5. **A comparação tem teto.** O alinhamento é o das subsequências comuns (aparando começo e fim iguais), que cresce com o **produto** das linhas: acima de 4 000 000 de células a tela **não alinha** e mostra tudo como saiu e tudo como entrou, em vez de travar. O limite é exato e tem teste: 1 999 linhas diferentes de cada lado ainda alinham, 2 000 já não; uma cifra de verdade tem de 40 a 200 linhas.
6. **A gerada, quando fica ao lado, nunca é adotada sozinha**: só o toque do músico a põe em uso (a regra da ADR, ponto 4, agora com o botão).

**Provas:** 66 testes de Flutter novos (a lógica pura da comparação, a tabela do aviso, a barra com o toque, a tela do histórico com um dublê da ponte, a biblioteca ligando tudo, a importação de áudio) mais **um que usa a ponte de verdade** (`test/revisoes_da_cifra_real_test.dart`: duas gravações reais com origens diferentes, a tela as lista com a origem, "Em uso" e a data, compara pelos textos que o núcleo devolve, usa a velha e confere a cifra que a biblioteca passa a devolver, apaga a outra com confirmação e confere o histórico que o núcleo devolve). A suíte inteira do app: 769 verdes, 5 pulados (os mesmos `telas_retrato_test.dart`, que só rodam com a opção ligada); `flutter analyze` sem aviso; `tools/verificar_l10n.py --tudo` e `tools/check_arb.py` verdes. **Mutação:** `tools/mutacoes_telas_da_cifra.py`, **71** mutações, **todas pegas por asserção** (nenhuma por erro de compilação), e os testes voltam verdes depois de restaurar; a lista das que **não** se fazem (por serem equivalentes) está no cabeçalho do script.

**O que não está provado, e dito:**
- **`gerarCifraDaGravacaoDaObra`** (as três chamadas reais à ponte: ler a gravação, ler a análise, salvar a cifra da análise) **não tem teste hermético**: os testes da biblioteca a trocam por um dublê e provam o que a tela faz com cada resultado; a ponte de cada uma dessas três funções tem teste próprio (fatia 2), mas a **fiação** delas dentro dessa função só foi vista no código.
- **A aparência**: cores, espaçamento e a etiqueta "Em uso" não têm teste; **nenhuma tela foi aberta num aparelho** nesta fatia.
- **As traduções em pt, en e es das 40 chaves novas são minhas e não foram revisadas por um falante nativo**; elas entram na fila da revisão nativa (item de l10n em `docs/PENDING.md`). O pt-PT só foi conferido pelo `check_arb.py`.
- **O formato da data** é o do idioma do aparelho (`MaterialLocalizations`); não há teste por idioma.
- **O relógio de 10 segundos da barra** (`persist: false`) não é esperado por nenhum teste: o que se prova é que a barra existe, que o botão faz o que diz e que a barra **não se repete** depois do aviso.
- **A leitura em celular**: a tela lista pela ponte sem abrir o texto das revisões, então o custo medido na fatia 2 (a leitura da biblioteca com histórico) é o que vale; não foi medido num aparelho.

### Fatia 4, a banda (2026-12-15)

Feita em três camadas: o núcleo (`SongBundle::receber_da_banda`, `Historico::limitar_pendentes`), a ponte (`receber_cifra_da_banda` e `manter_revisao_da_cifra`, em `crates/kentron_ffi/src/revisoes.rs`) e o app (o envio com `hash` e `pai`, o aplicador de cifras, o diálogo de decidir, a oferta de enviar e a opção em Ajustes). Os bindings foram regerados.

**O que o músico passa a ver:**

1. **A cifra que a banda manda entra no histórico em todos os casos em que a obra ainda não tinha aquele texto**, com a origem `banda` e o **autor = a chave autenticada do par** que a mandou. **A em uso não muda por receber.** O diálogo de decidir diz **de onde a da banda partiu**: "parte da sua (uma atualização)" ou "parte de outra" (outro caminho). **Usar a da banda** move a em uso e a do músico **fica no histórico**, sem cópia; **manter a minha** não move, **grava a decisão** e a pergunta não volta, **nem depois de fechar o app**.
2. **Receber de novo o que já está no histórico não grava nada** (o histórico é comparado antes e depois; a obra não é reescrita), e o que o músico já decidiu manter fora **não volta a perguntar**.
3. **A oferta de enviar à banda acompanha a cifra em uso.** Aparece quando o músico **torna** uma cifra a em uso: a troca no aviso de gravar (quando há banda), o **Usar a gerada**, a obra que só tinha gravação e ganhou a cifra, a primeira cifra gerada e a cifra gerada na importação de áudio. **Não** aparece quando a cifra colada é igual à que já está em uso, nem quando a gerada fica ao lado.
4. **Ajustes ganha "Cifras da banda"** com a opção **aceitar sozinha a atualização** (ponto 5), **desligada por padrão**, gravada em `ajustes.json` sem apagar as outras chaves e lida a **cada recebimento**. Ligada, só a cifra que **parte da em uso** entra em uso sem perguntar (a anterior fica no histórico, com o autor); **outro caminho sempre pergunta**.

**Decisões que a ADR não tinha, tomadas para o lado de menos surpresa (o dono pode reabrir qualquer uma):**

1. **A classe é dinâmica.** Uma revisão que entrou como atualização passa a "outro caminho" se a em uso mudou depois e o pai dela já não é a em uso (a pergunta é feita contra a em uso **de agora**; o pai que vale é o que ficou gravado, não o da mensagem).
2. **Nada que a banda declara é confiado.** O hash é recalculado do texto: se o declarado não bate, o pai não vale. O pai que não tem a forma de um hash (64 hexadecimais minúsculos) ou é a própria revisão é ignorado. **Sem pai declarado a revisão fica sem pai** (nunca herda a em uso) e é "outro caminho", o que cobre o aparelho antigo que manda sem `hash` nem `pai`. O hash e o pai só viajam para **obras** e só no pedido do conteúdo, **não nas listas** (as páginas não crescem).
3. **O teto de oito pendentes por obra** (`LIMITE_DE_PENDENTES`): a ADR dizia que as recebidas ainda não decididas ficam sempre; sem um teto, um par com a chave da banda enche o disco de quem nunca decide. Passando de oito, **sai a mais antiga das pendentes** (nunca a em uso, a fixada ou a que o músico decidiu manter fora). É o preço de um limite, dito no relatório de auditoria (N-27). **Atualização 2026-12-17:** além do teto total, cada autor tem **cota de 4 pendentes** (`LIMITE_DE_PENDENTES_POR_AUTOR`); ao passar, saem as mais antigas pendentes **dele**, nunca as de outro — um par não ocupa as oito vagas nem empurra as ofertas alheias. A cota conta pendentes por `autor` (inclusive fixas, que não saem); a fixa e a em uso seguem protegidas.
4. **A obra de antes do histórico** (sem revisão em uso gravada) recebe o mesmo texto que já tem como **"já tinha" e em uso** (o texto que ela tem **é** a em uso); sem isso o app pediria para *usar* uma revisão que não existe no histórico (achado interno, N-25).
5. **A origem `banda` é só da chave do par** (N-24 fechado): os escritores comuns de cifra recusam a origem `banda`, e o autor passa por tamanho (até 128) e caractere de controle na ponte.
6. **A decisão do evento não mudou.** O evento (a agenda) segue com a comparação por texto, a cópia `-minha` e o "manter" só em memória: é o ponto 7, fora desta ADR. A ADR-0039 §5 vale para o evento; **para a obra o diálogo é o desta fatia**.

**Provas:** núcleo, `revisoes_tests.rs` com **87** testes; ponte, `kentron_ffi` com **208** testes (**17** na recepção da banda, com a ponte real e uma biblioteca temporária); no app, **853** testes verdes e 5 pulados (os mesmos `telas_retrato_test.dart`), entre eles **22 com a ponte de verdade** (`cifra_da_banda_pela_ascendencia_test.dart`) e **6 de ponta a ponta sobre o transporte cifrado** (`cifras_na_banda_test.dart`): a atualização fica retida **com o autor = a chave do líder**, o músico também manda ao líder e chega com a chave dele, usar, manter (a decisão sobrevive a um novo sincronizador), a opção ligada aceita a atualização e **outro caminho pergunta mesmo com a opção ligada**. **Mutações:** `tools/mutacoes_banda_pela_ascendencia.py` (**51** no núcleo e na ponte) e `tools/mutacoes_banda_pela_ascendencia_dart.py` (**78** no app), **todas pegas por asserção**, com o arquivo restaurado por hash e a suíte verde depois; a lista do que **não** se muta (equivalentes) está no cabeçalho de cada script. A bateria **reprovou** a primeira versão dos testes: **6 mutações escaparam no Rust** (a data da banda, o teto, que levava o que o músico já decidira manter fora, o guard do id em `manter`, e três que eram equivalentes e saíram da lista com a razão escrita) e **13 no app** (o `hash` e o `pai` que o transporte e o canal da caixa levam, que só um teste do músico mandando ao líder e um do item na âncora observam; a opção que não se lê; o texto sem cifra; o "manter" do evento; a promessa de cópia do evento; a oferta da gerada que não deu em cifra; e quatro mutações que nem compilavam e foram reescritas). Os testes foram fortalecidos e as três baterias rodadas de novo, inteiras.

**O que não está provado, e dito:**
- **O arquivo de ajustes real**: a opção chega ao aplicador por injeção nos testes de ponta a ponta; a leitura do `ajustes.json` do usuário está provada só pelos testes do auxiliar (`carregarAceitaAtualizacao`).
- **Dois ou mais aparelhos de verdade**: o transporte cifrado dos testes é o da suíte, com um líder e um músico; nenhum aparelho foi ligado nesta fatia.
- **A aparência** das telas novas e as traduções (11 chaves novas em pt, en e es, **sem revisão de nativo**; entram no item de revisão de traduções do PENDING).
- **A pendente cuja cifra a banda deixou de oferecer**: resolvido em 2026-12-18 — a tela do histórico também decide ("Manter a minha" no menu da revisão pendente, pela mesma operação `manter_revisao_da_cifra`), além do diálogo.
- **Cota por autor** e limite de obras novas por par (N-17 e N-19, já no PENDING). **N-17/N-19 fecharam em 2026-12-17 na caixa de cifras da ADR-0039** (quota por autor e limpeza ao remover o músico). **N-27/cota por autor do histórico fechou no mesmo dia:** `Historico::limitar_pendentes(limite, cota)` aplica a cota de 4 por autor antes do teto total de 8 em `SongBundle::receber_da_banda`; testes cobrem cota, teto, fixa e em uso, e a mutação que desliga a cota reprova.

**Corrigido no caminho (pré-existente):** `salvarIdioma` reescrevia o `ajustes.json` só com o idioma, **apagando o sistema de notação, os acidentes e a opção nova**; passa a preservar as outras chaves (teste com os três).

### Fatia 5, o Backup (2026-12-15)

Feita em `crates/kentron_ffi/src/backup.rs` (a conferência e o índice), `crates/notation_bundle/src/bundle_store.rs` (ler e gravar o índice sem abrir as obras) e `apps/kentron_app/lib/src/stage/backup_page.dart` (a tela). Fecha os achados **N-23** e **N-22** da auditoria da fatia 2.

- **Restaurar recria o `library.json`** (N-23). Com índice legível, ele só **ganha** as obras restauradas que abrem; sem índice (aparelho novo) ou com índice ilegível, é recriado a partir das pastas que abrem; se nenhuma abriu, fica **vazio, nunca ausente**. O catálogo do backup deixa de afirmar que leva o `library.json` (não leva).
- **Cada obra do `.zip` é conferida antes de escrever** (N-22), **como vai ficar** (o que o aparelho já tem, com o que entra por cima, numa pasta temporária). A que o núcleo não abriria **não é escrita** e é dita; as outras entram. Uma obra ruim não derruba mais a leitura da biblioteca inteira.
- **A tela diz** antes de restaurar quais obras do backup o app não abriria e, depois, quantas ficaram de fora e quantas obras do aparelho não abrem e saíram do índice. Sem recusa, **não inventa aviso**. Três chaves novas em pt, en e es.
- **Provas:** testes com a ponte de verdade (restaurar num aparelho novo e a biblioteca abre **com o histórico**), `tools/mutacoes_backup_e_indice.py` com **26** mutações pegas por asserção, e a bateria do app (`tools/mutacoes_banda_pela_ascendencia_dart.py`) cobre os três avisos da tela.
- **Não provado:** nenhum backup **vindo de fora** (de outra pessoa ou de outro aparelho) foi usado; os testes montam os seus `.zip`. As três chaves novas não têm revisão nativa.

## Alternativas rejeitadas

- **Copiar a obra para cada variante** (o que a cópia `<id>-minha` faz hoje): polui a biblioteca, não diz de qual cifra a cópia veio e **se confunde com a versão da ADR-0025**, que é outra coisa.
- **Guardar só a gravação anterior (um nível de "desfazer")**: não resolve a banda (não dá ancestralidade) nem a cifra gerada (a segunda gravação apaga a primeira).
- **Decidir pelo mais recente (data)**: com 7 ou 8 aparelhos sem relógio comum, "o mais recente" perde trabalho em silêncio.
- **Um sistema de controle de versão completo, com mesclagem**: a mesclagem de acordes e letra é um problema próprio, e a banda não pede isso; as duas revisões lado a lado e uma escolha bastam. Pode ser uma ADR futura.
- **Um tipo de dados que se mescla sozinho (CRDT) sobre o texto**: resolve o que ninguém pediu e esconde do músico a escolha que ele quer fazer.

## Consequências

**Ganhos**
- Colar sobre uma obra que existe e gerar cifra **deixam de perder** o que havia; voltar é um toque.
- A banda **passa a saber** se o que chegou é uma atualização ou outro caminho, e receber nunca perde nada.
- O "manter a minha" e a cópia `<id>-minha` saem do desenho **da obra**, e o limite do PENDING sobre o "manter a minha" só segue valendo para o **evento** (ponto 7).
- O `song.cho` segue sendo a fonte de quem lê, então leitor, projeção e exportação não mudam.

**Custos, sem esconder o lado ruim**
- **O esquema vai a 4, e não há volta**: um app antigo recusa a obra nova, e voltar de versão do app perde o histórico.
- **O envio ganha dois campos** e o aparelho precisa tratar quem não os manda.
- **Mais código no núcleo e na ponte**: os cinco escritores mudam de forma, o que reabre o que foi provado hoje (as provas existentes passam a cobrir também o caminho novo).
- **Mais telas** (a lista de revisões) e mais coisa para o músico entender; o risco é a lista virar ruído se o corte de 20 e as origens não forem claros.
- **Espaço**: pequeno pela estimativa, mas a estimativa não é medida.
- **Privacidade dentro da banda**: mostrar o autor da revisão diz a todos quem mexeu em quê (ponto 6).

## Referências

- Pedido do dono, 2026-12-15: "Precisamos de um método de versionamento de cifras", citando os dois itens do [PENDING](../PENDING.md): a cifra colada com título que já existe e a cifra gerada da análise de áudio.
- Medido: `crates/kentron_ffi/src/bridge.rs` (`salvar_na_biblioteca`, `salvar_cifra_texto`, `salvar_cifra_da_analise`, `salvar_musicxml_na_biblioteca`, `editar_obra`); `apps/kentron_app/lib/src/stage/cifras_recebidas.dart` (a comparação por texto igual); `crates/notation_bundle/src/bundle_store.rs` (esquema 3, inventário e cadeia de migração).
- [ADR-0039](0039-enviar-a-cifra-a-banda.md) §5 e o [PENDING](../PENDING.md): os limites do "manter a minha" e da cópia, que esta ADR dissolve.

**Atualização 2026-12-18 — (a), (d) e (g) (por decisão do dono):** (a) a tela do histórico ganhou **Manter a minha** para a revisão pendente (`RevisoesDaCifraPage` → `manter_revisao_da_cifra`), com chaves novas em pt/en/es e testes de tela, ponte e E2E real em aparelhos virtuais; a revisão sai da pendência sem trocar a em uso e continua no histórico. (d) "aceitar sozinha a atualização" foi **reavaliado e mantido**: a ADR-0039 (ponto 4) aceitou que qualquer membro envia cifra à banda e a E-006/ADR-0038 ainda não definiu um papel de remetente; a opção segue do músico, desligada por padrão, só para atualização que declara como pai a em uso, e a anterior fica no histórico; restringir a um papel quando a tabela existir fica registrado como N-26. (g) em **emulador Android 16 (API 36)** e **simulador iOS 27.2 (iPhone 18 Pro)**: E2E real do histórico com ponte Rust e capturas das telas novas (`revisoes-01-lista`, `revisoes-02-menu-pendente`, `revisoes-03-mantida`), **11/11** testes de plataforma em cada aparelho virtual e `mesh_duas_pontas` broadcast nos dois; dispositivos encerrados por `scripts/encerrar-dispositivos.sh`. A prova em **aparelhos físicos** e entre dois aparelhos numa LAN real continua aberta (N-4/D2).

**Atualização 2026-12-17 — (h) corte/ordem fechado:** `save_bundle` grava um manifesto intermediário quando a gravação poda a revisão que era a em uso: ele ainda declara a revisão podada e seu arquivo (que continua em disco até a limpeza final), depois escreve o `song.cho` e só então o manifesto final. Um corte no intermediário deixa o texto antigo reconhecido no histórico; um corte depois do `song.cho` deixa o texto novo reconhecido; nenhum ponto deixa a leitura recusar a obra. Testes de unidade em `bundle_store.rs` simulam os três cortes e a mutação que desliga o intermediário reprova os dois primeiros. Segue aberto só o custo de abrir uma biblioteca com histórico num celular.
- [E-012 — Banda: membros, funções, liderança e compartilhamento](../epics/E-012-banda-membros-funcoes-lideranca-e-compartilhamento.md) — vínculo criado na triagem do PENDING de 2026-12-19.
