# ADR-0057: Editor nativo de cifras — um componente, três entradas, a revisão como único caminho de escrita

- **Status:** **Aceito** pelo dono em 2026-12-18 ("Aceito a ADR-0057") — pedido do dono (2026-12-15: *"precisamos de editor nativo de cifras e possibilidade de correção no modo estudo e também no momento de separação de stems e geração da cifra"*) e ordem de atacar os executáveis (2026-12-18). Implementação em três fatias (editor + Biblioteca/Leitor; Estudo; geração).
- **Data:** 2026-12-18
- **Repositório(s) afetado(s):** kentron-music
- **Relaciona-se com:** [ADR-0040](0040-versionamento-de-cifras-por-revisao.md) (a revisão e o único caminho de escrita), [ADR-0043](0043-historico-de-revisoes-do-evento.md) (histórico do evento, fora desta), [ADR-0054](0054-importacao-em-cinco-etapas.md) (as cinco etapas da importação, onde nasce a cifra gerada), [ADR-0023](0023-inventario-de-telas-e-navegacao.md) (inventário de telas) e [ADR-0055](0055-wasm-web-sem-ort-e-sem-disco.md) (o alvo web não tem FS — o editor segue o alcance da Biblioteca).

**Nota de execução (2026-12-26, E-016, F4.3; não muda a decisão):** o texto canônico continua a ser a fonte, e salvar continua a criar revisão `digitada`. A tela abre nos acordes por toque; “Editar letra e partes” corrige o resto sem código; ChordPro e JSON ficam em “Mais opções”, em “Texto (avançado)”. Toda mudança se desfaz com ↶.

## Contexto

O pedido do dono tem três lugares: **(a)** editar a cifra de uma obra; **(b)** corrigir durante o Estudo, com o áudio tocando; **(c)** corrigir a cifra gerada na separação de stems/geração. Medido no código em 2026-12-18:

- **O escritor já existe e já é o único caminho.** `salvar_cifra_texto(base_dir, id, chordpro, origem)` (padrão `digitada`) passa pela operação única `gravar_a_cifra` (ADR-0040): cada gravação é uma **revisão** com hash do texto canônico, pai na atual, origem, autor e data; a anterior fica no histórico e a tela recebe `ResultadoDaCifra` (`tinhaCifra`, `revAnterior`, `emUso`) para oferecer "voltar".
- **O leitor já existe.** `carregar_da_biblioteca(base_dir, id)` devolve o **ChordPro canônico** (o texto que o núcleo escreve a partir do `Song`), e `read_song` valida e estrutura o texto para desenhar (`CifraRenderizada`).
- **O que não existe é a tela.** `LibraryPage` só **cola** um texto cru no diálogo "Adicionar cifra" e `editar_obra` mexe em metadados/tom; o `StudyPage` desenha a cifra em `CifraRenderizada` (somente leitura) enquanto o player toca; o `AudioImportPage._gerarCifra` grava a cifra gerada na hora (`origem gerada`) e oferece "usar a gerada" quando há revisão humana — mas não há como corrigir o texto antes ou depois. A cifra gerada só pode ser aceita ou deixada ao lado.
- **A regra de negócio já está decidida** (ADR-0040 §4): texto salvo pelo músico (origem `digitada`) vira a **atual**; a cifra `gerada` **nunca** troca trabalho humano sozinha; nenhuma gravação sobrescreve — todas entram no histórico.

## Decisão

1. **Um editor só, compartilhado pelas três entradas.** Componente em `lib/src/stage/editor_de_cifra.dart` (tela + controlador) que edita o **ChordPro canônico** em campo monoespaçado, com **pré-visualização desenhada** (`readSong` → `CifraRenderizada`, com atraso curto na digitação), indica o erro de sintaxe **sem apagar o texto digitado** e só habilita "Salvar" quando o texto mudou e parseia. Saída com alterações pendentes pede confirmação (descarte explícito). Sem WYSIWYG: o texto canônico é a fonte — é o que o núcleo valida e guarda; um botão opcional de inserir acorde no cursor (paleta do tom da obra) é atalho de digitação, não outro modelo.
2. **A escrita continua sendo a da ADR-0040, sem caminho paralelo.** "Salvar" chama `salvarCifraTexto(baseDir, id, chordpro)` (origem `digitada` padrão) e trata o `ResultadoDaCifra` pelo mesmo `avisoDaGravacao` já usado pelas outras telas: a revisão anterior fica guardada e há "Voltar" em um toque. Nenhuma tela escreve `song.cho`/`meta.json` direto. **Nenhuma função Rust/FFI nova é necessária**: `carregarDaBiblioteca`, `readSong` e `salvarCifraTexto` cobrem ler, validar/desenhar e gravar.
3. **As três entradas usam o mesmo componente:**
   - **(a) Biblioteca / Leitor:** na obra com cifra (`sections > 0`), o menu da obra e o leitor ganham **Editar cifra**; abre o editor com o texto atual; ao salvar, a Biblioteca recarrega e mostra o aviso da revisão (com "Voltar"); o menu da obra já tem o **histórico** (ADR-0040), que continua sendo o lugar de escolher outra revisão.
   - **(b) Estudo:** o cabeçalho fixo do `StudyPage` ganha **Editar cifra**. O editor abre como **rota empilhada** (`Navigator.push`) — o `StudyPage` continua montado, então o **player não para nem reinicia**; ao voltar com uma revisão salva, o Estudo relê a cifra (`readSong`) e reancora o acorde ativo e as chaves de rolagem na nova estrutura, mantendo a posição do áudio. Cifra sem `id` salvo não oferece edição (não há onde gravar revisão).
   - **(c) Geração na importação de áudio (stems/letra/cifra):** a pré-visualização da cifra gerada (`_cifraDetalhe`) ganha **Corrigir cifra**, que abre o mesmo editor com o texto gerado. O texto bruto continua no histórico como revisão `gerada`; salvar a correção cria a revisão **`digitada`** com o texto do músico, que vira a em uso (regra da ADR-0040 §4); o aviso e o "Voltar" são os mesmos. Sem obra salva ainda (`_gravacaoSalva == null`), "Corrigir" não aparece — a correção entra depois de a obra existir, como a gravação já funciona hoje.
4. **Fora do escopo (declarado):** WYSIWYG com arrastar acorde/sílaba, edição de MusicXML/tablatura, edição de metadados (já é `editar_obra`), edição colaborativa ao vivo (a banda continua enviando/decidindo por revisão, ADR-0039/0040) e edição no alvo web (o alvo web já está fora da Biblioteca/leitor por falta de FS, ADR-0055 — o editor nasce onde a Biblioteca existe).

## Fatias (uma entrega por vez, cada uma com prova negativa)

1. **Editor + Biblioteca/Leitor:** componente, abertura pelo menu da obra/com leitor, salvar gravando revisão `digitada`, aviso com "Voltar" e histórico; testes de widget (loader/parser/saver injetados), erro de sintaxe bloqueia o salvar sem apagar o texto, saída com alteração pendente pede confirmação, mutação (salvar sem passar por `salvarCifraTexto`/revisão) reprova.
2. **Estudo:** ação no cabeçalho, rota empilhada com o player vivo; ao salvar, relê `readSong` e reancora a cifra sem reiniciar o áudio; teste com player dublê provando que a posição/tocando permanecem, e que a cifra antiga não é sobrescrita quando o salvar falha.
3. **Geração:** "Corrigir cifra" na pré-visualização da `AudioImportPage`; teste de que a revisão `gerada` fica no histórico e a `digitada` vira a atual, e de que sem obra não aparece a ação.

## Estado da implementação (2026-12-18)

As três fatias foram entregues depois do aceite do dono ("Aceito a ADR-0057"):

1. **Editor + Biblioteca/Leitor (`77c04d2`).** `lib/src/stage/editor_de_cifra.dart`: `EditorDeCifraPage` edita o ChordPro canônico (monoespaçado), valida com parser injetável (default `read_song`), desenha a prévia (`CifraRenderizada`), bloqueia salvar com erro de sintaxe sem apagar o digitado, pede confirmação ao sair com alterações e grava por `salvarCifraTexto(origem: digitada)`; devolve `CifraEditada` (resultado + texto). A Biblioteca ganhou "Editar cifra" no menu da obra (só com `sections > 0`) e o Leitor, a ação com o mesmo nome; ambos recarregam e mostram o aviso da ADR-0040 (com "Voltar").
2. **Estudo (`89952a9`).** `StudyPage` ganhou `obraId` (passado por `abrirEstudoDaObra` e pela importação) e a ação `estudo-editar-cifra` no AppBar; o editor abre como rota empilhada (o `StudyPage` continua montado, o player não é recriado nem pausado) e, ao salvar, o Estudo relê o texto (`readSong`) e reancora acordes/chaves de linha. Sem `obraId`, a ação não aparece.
3. **Geração (`db3a83b`).** A pré-visualização da cifra gerada da `AudioImportPage` ganhou `corrigir-cifra`, que abre o editor com o texto gerado e salva pelo `salvarCifraTexto` injetado da página: a revisão `gerada` fica no histórico e a correção entra como `digitada` em uso (ADR-0040 §4); sem obra salva, a ação não aparece.

**Provas:** `flutter analyze` limpo; `./scripts/ci-local.sh` verde (**979 verdes / 6 pulados** — 11 testes novos: 4 do editor, 3 de entradas Biblioteca/Leitor, 2 do Estudo, 2 da geração, além dos 4+2+... existentes); `verificar_l10n` limpo no diff; mutações reprovam (dirty guard removido no editor; `_cifraLocal` não atualizado no Estudo; botão de corrigir exibido sem obra na importação). **Limites declarados:** o layout com teclado no celular foi medido em teste com `viewInsets` simulado (390×844, teclado 300 px) — emulador/simulador também exibem teclado virtual; aparelho físico segue pendente; os itens fora de escopo da decisão continuam fora. **Atualização (2026-12-18):** a pré-visualização do editor passou a usar o sistema de notação do Ajustes (`carregarSistema()`; parâmetro `sistema` fixa nos testes).

## Consequências

- **Ganho:** o músico deixa de ficar preso ao texto que colou ou que o motor gerou — corrige na hora, no Estudo com o áudio tocando e na geração, sempre com a revisão anterior guardada (ADR-0040) e sem tocar no núcleo. Uma implementação só atende os três pedidos, em vez de três telas de edição divergentes.
- **Custo / limites:** o editor mostra ChordPro (sintaxe `[Acorde]` e seções), não um editor visual; o texto de partida é o **canônico** escrito pelo núcleo (`carregarDaBiblioteca`), então formatação/comentários que o modelo não guarda não voltam ao reabrir; erro de parse precisa ficar visível e bloquear o salvar (sem "corrigir" o texto do usuário); no celular o teclado cobre parte da tela — a pré-visualização fica abaixo/em aba, a medir no aparelho na fatia 1.
- **Reversibilidade:** alta — o editor é UI sobre escritores já existentes; reverter uma fatia não muda o formato de dados nem o histórico.
- **Validação:** `flutter analyze`/`flutter test` (testes novos + os existentes de Biblioteca/Estudo/Importação), `verificar_l10n` no diff (strings novas nos ARBs pt/en/es), e a prova negativa de cada fatia; o histórico e o "Voltar" já têm os testes da ADR-0040.

## Referências

- [ADR-0040](0040-versionamento-de-cifras-por-revisao.md) · [ADR-0054](0054-importacao-em-cinco-etapas.md) · [ADR-0023](0023-inventario-de-telas-e-navegacao.md) · [ADR-0055](0055-wasm-web-sem-ort-e-sem-disco.md)
- [PENDING](../PENDING.md) (item "Editor nativo de cifras e correção…") · [E-005](../epics/E-005-integracao-do-motor-no-app.md) · [E-006](../epics/E-006-palco-conectado.md)
- Código medido: `crates/kentron_ffi/src/bridge.rs` (`carregar_da_biblioteca`, `salvar_cifra_texto`), `crates/kentron_ffi/src/revisoes.rs` (`gravar_a_cifra`), `apps/kentron_app/lib/src/stage/{library_page.dart,study_page.dart,audio_import_page.dart}`.
