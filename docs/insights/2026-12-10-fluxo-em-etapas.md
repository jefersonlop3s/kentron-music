# Telas em etapas, não em rolagem (decisão do dono, 2026-12-10)

> *"Gostaria que as telas não fossem de rolagem, mas de etapas… como um onboard
> guiado."* Exceção declarada: **cifra** e **transmissão de letra**.

## 1. O princípio

Rolagem **esconde** o que vem depois. Numa tela que decide o destino da música
(importar, separar, transcrever, cifrar), esconder o próximo passo é o mesmo que
não dizer onde se está. A tela vira **uma etapa por vez**, com o caminho visível
no topo — e a seguinte **só abre** quando a anterior dá certo.

Isso não é estética: é o mesmo critério que o app já usa no motor — **não seguir
sem a precondição**. A etapa é o contrato.

## 2. O fluxo da importação (o mapa)

| # | etapa | o que resolve | abre a próxima quando |
|---|---|---|---|
| 1 | **Arquivo** | escolher o áudio; compasso manual (opcional) | o motor devolve `resumo` (análise concluída) |
| 2 | **Separação** | baixar o separador (se falta) e separar em stems | os 5 stems existem **e** o agrupamento passou o portão |
| 3 | **Letra** | inserir a letra **ou** transcrever (LLM) **ou** as duas e conferir | há letra com aderência medida (ou o dono declara "sem letra") |
| 4 | **Cifra** | conferir a cifra, o tom, o compasso e os acordes | o dono confirma ("ok") |
| 5 | **Pronto** | biblioteca + **Estudo** | — (é o fim; os botões levam ao estudo e à edição) |

A etapa **5** é a que o dono descreveu: *"habilitei a visualização e edição de
algum dado e o botão estudo que leva para a tela de estudos com o player, as
stems prontas e a cifra em modo simples e avançado"*.

## 3. As travas (o que cada etapa exige)

- **2 não abre com análise falhada** — e a falha fica na etapa 1, com "tentar de
  novo" (o `AreaDeErro` com detalhe recolhido, já entregue).
- **3 não abre sem stems**: separar é o que dá sentido à conferência de letra
  (a aderência letra × áudio usa o stem de voz).
- **4 não abre sem letra decidida**: sem letra, a cifra sai sem sílaba — e é
  melhor o dono saber disso **antes** de salvar do que depois.
- **5 não abre sem confirmação explícita**: "salvar" é ato do dono, não do fluxo.

## 4. O que já existe e o que falta

**Existe:** a análise com progresso; os pesos do separador com download; a
separação e o agrupamento com portão; a transcrição experimental e o gate vocal;
a cifra com modo avançado; o estudo com player. **O que falta é o invólucro**: as
etapas e as travas.

**Entregue nesta rodada:** o widget `PassosDeFluxo` (cabeçalho com o caminho,
corpo da etapa, rodapé com **Voltar/Continuar** e `podeAvancar`), com teste que
prova a trava — *etapa incompleta não avança*.

**Próximo incremento:** mover as seções da importação para dentro das etapas
1–5, uma a uma, mantendo os testes do motor verdes a cada passo. A importação
tem ~2.000 linhas e a ponte está sob teste: **não se move tudo de uma vez** — a
etapa que quebrar tem de ser visível na hora.

## 5. As outras telas

- **Biblioteca, agenda, ajustes, início**: passam a **páginas de etapa** quando o
  conteúdo passar de uma dobra (a agenda com muitos eventos, por exemplo). O
  mesmo `PassosDeFluxo` serve; a diferença é que não há trava — é paginação.
- **Cifra e transmissão de letra** ficam como estão, por decisão do dono: cifra
  **é** rolagem (a música inteira), e a letra se lê acompanhando o áudio.

## 6. Voltar para revisão (pedido do dono, 2026-12-10)

Avançar **não apaga** o que veio antes: `PassosDeFluxo` já recebe `aoVoltar`, e a
tela guarda o estado de cada etapa (arquivo escolhido, análise, stems, letra). O
"Voltar" leva à etapa anterior **com o conteúdo dela preservado** — revisar é
parte do fluxo, não um recomeço. A única etapa sem volta é a 1 (não há para onde).

## 7. Biblioteca: ordenação (pedido do dono, 2026-12-10)

`ordem_da_biblioteca.dart` + menu de ordenação na barra:

- **artista** (desempate por título), **música**, **tom original**, **andamento**
  (numérico, não texto), **compasso** e **ensaio** (artista → tom → andamento →
  compasso → título).
- **Obra sem tom/andamento/compasso vai para o fim** em toda ordem — obra
  incompleta não pode abrir a lista.
- **"Tom na banda" não existe no modelo da biblioteca**: o tom da banda vive na
  **execução da agenda** (`ExecucaoAgenda.tom`), que é por evento. A ordem por tom
  usa o **original**, e isso está dito no código e na tela — em vez de inventar um
  campo que ninguém preenche.

7 testes provam as ordens, incluindo "não altera a lista original" e o
desempate do ensaio.
