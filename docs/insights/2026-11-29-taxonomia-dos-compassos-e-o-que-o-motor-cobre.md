# A taxonomia dos oito compassos — e o que o motor cobre de cada um

**Data:** 2026-11-29 · **Escopo:** o dono trouxe a **taxonomia acadêmica completa** dos compassos (simples, compostos, mistos, alternados, correspondentes, fracionários, irracionais, amétricos) e ela abre a pergunta que interessa a esta casa: **o que o motor mede, o que a cifra grafa, e o que nenhum dos dois cobre ainda**.
**Fontes (as que o dono trouxe):** Bohumil Med, *Teoria da Música* (a referência em português) · Ettore Pozzoli, *Guia Teórico-Prático* · *Revista Musica Theorica* (TeMA), *A racionalidade das métricas irracionais* · Elaine Gould, *Behind Bars* · Henry Cowell, *New Musical Resources* (1930) · Kurt Stone, *Music Notation in the Twentieth Century*.

## A tabela, com o estado do Kentron em cada linha

| categoria | como funciona | a cifra grafa? | o motor mede? |
|---|---|---|---|
| **Simples** | o tempo divide em 2 (1 a 4 tempos) | **sim** — `metro_valido` aceita `2/4/8/16/32` (`1/4`…`4/4`, `2/2`, `3/8`) | **sim** — `COMPASSOS = [2, 3, 4, 5]` |
| **Compostos** | o tempo divide em 3 (6, 9, 12) | **sim** (`6/8`, `9/8`, `12/8`) | **sim** — pelo par `(3 batidas, dobra em dois)` = `6/8` |
| **Mistos / irregulares** | tempos de tamanhos diferentes (aditivos) | **sim** (`5/4`, `7/8`) | **5 sim** (entregue 2026-11-29, **pela harmonia**, sem bateria); **7 não** — tentado e reprovado na medida (piorou o 5: margem 0,070 → 0,024) |
| **Alternados** | a fórmula muda de compasso a compasso | **sim** (a diretiva é por cifra) | **não** — o motor publica **uma grade por música**; é a etapa do **metro por seção** (as `sections` já existem) |
| **Correspondentes** | pares simples/composto com a mesma barra (`2/4` e `6/8`) | **sim** | **é a decisão que o motor justamente NÃO toma**: ele dá as duas leituras e o músico escolhe — o nome erra 7 de 8 no gabarito |
| **Fracionários** | numerador misto (`2½/4`, `3½/8`) | **não** — recusado **com a razão** | **não se aplica**: o áudio não "contém" 2½/4 — é escolha de notação |
| **Irracionais** | denominador não diádico (`3/10`, `2/5`, `7/12`, `5/6`) | **não** — recusado **nomeando o sistema** (Cowell) | **não se aplica** (idem) |
| **Amétricos** | sem barras, guiado pelo fraseado | **sim** — não se declara `{time: …}` | **sim** — e é o `indeterminado` (`batidas = 0`), que o motor já usa em vez de inventar grade |

## O que isso decidiu (2026-11-29)

1. **A fronteira do produto ficou explícita — e agora está no código.** O `metro_valido` recusa o **fracionário** e o **irracional** *dizendo onde eles existem*. Antes a mensagem dizia *"`7/5` não existe"*, o que é **falso**: ele existe, no **sistema de Cowell**. Correção do dono, aceita e registrada.
2. **O motor mede o SOM; a notação é do músico.** Compasso fracionário e irracional não são coisas que o áudio "tenha" — são **grafias** de uma relação de duração. O motor entrega a **grade em segundos** (`compasso_s`, o invariante) e a contagem; o denominador é decisão de quem lê — e é por isso que ele vai como sugestão, nunca como `time`.
3. **Três lacunas nomeadas, agora com o nome da taxonomia:** **alternados** (o metro muda dentro da música — a etapa "metro por seção"); **mistos com 7** (reprovado na medida; pede leitura própria, não lista maior); e **o nível** — que não é da taxonomia, mas estraga todas as linhas acima quando erra (78% das faixas medidas).

## O que os exemplos do dono fixam como caso de aceite

- **Mistos/aditivos:** *Take Five* (5/4 — **o caso guardado**, com o link no ROADMAP), *Money* (7/4), *Unsquare Dance* (7/4), *A Sagração da Primavera* (alternância constante de fórmulas — o caso **alternado**).
- **Irracionais/fracionários:** Cowell (quartetos e estudos), **Thomas Adès** (*Traced Overhead*, com `2/6` e `9/10`), **Brian Ferneyhough** (`3/10`, `5/12`, `7/20`).
