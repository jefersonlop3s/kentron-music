# Avaliação do motor de tonalidade do dono no corpus real (31 faixas)

**Data:** 2026-12-02
**Origem:** script `tonalidade.py` entregue pelo dono (seis métodos, estilos,
armadura, Viterbi por janela, alertas K01–K08); pedido de rodar no repertório.
**Status:** avaliação; os pesos **não estão calibrados** (o próprio script diz).

---

## O que foi rodado

- **31 faixas**: 27 do acervo de blues (Joe Bonamassa/Snowy White/Beth Hart) e
  4 da biblioteca (2 gospel, 2 Aline Barros).
- **Evidência real**: chroma CQT do áudio por trecho de acorde, baixo do nosso
  detector (histograma por trecho), acordes do nosso motor com duração e
  confiança. Não é o chroma sintético do demo.
- Estilo `blues` para o acervo, `gospel` para a biblioteca.
- Script no repositório: `tools/bench/tonalidade.py` + `tools/bench/corpus_tonalidade.py`.

## Resultado

| faixa | motor | motor do dono | conf | margem | alertas |
|---|---|---|---|---|---|
| Drive | E | E blues menor | 0,30 | 0,15 | K06 |
| Drive (Carnegie) | Em | E blues menor | 0,26 | 0,10 | K08 K06 |
| Get Back My Tomorrow | Em | E dórico | 0,22 | 0,01 | K08 K06 |
| Just 'Cos You Can | Bm | B blues menor | 0,27 | 0,08 | K08 K06 |
| The Great Flood | Gm | G menor natural | 0,17 | 0,03 | K08 K06 K05 |
| Still Water | G | G maior | 0,33 | 0,04 | K08 K06 |
| Song of Yesterday | Am | A blues menor | 0,26 | 0,09 | K08 K06 |
| When She Dances | C | C maior | 0,17 | 0,04 | K07 K06 |
| Breaking Up Somebody's Home | Gm | G blues menor | 0,35 | 0,20 | K06 |
| Stop! | Bm | B blues menor | 0,18 | 0,05 | K08 K06 |
| The Thrill Is Gone | Bm | B menor natural | 0,25 | 0,06 | K08 K06 |
| Riding the Blues | Em | E menor natural | 0,26 | 0,16 | K06 |
| Different Shades of Blue | Am | A dórico | 0,21 | 0,01 | K08 K06 |
| I'd Rather Go Blind | A | A maior | 0,22 | 0,01 | K08 K06 |
| I Love You More… | Gm | C blues menor | 0,21 | 0,04 | K08 K06 |
| The Ghost of Macon Jones | Gbm | F# blues menor | 0,28 | 0,11 | K08 K06 |
| Midnight Blues | Cm | C blues menor | 0,26 | 0,07 | K08 K06 |
| Driving Towards The Daylight | Ab | Ab maior | 0,19 | 0,06 | K08 K06 |
| Dust Bowl | Abm | G# blues menor | 0,29 | 0,08 | K08 K06 |
| Quarryman's Lament | Gm | G blues menor | 0,23 | 0,05 | K08 K06 |
| Redemption | D | D dórico | 0,22 | 0,03 | K08 K06 |
| Prisoner | Em | E menor natural | 0,13 | 0,05 | K07 K06 |
| Miss You, Hate You | G | G maior | 0,16 | 0,05 | K07 K06 |
| I'll Play The Blues For You | Gm | G blues menor | 0,31 | 0,16 | K06 |
| Happier Times | Cm | C blues menor | 0,27 | 0,10 | K08 K06 |
| Mountain Climbing | D | D blues menor | 0,18 | 0,03 | K08 K06 |
| Close To My Fire | Dm | G blues menor | 0,20 | 0,07 | K08 K06 |
| **Agnus Dei** | C | **C maior** | 0,45 | 0,33 | K06 |
| **Faz Chover** | A | **A maior** | 0,28 | 0,11 | K08 K06 K05 |
| **Rendido Estou** | D | **D maior** | 0,39 | 0,27 | K06 |
| **Tudo é Teu** | G | **G maior** | 0,33 | 0,18 | K06 |

**Tônica igual ao nosso Krumhansl: 29/31 (94%).** As duas discordâncias são
*I Love You More…* (`C` × `Gm`) e *Close To My Fire* (`G` × `Dm`).

**O ganho não está na tônica — está no resto:** o motor do dono diz **escala**
(`blues menor`, `dórico`), **armadura** e `massa_armadura`, e emite alertas. O
Krumhansl não dá nada disso.

**A confiança é baixa e as margens são pequenas** (0,13–0,45; 0,01–0,20) — o que
é honesto: o material é ambíguo. Mas K06 dispara em **31/31** e K08 em **24/31**,
então os dois não discriminam nada: viraram ruído.

## *Faz Chover* continua `A` — e o diagnóstico não é o método

A verdade é `D` (confirmada pelo dono: `Bm–G–D–A`, `G9` antes da voz). O motor
do dono também diz `A`. Onde está o erro:

- **O chroma do mix é quase plano**: entropia **3,55** de 3,58 possíveis; a
  classe mais forte (A) tem **11,4%** e a mais fraca (F), 5,3%. Um chroma assim
  carrega pouquíssima informação de tom.
- **G# = 8,2% e G = 8,3%** num tom que **não tem G#** — o bin do G# está no piso
  de ruído, e é ele que faz o Krumhansl preferir A (que tem G#) a D (que tem G).
- O Krumhansl no chroma do mix dá **A +0,87 × D +0,71**.
- **HPSS quase não muda** (entropia 3,51; G# 7,9% × G 7,7%) — não é só percussão.
- **Os acordes votam certo e perdem**: `gravidade` +1,4 para D, `perfil` +10,2
  para A. O perfil/encaixe pesam 12, a gravidade pesa 6 — o chroma vale o dobro
  do acorde.

## O teste do "cobertura de acordes" (patch)

Adicionei um sétimo voto — a fração de duração dos acordes **dentro** da escala —
com ganho 12:

| faixa | antes | com cobertura |
|---|---|---|
| Agnus Dei | C 0,45 | **C 0,60** |
| Rendido Estou | D 0,39 | **D 0,51** |
| Faz Chover | A 0,28 | **A 0,29** (D 0,14) |
| Tudo é Teu | G 0,33 | **D 0,28** (errado) |

A confiança sobe, mas **não resolve o caso** e chega a **quebrar** o *Tudo é Teu*.
Conclusão: a ideia é boa, o **peso** é que não está calibrado — e o `bVII`
legítimo do *Tudo é Teu* (F) faz a cobertura punir a escala certa.

## O que eu recomendo

1. **Chroma harmônico de verdade.** HPSS não basta; o caminho é o chroma de
   `bass + other` (a pipeline do dono já faz Demucs). Sem isso, `perfil` e
   `encaixe` votam com ruído.
2. **Calibrar o peso acorde × chroma** num corpus com verdade. Hoje 12 × 6; o
   *Faz Chover* mostra que o acorde precisa valer mais quando o chroma é plano.
3. **K06 e K05 com limiar de mix real.** K06 em 31/31 não informa; K05 dispara
   em trechos curtos e instáveis (janela de 16 trechos de acorde).
4. **O demo superestima**: `D G A D` dá 0,74 no simbólico e **0,28** no áudio.
   Não usar a confiança do demo como expectativa.
5. **O que já vale**: rótulo modal, armadura, `massa_armadura` e a lista de
   candidatos — é o que o nosso motor não entrega.

## Próximo passo

- Rodar de novo com chroma de stems (quando houver) e com o **gabarito**:
  *Faz Chover* = `D` é o primeiro caso de aceite obrigatório.
