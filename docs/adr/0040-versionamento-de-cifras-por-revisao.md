# ADR-0040: Versionamento de cifras: cada gravação da cifra é uma revisão que fica, e a obra aponta qual está em uso

**Status**: **Aceito** pelo dono em 2026-12-15 ("ADR-0040 aceita, siga as recomendações"): vale a redação, e os sete pontos ficam **decididos como recomendados**. Proposto no mesmo dia, a pedido do dono ("Precisamos de um método de versionamento de cifras"), que citou dois itens abertos do PENDING: a cifra colada com título que já existe e a cifra gerada da análise de áudio. **Nada foi implementado.**
**Data**: 2026-12-15
**Repositório(s) afetado(s)**: kentron-music
**Épico**: [E-006 · Palco conectado](../epics/E-006-palco-conectado.md) (F5.1, o conteúdo do evento)
**Relaciona-se com:** [ADR-0006](0006-song-bundle-v1.md) (o bundle e o manifesto como inventário), [ADR-0025](0025-vinculo-audio-obra.md) (a **versão** é a manifestação musical: gravação, arranjo, tom; esta ADR usa outra palavra de propósito, ver ponto 1), [ADR-0034](0034-backup-restauracao-e-agenda-no-calendario.md) (o Backup leva o diretório da obra) e [ADR-0039](0039-enviar-a-cifra-a-banda.md) (a cifra que chega e difere da do músico fica retida).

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
- A **cópia `<id>-minha` deixa de ser criada** nas decisões novas (as cópias já feitas seguem como obras comuns). O diálogo de decidir da ADR-0039 §5 continua, mostrando as duas revisões lado a lado, com o caso (b) já destacado como atualização.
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
7. **Evento e agenda** (a mesma ideia para o evento que a banda recebe, hoje também retido por texto igual): fica **fora desta ADR** e pode ganhar a sua depois.

## Fatias (a 1 feita em 2026-12-15; as outras quatro, não)

1. **Núcleo (Rust, `notation_bundle`), feita**: o modelo da revisão, o esquema 4 com a migração, a operação única de gravar, o inventário declarando `revisoes/`, provas negativas e mutações.
2. **Ponte e escritores**: os cinco escritores passam pela operação única; funções para listar, comparar e voltar; bindings regerados.
3. **Telas**: a lista de revisões da obra (quem, quando, origem), o aviso ao colar sobre obra que existe, a adoção da cifra gerada.
4. **Banda**: `hash` e `pai` no envio, a decisão por ancestralidade no lugar da cópia, o "manter a minha" gravado, a oferta acompanhando a atual.
5. **Backup**: o teste de que o `.zip` leva e devolve o histórico.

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
- **A leitura da biblioteca agora abre até 20 arquivos por obra**, além dos de hoje. Não foi medido o custo com uma biblioteca grande; fica para a fatia 2, que liga isso ao app.
- A ordem de gravação e a escolha de gravar o `song.cho` antes do manifesto numa obra nova **não são provadas por mutação** (trocá-las não muda nenhum resultado sem um corte no meio da escrita, e nenhum teste corta a escrita). O que se prova é a outra metade, a leitura que se recupera do corte.
- O "texto canônico" depende de `chordpro::write` dar o mesmo texto ao ler o que escreveu; isso é conferido nas fixtures de ChordPro do repositório (cinco arquivos), não em todo texto possível.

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
- O "manter a minha" e a cópia `<id>-minha` saem do desenho, e o limite do PENDING sobre o "manter a minha" deixa de existir.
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
