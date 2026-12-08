# Idioma por música: o auto não serve; o p_min escolhe (2026-12-08)

**Status:** medido. O app força `-l pt`; as músicas em inglês são um GAP.

## Medição no mix (30 s, large v3 turbo)

| faixa | `-l pt` | `-l auto` | `-l en` | idioma ideal |
|---|---|---|---|---|
| 05 | **0,033** | 0,033 | 0,033 | empata |
| 08 | **0,056** | 0,306 | 0,306 | **pt** (!) |
| 11 | 0,265 | **0,235** | **0,235** | **en** |

O **auto detecta inglês** na 08 e na 11, mas na 08 o inglês **piora** (0,056 →
0,306): o pt transcreve melhor uma música inglesa (pronúncia/gravação). O idioma
da letra **não** decide o melhor modelo.

## A escolha por confiança mínima

Rodar **pt e en** e escolher pela **menor probabilidade de token do último
segmento** (p_min):

| faixa | p_min pt | p_min en | escolha | WER |
|---|---|---|---|---|
| 05 | 0,954 | 0,954 | pt | 0,033 |
| 08 | **0,497** | 0,132 | **pt** | **0,056** |
| 11 | 0,093 | **0,254** | **en** | **0,235** |

O p_min acerta as duas; o p_gm erraria a 08 (0,625 do en > 0,497 do pt).

## Custo e limite

- Duas passadas de ASR (pt+en): ~2 s/30 s cada; barato no desktop e no mobile.
- A 11 ainda tem 8 erros no en; o idioma não resolve a letra difícil.
- 3 faixas; o p_min é um seletor, não uma verdade; a 05 empata.
- Na biblioteca, o idioma da obra/letra pode orientar, mas **não** substitui o
  p_min (a 08 é a prova).
