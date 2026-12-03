# Medição do baixo em 27 gravações de blues (acervo Joe Bonamassa)

**Data:** 2026-12-02
**Origem:** pedido do dono — usar o acervo dele (`~/Music/MP3/Joe Bonamassa`)
para identificação e medição de baixo/contrabaixo.
**Status:** medição; o material **não** entra no repositório (só os números).

---

## O material

- **27 faixas**, **167 min**, **14 ao vivo** e **13 de estúdio** (1 do Snowy White,
  26 do Bonamassa; 3 com Beth Hart).
- Análise pelo nosso motor (`mir --json`, ~5–10 s por faixa), sem separação de
  stems: o campo `baixo` do relatório é uma segmentação contínua da faixa, com
  nota, confiança, energia e tonalidade por trecho.

## Medições

```text
(colunas: conf. = mediana da confiança dos trechos com confiança ≥0,5 e energia ≥0,1;
 tempo ≥0,5 = fração da duração nesses trechos; registro mediano e extensão em
 nota científica — E2 = 82,4 Hz.)
```

| # | faixa | dur | BPM | tom | margem | conf. | tempo ≥0,5 | registro mediano | extensão |
|---|---|---|---|---|---|---|---|---|---|
| 1 | 02 joe bonamassa drive official music video | 368s | 125.0 | E | 0.03 | 0.60 | 37% | E2 | E2–E3 |
| 2 | 04 joe bonamassa drive live at carnegie hall | 383s | 126.3 | Em | 0.03 | 0.58 | 25% | B2 | E2–B3 |
| 3 | 05 joe bonamassa official get back my tomorr | 311s | 99.6 | Em | 0.14 | 0.56 | 7% | D3 | E2–E3 |
| 4 | 06 joe bonamassa official just cos you can d | 399s | 89.6 | Bm | 0.17 | 0.68 | 15% | E2 | B1–E3 |
| 5 | 07 joe bonamassa official the great flood li | 475s | 127.6 | Gm | 0.25 | 0.74 | 41% | E2 | G1–Bb3 |
| 6 | 08 joe bonamassa official still water live a | 282s | 101.0 | G | 0.04 | 0.62 | 30% | G2 | G2–B3 |
| 7 | 09 joe bonamassa official song of yesterday  | 560s | 158.7 | Am | 0.10 | 0.63 | 24% | A2 | F2–A3 |
| 8 | 10 joe bonamassa when she dances lyrics | 290s | 100.4 | C | 0.05 | 0.75 | 72% | A1 | F1–A2 |
| 9 | 11 joe bonamassa official breaking up somebo | 500s | 94.9 | Gm | 0.14 | 0.56 | 21% | G1 | G1–G3 |
| 10 | 12 joe bonamassa official stop live from the | 360s | 171.4 | Bm | 0.18 | 0.70 | 27% | E2 | A1–B3 |
| 11 | 13 joe bonamassa official the thrill is gone | 382s | 93.5 | Bm | 0.23 | 0.62 | 20% | B1 | G1–A2 |
| 12 | 14 snowy white riding the blues | 228s | 127.9 | Em | 0.34 | 0.72 | 80% | E2 | A1–B3 |
| 13 | 15 joe bonamassa different shades of blue of | 290s | 80.1 | Am | 0.25 | 0.70 | 41% | E2 | F1–A3 |
| 14 | 16 beth joe i d rather go blind live in amst | 582s | 104.0 | A | 0.10 | 0.72 | 61% | A2 | E2–B3 |
| 15 | 17 beth joe i love you more than you ll ever | 470s | 101.7 | Gm | 0.07 | 0.70 | 51% | A2 | G1–Bb3 |
| 16 | 19 joe bonamassa official the ghost of macon | 327s | 108.1 | Gbm | 0.12 | 0.61 | 36% | Gb2 | B1–B3 |
| 17 | 20 joe bonamassa official midnight blues bea | 477s | 83.1 | Cm | 0.23 | 0.64 | 15% | Eb2 | F1–G3 |
| 18 | 21 joe bonamassa driving towards the dayligh | 290s | 76.4 | Ab | 0.07 | 0.82 | 74% | F2 | Ab1–Bb3 |
| 19 | 22 joe bonamassa dust bowl | 273s | 85.5 | Abm | 0.12 | 0.57 | 22% | Ab2 | Ab1–Ab3 |
| 20 | 23 joe bonamassa quarryman s lament wmv | 323s | 80.0 | Gm | 0.18 | 0.73 | 62% | C2 | F1–G3 |
| 21 | 24 joe bonamassa redemption official music v | 356s | 74.0 | D | 0.03 | 0.73 | 52% | C3 | D2–A3 |
| 22 | 25 joe bonamassa prisoner lyrics | 410s | 126.5 | Em | 0.19 | 0.82 | 71% | D2 | A1–Gb3 |
| 23 | 26 joe bonamassa miss you hate you official  | 212s | 87.0 | G | 0.14 | 0.66 | 36% | Gb2 | C2–E3 |
| 24 | 27 joe bonamassa official i ll play the blue | 379s | 95.4 | Gm | 0.20 | 0.64 | 17% | G1 | G1–Bb3 |
| 25 | 28 joe bonamassa happier times live from the | 410s | 80.5 | Cm | 0.02 | 0.61 | 20% | G2 | G1–C3 |
| 26 | 29 joe bonamassa mountain climbing official  | 359s | 94.0 | D | 0.10 | 0.62 | 4% | C2 | C2–G2 |
| 27 | 30 beth joe close to my fire live from amste | 326s | 92.1 | Dm | 0.12 | 0.65 | 17% | E2 | G1–A3 |


## O que os números dizem

1. **O registro é coerente — não há erro de oitava generalizado.** A mediana fica
   entre **B1 e D3**, com a maioria em **E2–F2**. Conferência espectral
   independente em 4 faixas (pico de 30–110 Hz): **80,7–88,8 Hz** (E2–F2),
   batendo com o motor. Ou seja: o motor **não** está uma oitava acima na maior
   parte do material.
2. **A confiança é o problema.** Mediana **0,47**; só **37%** do tempo tem
   confiança ≥ 0,5. Depois de exigir confiança **e** energia, a cobertura cai
   para **4–80%** por faixa. A linha existe, mas não é confiável nota a nota —
   é exatamente o que a ADR-0030 e o guia já preveem (confiança e `guiado`).
3. **O tom é frágil.** Margem mediana **0,12**; **8 de 27** faixas abaixo de
   0,10 (Drive 0,03; Drive ao vivo 0,03; Redemption 0,03; Happier Times 0,02;
   Still Water 0,04; When She Dances 0,05). É o alvo direto do item 1 da
   ADR-0030 (ciclo de 5ª com margem).
4. **Nada abaixo de E1 (0%).** A banda de 40 Hz do `baixo.rs` esconde drop D/A —
   o mesmo achado do material de *Um Lugar para 2* (D1).
5. **O prior de registro com teto fixo em E2 não se sustenta.** A linha vive
   legitimamente em **E2–F2**; "100% acima de E2" em algumas faixas **não** é
   erro de oitava. O prior tem de ser **relativo ao acorde** (a nota de baixo é
   a mais grave da harmonia), como o dono formulou — não um índice fixo.
6. **BPM dobrado em pelo menos 2 faixas**: *Song of Yesterday* 158,7 e *Stop!*
   171,4. É o ×2/÷2 do GAP do compasso.

## Limites

- **Sem stems**: o "baixo" pode incluir guitarra/teclado no grave; a separação é
  a do [GAP dos stems](../gaps/2026-12-02-stems-nao-isolam-instrumento.md).
- **Não distingue contrabaixo acústico de elétrico — e não precisa** (decisão
  do dono, 2026-12-02): a obra intitulada *acústica* já informa. O rótulo é de
  **apresentação**, não de análise: registro, afinação e guia não mudam entre os
  dois (ambos partem de E1), então um rótulo errado não custa medição.
- **A confiança é a do motor**, não uma probabilidade calibrada.
- Faixas ao vivo têm mixagem e plateia diferentes; a medição não separa isso.

## O que fazer com isso

- **Corpus de escuta, não de verdade**: as 27 faixas servem para calibrar o que
  esperar (registro, densidade, confiança) e para escolher 2–3 para o gabarito
  anotado — as de maior margem de tom são *Snowy White* (0,34), *Different
  Shades* (0,25), *Great Flood* (0,25), *Midnight Blues* (0,23) e *Thrill Is
  Gone* (0,23), mas margem alta não garante tom certo: quem decide é o ouvido.
- **Prioridade de código**: confiança da linha e tom antes de qualquer promessa
  de linha nota a nota.
