# ADR-0056: Início como painel — widgets da Biblioteca e da Agenda com acervo

**Status**: **Aceito pelo dono em 2026-12-18** ("A página inicial, quando houver biblioteca, agendas, devem mostrar widgets destes e não apenas o botão importar áudio"). Implementado. Sem dependências novas.
**Emenda 1 (decisão do dono, 2026-12-25):** *"Sim, bacana e traz informações relevantes"*. **(a) §4:** com evento nos próximos sete dias, o app abre no Início; fora disso, continua abrindo na Biblioteca quando há acervo. **(b) §1:** o toque numa música ou num evento abre aquela música ou aquele evento, e não a lista. **(c) §1:** as músicas do Início passam a ser as últimas abertas. E-016, F3.7.
**Data**: 2026-12-18
**Repositório(s) afetado(s)**: kentron-music
**Relaciona-se com**: [ADR-0024](0024-previa-de-telas-em-mock.md) (identidade visual/kit), [ADR-0054](0054-importacao-em-cinco-etapas.md) (importação em etapas) e [E-004](../epics/E-004-previa-navegavel-das-telas.md).

## Contexto

A `HomePage` mostrava só a saudação e o cartão **Importar áudio** — mesmo com obras na biblioteca e eventos na agenda, porque o `main()` abre direto na `LibraryPage` quando há acervo e a Início só era vista pelo menu "Início". O músico que voltava à Início não via nada do próprio acervo nem do próximo culto; a tela parecia de primeiro uso sempre.

## Decisão

1. **`HomePage` vira stateful e lê o acervo e a agenda** no `initState`, com duas leituras independentes e injetáveis (`carregarBiblioteca = listarBiblioteca`, `carregarAgenda = listarAgenda`, `diretorioBase = bibliotecaDir()`):
   - **Biblioteca** (quando há obras): seção do kit com a contagem (`setlistSongCount`), cartão com até **3 obras** (monograma, título, artista · BPM · tom, marca de áudio) e botão **Abrir biblioteca** (`home-abrir-biblioteca`).
   - **Agenda** (quando há eventos): seção com contagem (`homeAgendaSummary`), cartão com até **2 eventos** (data `dd/MM` em bloco mono, nome, etiquetas de tipo e `n músicas`, nomes dos participantes) e botão **Abrir agenda** (`home-abrir-agenda`).
   - Tocar uma obra ou evento leva à tela respectiva; os construtores `abrirBiblioteca`/`abrirAgenda`/`abrirImportar` são injetáveis para os testes.
2. **Dois desenhos:** sem dados, a Início mantém exatamente o herói atual (marca, saudação, lead e cartão destacado de Importar áudio); **com dados** (ou erro), compacta para uma saudação em `titleLarge` + **Importar áudio** como `OutlinedButton.icon`, deixando os widgets da Biblioteca e da Agenda caberem na tela do celular (retrato 390×844).
3. **Fail-loud por seção:** falha ao ler a biblioteca ou a agenda aparece num cartão próprio (`home-erro-biblioteca`/`home-erro-agenda`) com a mensagem e o motivo, mantendo a outra seção e um botão **Tentar novamente** (`comumTentarNovamente`) que refaz as duas leituras; nunca vira "vazio" silencioso. O estado vazio só aparece quando a leitura realmente devolve lista vazia.
4. **Textos no ARB** pt/en/es: `homeLibraryLoadFailed`, `homeAgendaLoadFailed`, `homeLibraryOpen`, `homeAgendaOpen`, `homeAgendaSummary` (plural por `n`); a Início reutiliza `homeWelcome`, `audioImportTitle`, `navLibrary`, `navAgenda`, `setlistSongCount`, `libraryHasAudio`, `comumTentarNovamente`. `main.dart` continua abrindo a Biblioteca quando há acervo (decisão anterior mantida); a Início é o painel alcançado pelo menu.

## Consequências

**Ganhos**

- A Início deixa de ser só a tela de primeiro uso: com acervo/agenda mostra o que existe (3 obras e 2 eventos mais a contagem total), com navegação direta.
- O estado vazio permanece idêntico (e o golden `tela_inicio.png` não mudou); o novo golden `tela_inicio_dados.png` registra o painel em 390×844.
- Falha de leitura é visível e recuperável por seção, sem esconder o que a outra leitura trouxe.

**Custos e limites declarados**

- O painel é um **resumo**: até 3 obras e 2 eventos; o restante fica nas telas completas (biblioteca/agenda). Não há filtro/ordenação na Início.
- As listas são lidas de novo cada vez que a Início é aberta (sem cache/stream entre telas); não há "puxar para atualizar" explícito (o botão Tentar novamente cobre a falha).
- Os carregadores padrão usam o núcleo (`listarBiblioteca`/`listarAgenda`); no **web** o `std::fs` do wasm não existe, então a Início web mostra os cartões de falha com "Tentar novamente" (limite do alvo web já registrado na ADR-0055/PENDING).
- O leitor não abre direto de uma obra da Início — a obra/evento leva à Biblioteca/Agenda (que já têm o fluxo de abrir).
- Físicos/LAN seguem em N-4/D2.

## Validação exigida (e feita)

- **Widget (`home_page_test.dart`, 5):** vazio mantém saudação e Importar áudio sem seções; com 4 obras e 3 eventos mostra contagens (`4 músicas`, `3 eventos`), até 3 obras e 2 eventos, detalhes (artista·BPM·tom, data dd/MM, tipo, músicas, participantes) e o Importar áudio secundário abre a tela injetada; só biblioteca não mostra agenda; tocar obra/botão de agenda abre as telas injetadas; erro de leitura mostra o cartão com motivo, preserva a agenda e **Tentar novamente** recarrega e limpa o erro.
- **Retratos:** `tela_inicio.png` inalterado (loaders vazios injetados no harness); novo `tela_inicio_dados.png` em 390×844 gerado com `--update-goldens` e reproduzido sem update.
- **Regressão:** `widget_test.dart` (saudação/idioma/menu) e os 54 testes de conteúdo da importação verdes; `flutter analyze` limpo; `scripts/ci-local.sh` completo.
- **Mutações:** trocar o limite de 3 obras por 4 reprova (`home-obra-d` apareceria); trocar `aoTentarNovamente` por vazio reprova o teste de falha/retry; o golden `tela_inicio_dados.png` cobre o desenho do painel.

## Referências

- [ADR-0024](0024-previa-de-telas-em-mock.md) · [ADR-0054](0054-importacao-em-cinco-etapas.md) · [ADR-0055](0055-wasm-web-sem-ort-e-sem-disco.md) · [E-004](../epics/E-004-previa-navegavel-das-telas.md)
- [Insight da execução](../insights/2026-12-18-inicio-com-widgets-da-biblioteca-e-agenda.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
- [E-016 — Experiência de uso](../epics/E-016-experiencia-de-uso.md) — a resposta 2 do dono virou a emenda 1 (abrir no Início perto de um evento; o toque do §1). Vínculo de 2026-12-25.
