# Acorde por sílaba: o `sheet` já posiciona; o renderer quebrava (2026-12-08)

**Status:** medido e corrigido no renderer. O `cifraComGrade` **já** põe o
acorde na sílaba (o `sheet` usa `silabas` + o tempo do acorde); o defeito era a
**exibição**.

## Medição (9 faixas, 30 s)

| faixa | acordes | acordes/palavra | acordes **dentro** da palavra | pico/subtoken | tags máx | chars máx | frase (pico) |
|---|---|---|---|---|---|---|---|
| 02 | 15 | 0,60 | 11 | 1 | 7 | 12 | 5 |
| 04 | 14 | 0,45 | 14 | 2 | 13 | 19 | 6 |
| 05 | 20 | 0,74 | 10 | 1 | 7 | 10 | 5 |
| 08 | 12 | 0,34 | 12 | 1 | 4 | 10 | 3 |
| 10 | 20 | 0,77 | 19 | 2 | 8 | 14 | 2 |
| 11 | 12 | 0,33 | 11 | 2 | 16 | 20 | **11** |
| 12 | 5 | 0,16 | 4 | 2 | 8 | 15 | 4 |
| **13** | **14** | **0,88** | **14** | **5** | **25** | **32** | **9** |
| 15 | 15 | 0,56 | 13 | 3 | 15 | 18 | **10** |

A maioria dos acordes cai **dentro** da palavra; a 13 tem **5 num subtoken**; a
11/15 têm frases com **10–11 ataques**; a linha de 30 s chega a **271 chars**.
É o "orchestra attack" (o nome veio do preset de teclado PSR dos anos 90): muitos
ataques em sequência, cada um numa sílaba.

## O que já estava certo

O `sheet` monta o ChordPro com o acorde na **sílaba** (tempo do acorde →
`silabas` da linha). O `cifra_com_grade` da 13 prova:

```
[Esus4][A5]quando na[D5]da [C]tem [Csus2][C]razao [G5]o dia pas[Fsus2]sa
[F5]sem se ver [C]pare[E5]ce estar [C]tudo con[E5]tra [Cmaj7]mim
```

## O que estava errado

O `CifraRenderizada` desenhava a **linha de acordes** e a **linha da letra** como
dois `Text`s separados. Cada um quebrava no próprio ponto quando a linha passava
da largura; a partir daí o acorde deixava de cair sobre a sílaba. Com a linha de
**271 chars** (a 11/15) e o subtoken de **32 chars** (a 13), a quebra era certa.

## A correção

- A cifra **não quebra** (`softWrap: false`) e o bloco rola na **horizontal**
  (`SingleChildScrollView`); o acorde e a sílaba ficam na mesma coluna, e a frase
  densa continua legível rolando.
- Teste de widget: a rolagem é horizontal e os dois `Text` (acordes e letra) têm
  `softWrap: false`.
- O `sheet` não mudou — ele já estava certo; o defeito era só de exibição.

## Limite

O "pico/subtoken" da tabela usa os **subtokens do ASR**; o `sheet` posiciona nas
**sílabas da letra oficial** (o alvo do músico). Os dois concordam no caso da 13
(o acorde dentro da palavra), mas não são a mesma grade — o ASR tem a pronúncia,
a letra tem a sílaba escrita. Um dia vale alinhar os dois; hoje a letra manda.
