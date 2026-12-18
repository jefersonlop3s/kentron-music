# Início com os widgets da Biblioteca e da Agenda

**Data:** 2026-12-18. **Pedido do dono:** "A página inicial, quando houver biblioteca, agendas, devem mostrar widgets destes e não apenas o botão importar áudio."

## O que entrou (ADR-0056)

- `HomePage` virou `StatefulWidget` e carrega, por injeção, `listarBiblioteca` e `listarAgenda` (defaults do núcleo; `diretorioBase` injetável).
- **Com dados**, a Início vira painel: saudação compacta + **Importar áudio** como `OutlinedButton.icon`; seção **Biblioteca** com contagem (`4 músicas`), cartão com até 3 obras (monograma, título, artista · BPM · tom, marca de áudio) e botão **Abrir biblioteca** (`home-abrir-biblioteca`); seção **Agenda** com contagem (`3 eventos`), cartão com até 2 eventos (data `dd/MM`, nome, tipo, `n músicas`, participantes) e botão **Abrir agenda** (`home-abrir-agenda`). Tocar uma obra/evento abre a tela correspondente.
- **Sem dados**, o herói e o cartão de Importar áudio continuam idênticos.
- **Falha de leitura é fail-loud por seção:** cartão `home-erro-biblioteca`/`home-erro-agenda` com a mensagem e o motivo, mantendo a outra seção, e **Tentar novamente** que refaz as leituras; lista vazia só aparece quando a leitura devolveu vazia.
- ARBs novos pt/en/es: `homeLibraryLoadFailed`, `homeAgendaLoadFailed`, `homeLibraryOpen`, `homeAgendaOpen`, `homeAgendaSummary` (plural `n`).

## Provas

- `home_page_test.dart` (5): vazio; com 4 obras/3 eventos (contagens, limites de 3/2, detalhes, importar secundário); só biblioteca; navegação para telas injetadas; erro com retry recuperando.
- Retratos: `tela_inicio.png` inalterado; novo `tela_inicio_dados.png` em 390×844 (painel com Biblioteca e Agenda) reproduzido sem update.
- `widget_test.dart` (idioma/saudação/menu) verde; `flutter analyze` limpo; Flutter **958 verdes (6 pulados)**; `scripts/ci-local.sh` verde; `scripts/e2e-web.sh` verde.
- Mutações: 3→4 obras no resumo reprova; retry vazio reprova; golden do painel cobre o desenho.

## Limites

- Resumo: só 3 obras e 2 eventos; o resto nas telas completas; sem filtro/ordenação na Início.
- Releitura a cada abertura (sem cache/stream); sem pull-to-refresh.
- No **web** (sem `std::fs` no wasm), a Início mostra os cartões de falha com Tentar novamente — limite do alvo web (ADR-0055).
- `main.dart` continua abrindo a Biblioteca quando há acervo (decisão anterior mantida); a Início é o painel pelo menu.

## Referências

- [ADR-0056](../adr/0056-inicio-com-widgets-da-biblioteca-e-agenda.md) · [ADR-0055](../adr/0055-wasm-web-sem-ort-e-sem-disco.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
