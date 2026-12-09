# Guia de cifras avançadas × nosso motor (2026-12-08)

**Material:** [o guia](2026-12-08-guia-de-cifras-avancadas-fonte.md) (salvo aqui para leitura). Ele compara os
formatos (ChordPro, Nashville, lead sheet, iReal, MusicXML) e propõe uma
**convenção híbrida** de chart de estúdio: andamento, compasso, *feel*, seções com
**energia/dinâmica/instrumentação**, e ataques (`^` push, `>` acento, `<>` let
ring, `X` stop), além de um **JSON indexado por tempo** (compasso/tempo decimal +
eventos).

## O que já temos (e é melhor que o guia em dois pontos)

- **Acorde na sílaba**: nosso `ChordPlacement` é `{ position, chord }` dentro da
  linha — exatamente o `[Am]Pa-la-vra` do ChordPro. O guia propõe o mesmo, e nós
  já renderizamos (skill `cifra-acorde-por-silaba`).
- **Metadados** (`{key}`, `{tempo}`, `{time}`, `{comment}`) no parser ChordPro.
- **Validação de compasso**: o guia aceita qualquer `{time}`; o nosso **recusa**
  `{time: 7/5}` com a razão (o denominador é figura de nota) — melhor que o guia.
- **Seções** com papel legível (`sheet::montar`) e a análise de estrutura,
  dinâmica e energia que o guia só **escreve à mão**.

## O que nos falta (e o guia nomeia bem)

1. **Articulação do acorde** — `push` (antecipação), `acento`, `let ring`,
   `stop`. Hoje o acorde é só `{posição, texto}`. É a lacuna mais concreta: o
   motor **mede** onsets e ataques, mas a cifra **não carrega** o que ele sabe.
2. **Energia/dinâmica/instrumentação por seção** — o guia usa `Energia: 3/5 (mf)`
   + `active/tacet`; nós analisamos dinâmica (EBU R128) e estrutura, mas não
   escrevemos isso na cifra.
3. **JSON indexado por tempo** (compasso + tempo decimal + eventos) — para
   sincronizar cifra × áudio. O nosso `sheet`/`report` tem compassos; falta a
   **exportação** de uma linha do tempo de eventos.

## O que adotar (prioridade)

| adoção | onde toca | custo | ganho |
|---|---|---|---|
| **`articulacao` no evento de acorde** (`normal/push/acento/let_ring/stop`) | `ChordPlacement`/`Song` + renderer | pequeno | a cifra passa a mostrar o que o motor mede (onset × cabeça do compasso) |
| **Seção com energia + dinâmica + instrumentação** | `Section` + `sheet::montar` | pequeno | o chart fica completo para o palco; a análise já tem os números |
| **Exportação JSON (linha do tempo)** | `sheet`/`report` | médio | sincronia cifra × áudio e avaliação automática |

**O que não adotar:** o **texto híbrido** como modelo de dados — o próprio guia
admite que não é parseável. O caminho é ChordPro (entrada) + JSON (máquina).

**O que o guia revela sobre o motor:** a cifra hoje é **harmonia + sílaba**; não é
**chart**. E o motor tem o ingrediente que falta (onsets, ataques, dinâmica,
seções) — o que falta é o **contrato de dados** para carregar isso.

## Ação recomendada (independente da pesquisa de áudio)

Implementar a **articulação no evento** e a **seção com energia/dinâmica** — os
dois pequenos — e deixar o JSON para quando houver consumo (sincronia/avaliação).
Nada disso depende dos papers nem do separador: pode rodar em paralelo.

## Implementado (2026-12-08): o parser aceita as marcas

O parser ChordPro passou a **limpar a articulação** antes de validar o acorde:
`[^Em7]` → `Em7` (push), `[>G]` → `G` (acento), `[Am9<>]` → `Am9` (let ring),
`[X]` → stop (não vira acorde). Sem isso, `[^Em7]` **não era acorde** — o `^`
não estava no charset e a linha virava nome de seção (o caso irmão do
`[Bb][C][F]` do E2E de 2026-12-06). Testes `articulacao_nao_quebra_a_cifra` e
`stop_nao_vira_acorde`.

**Agora é guardada (2026-12-09).** O `ChordPlacement` passou a carregar
`articulacao: Option<Articulacao>` (`Push`, `Acento`, `LetRing`), e o parser
preenche: `[^Em7]` → `Push`, `[>G]` → `Acento`, `[Am9<>]` → `LetRing`. O writer
**devolve a marca**, então o arquivo do usuário não perde mais `^`, `>` e `<>`
ao reabrir — antes era perda silenciosa no round-trip. A transposição também
**preserva** a articulação (ela recria cada acorde; antes zerava o campo).
Testes: `articulacao_e_guardada_e_escrita_de_volta`,
`acorde_sem_marca_continua_sem_articulacao`, `transpor_preserva_a_articulacao`.

**O que continua de fora:** a cifra **renderizada pelo app** nasce da análise
(tempo + acorde), não de um ChordPro importado — ela não tem como mostrar uma
articulação que ninguém anotou. Mostrar a marca na tela vale quando houver
importação de ChordPro com edição; aí o modelo do `sheet` precisa carregá-la.
Energia/dinâmica por seção continua pendente.
(`articulacao` no evento, + energia/instrumentação por seção) é o próximo passo.
