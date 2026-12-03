# Três métodos de tonalidade medidos no corpus (31 faixas)

**Data:** 2026-12-02
**Origem:** pedido do dono — (1) medir o **ciclo de quintas** puro, corrigido
(presença de `I`/`IV`/`V`, não ordem); (2) aplicar o estudo de **cadências e
progressões**; (3) cruzar tudo. Script: `tools/bench/tonalidade_metodos.py`.
**Status:** medição; a **única verdade confirmada** é *Faz Chover* = `D`. O resto
é concordância entre métodos, não acerto.

---

## 1. Ciclo de quintas — presença de `I`, `IV`, `V`

**O método (corrigido pelo dono):** não é a sequência acorde a acorde. É responder
*quais graus a música usa* e com quanto tempo: em `C`, a música está carregada de
`C` (I), `F` (IV) e `G` (V), em qualquer ordem; o **centro do ciclo** é a tônica.
A tríade do voto é `I`, `IV`, `V` (maior) e `i`, `iv`, `V` (menor, com o V da
harmônica). Acorde de potência conta metade (não tem terça).

**Resultado:** **24/31 = 77%** de concordância de tônica com o Krumhansl. Na
biblioteca, **4/4** — e, o que importa, **acerta o *Faz Chover* em `D`** (onde o
Krumhansl diz `A`).

## 2. Cadências e progressões — o padrão com chegada

**O algoritmo:** catálogo de 23 padrões em graus, do estudo do dono, com peso por
nível de uso (`I–IV–V` 1,0; `ii–V–I` 0,9; `I–IV–vi–V` 0,7; `I–bVII–IV` 0,4; …).
Cada transição de acorde é casada com os bigramas do catálogo, **mas o peso está
na chegada**: o último acorde de cada **seção** (o `sections` do relatório) vale
1,0 se for `I`/`i`, e o primeiro vale 0,25. É a leitura do próprio estudo: *"o que
muda de estilo para estilo não é o conjunto de acordes, e sim onde a música
descansa"*.

**Correção que a primeira versão exigiu:** casando só bigramas, o método puxava
**sempre para a relativa menor** (*Agnus* → `Am`), porque o mesmo conjunto tem
bigramas válidos nos dois modos. Com o peso na chegada, foi para `C`, `D`, `G`.

**Resultado:** **21/31 = 68%** com o Krumhansl; **3/4** na biblioteca (*Rendido
Estou* sai `A`; o motor diz `D`). É o método que **complementa** o ciclo: o ciclo
não vê a ordem, a cadência só vê a ordem.

## 3. Diatônico — o controle

Fração de tempo de acorde dentro da escala, com desempate pela tônica presente e,
no empate, **o maior** (ADR-0030). **16/31 = 52%** — é o pior sozinho, e era
esperado: **não separa relativas** (mesma escala). Serve como controle, não como
juiz.

## 4. O cruzamento — voto ponderado

Cada método vota no seu primeiro colocado; o peso é `motor` 0,30 · `ciclo` 0,30 ·
`cadência` 0,25 · `diatônico` 0,15.

- **27/31 = 87%** de concordância com o Krumhansl (mais que qualquer método
  isolado, porque o motor já entra com 0,30).
- **Biblioteca: 4/4** — e **`Faz Chover` = `D`** (2/3 dos votos: ciclo e cadência).
- **Os quatro concordam em 11/31 = 35%.** Ou seja: em **20 faixas** pelo menos um
  método discorda — é exatamente onde o app deve mostrar **ambíguo**, não escolher.

## Relatório puro (por faixa)

```text
faixa                                    motor      ciclo      cadencia   diaton     fundido    concorda
02-joe-bonamassa-drive-official-music-vi E          Em         Am         Em         Em         2/3
04-joe-bonamassa-drive-live-at-carnegie- Em         Em         Am         Em         Em         2/3
05-joe-bonamassa-official-get-back-my-to Em         Em         Em         Am         Em         2/3
06-joe-bonamassa-official-just-cos-you-c Bm         Bm         Bm         Bm         Bm         3/3
07-joe-bonamassa-official-the-great-floo Gm         Gm         Gm         Gm         Gm         3/3
08-joe-bonamassa-official-still-water-li G          G          G          Em         G          2/3
09-joe-bonamassa-official-song-of-yester Am         Em         Am         Am         Am         2/3
10-joe-bonamassa-when-she-dances-lyrics- C          C          C          Am         C          2/3
11-joe-bonamassa-official-breaking-up-so Gm         Gm         Gm         Dm         Gm         2/3
12-joe-bonamassa-official-stop-live-from Bm         Bm         Bm         Bm         Bm         3/3
13-joe-bonamassa-official-the-thrill-is- Bm         Bm         Bm         Bm         Bm         3/3
14-snowy-white-riding-the-blues-mp3      Em         Em         Em         Em         Em         3/3
15-joe-bonamassa-different-shades-of-blu Am         Am         C          Am         Am         2/3
16-beth-joe-i-d-rather-go-blind-live-in- A          A          A          F#m        A          2/3
17-beth-joe-i-love-you-more-than-you-ll- Gm         Gm         Cm         Cm         Gm         1/3
19-joe-bonamassa-official-the-ghost-of-m F#m        F#m        F#m        F#m        F#m        3/3
20-joe-bonamassa-official-midnight-blues Cm         Cm         Cm         Cm         Cm         3/3
21-joe-bonamassa-driving-towards-the-day Gb         Gb         Fm         Fm         Gb         1/3
22-joe-bonamassa-dust-bowl-mp3           Gbm        Gbm        Gbm        Cbm        Gbm        2/3
23-joe-bonamassa-quarryman-s-lament-wmv- Gm         Gm         Gm         Gm         Gm         3/3
24-joe-bonamassa-redemption-official-mus D          G          Dm         Am         G          1/3
25-joe-bonamassa-prisoner-lyrics-mp3     Em         G          C          Em         Em         1/3
26-joe-bonamassa-miss-you-hate-you-offic G          G          G          Am         G          2/3
27-joe-bonamassa-official-i-ll-play-the- Gm         Gm         Gm         Gm         Gm         3/3
28-joe-bonamassa-happier-times-live-from Cm         Cm         Cm         Cm         Cm         3/3
29-joe-bonamassa-mountain-climbing-offic D          G          D          Dm         D          1/3
30-beth-joe-close-to-my-fire-live-from-a Dm         Gm         Gm         Gm         Gm         3/3
agnus-dei-david-quinlan-dvd-no-infinito- C          C          C          C          C          3/3
fernandinho-faz-chover-cd-uma-nova-histo A          D          D          Bm         D          2/3
rendido-estou-cd-extraordinario-amor-de- D          D          A          D          D          2/3
tudo-e-teu-cd-caminho-de-milagres-aline- G          G          G          Em         G          2/3
```

## O que isso diz

1. **O ciclo (presença) é o melhor método isolado neste material** — e o único que
   acerta o caso confirmado sem o motor. A correção do dono (presença, não ordem)
   não é cosmética: é o que faz o *Faz Chover* cair em `D`.
2. **A cadência acrescenta o que o ciclo não vê** (a ordem e a chegada), mas é mais
   frágil: depende de a seção terminar no `I` — e 45% das faixas não têm `V→I`.
3. **Diatônico sozinho não decide** — como o dono disse, a armadura dá o conjunto,
   não o centro.
4. **O voto é o que segura**: com um método só, o erro de um vira o resultado; com
   quatro, a discordância vira **sinal** (e o `35%` de concordância total é a
   medida de quanto o material é ambíguo).

## Limites

- **Uma verdade só** (`Faz Chover` = `D`). O resto é concordância, não acerto.
- A cadência usa as seções do nosso detector — seção errada, cadência errada.
- O catálogo é do estudo do dono; os pesos por nível são heurísticos e não
  calibrados.
- A amostra é 27 de blues/rock + 4 de gospel — não é balanceada por estilo.
