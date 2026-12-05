# Textura é eixo, não classe — a fração percussiva mede (Spearman 0,95)

**Data:** 2026-12-04 · **Material:** 14 faixas do repertório, **rotuladas pelo dono**
(`tools/bench/verdade_textura.json`) · **Medida:** energia **percussiva** ÷ (percussiva +
harmônica) pelo HPSS, 60 s no meio da faixa.

## O que o dono disse (e mudou o desenho)

Quatro definições de textura já tinham sido medidas e reprovadas: trecho de acorde
(correlação **0,74 com o BPM**), subida de energia (não reproduzia a referência),
começo de nota com 10–90% (quase nada media) e inclinação (não ordenava). O erro
de desenho era tratar textura como **classe**.

O dono, ao rotular, foi explícito: *"blues muitas vezes não tem como ser só um
rótulo"*, *"G e S"*, *"A, porém QUASE S"*. Textura é **eixo**: uma peça tem golpes
e sustentação ao mesmo tempo. A mediana de ataque esconde isso; a **proporção de
energia percussiva** não.

## A medida que funcionou

HPSS (mediana no tempo × na frequência) sobre 60 s do meio de cada faixa:
`percussiva / (percussiva + harmônica)`.

| percussiva | rótulo do dono | faixa |
|---|---|---|
| **7,2%** | S+A | Vem Habitar |
| 10,2% | S+A | Há Beleza |
| 11,4% | A | The Great Flood |
| 11,6% | S+A | Vem Me Buscar |
| 11,7% | A | Stop! |
| 12,9% | A | Abraça-me |
| 13,6% | A (quase S) | Happier Times |
| 16,4% | G (bem A) | Quarryman's Lament |
| 17,4% | G+A | I Love You More… |
| 23,0% | A (com ataques fortes) | Tua Mão |
| 23,3% | G+A | Ressuscita |
| 28,0% | G | Better |
| 29,4% | G+S | Eu Sou Livre |
| **33,2%** | G | Meus Passos |

**Correlação com a escala do dono (G=2 · A=1 · S=0): Pearson 0,88 · Spearman 0,95**
(n = 14). É a primeira medida de textura desta frente que **ordena** o que a
orelha ordena.

**Cortes observados:** todas as **S** ficam abaixo de **18%**; duas das G ficam
acima de **28%**; o **A** ocupa o meio (11–23%). Com corte em 18–22%, **100%** das
S ficam abaixo e ~67% das G acima — as G "bem A" (Quarryman 16,4; I Love You 17,4)
caem do lado articulado, o que é coerente com o próprio rótulo do dono.

## Por que as anteriores falharam

As quatro mediam **eventos** (onde a energia sobe) e o ataque de um evento. Mas o
arranjo pode ser percussivo **sem** evento isolado (bateria constante) e
sustentado **com** eventos (ataques suaves sobre pads). A proporção de energia
percussiva mede o **regime**, não o evento — e é isso que o rótulo do dono descreve.

## Limites

- **60 s no meio da faixa**: uma peça que muda de textura (começa S, termina G) é
  representada pelo trecho. O certo é publicar a **fração por trecho** e a curva.
- **HPSS não é separação**: a fração é uma razão de energia, não uma fonte; prato e
  palhetada contam como percussivo mesmo quando são "textura".
- **n = 14, um ouvinte** (o dono). A escala ordinal é dele; outra pessoa pode
  ordenar diferente nos empates (A × G+A).
