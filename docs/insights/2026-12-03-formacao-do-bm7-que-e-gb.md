# A formação do `Bm7` que o dono ouve `G/B` — decomposta por camada

**Data:** 2026-12-03
**Origem:** correção do dono ao critério 1 da [ADR-0030](../adr/0030-nomenclatura-de-acorde-por-tonalidade.md):
*"`Bm7` → `G` é um erro… a notação deveria ir para `G/B`"*.
**Pergunta:** o trecho de *Tudo é Teu* que o motor chama `Bm7` é `G/B`? Qual é a
**formação** (notas, camadas e tempo) que sustenta uma leitura e refuta a outra?
**Método:** a `sustentacao` do próprio motor (fração dos quadros em que cada
classe está presente, agora publicada no relatório), o histograma da **melodia**
(`MelodiaSegment`), o **baixo** por trecho e — como testemunha independente — o
croma CQT do librosa em blocos de **0,2 s** e o pico da banda grave (60–260 Hz).
**Status:** evidência medida; **a decisão da regra fica aberta** (o dono pediu
antes de decidir).

---

## 1. O trecho de 35,1–36,7 s (o `Bm7` apontado)

**O motor:** `Bm7`, avançado `Bm7`, **confiança 0,05** — o próprio detector não
acredita no nome. A `sustentacao`:

| G | D | A | B | F# (Gb) | E |
|---|---|---|---|---|---|
| **0,65** | **0,72** | **0,65** | 0,32 | 0,30 | 0,28 |

**A formação por 0,2 s** (croma independente do librosa; a banda grave é o pico
de 60–260 Hz):

| t | G | B | D | F# | A | grave | leitura |
|---|---|---|---|---|---|---|---|
| 35,1 | 0,91 | 0,48 | 0,83 | 0,95 | 0,67 | 140 Hz (C#3) | ataque, muita coisa junto |
| 35,3 | 0,57 | **0,87** | 0,66 | 0,84 | 0,90 | **125 Hz (B2)** | **o baixo em B** |
| 35,5 | 0,68 | **0,83** | 0,57 | 0,58 | 0,94 | **120 Hz (B2)** | **o baixo em B** |
| 35,7 | 0,88 | 0,41 | 0,58 | 0,55 | 0,82 | 100 Hz (G2) | o baixo vai para G |
| 35,9 | 1,00 | 0,25 | 0,61 | 0,53 | 0,56 | 85 Hz (F2) | o baixo em F |
| 36,1 | 1,00 | 0,24 | 0,62 | 0,40 | 0,46 | 100 Hz (G2) | o baixo volta a G |
| 36,3 | 1,00 | 0,42 | 0,74 | 0,55 | 0,54 | 195 Hz (G3) | G3 |
| 36,5 | 1,00 | 0,34 | 0,63 | 0,53 | 0,38 | 195 Hz (G3) | G3 |

**A melodia** (F0 do mesmo trecho): **D 0,33 · G 0,31 · A 0,25** · B 0,09 · F# 0,02.

## 2. O que a formação diz

1. **O `G` é o acorde da banda.** Ele é 0,91 no ataque e **0,88–1,00** no resto do
   trecho; o `D` (quinta) sustenta 0,57–0,83. O par `G`+`D` está lá o tempo todo.
2. **O `B` é o baixo do começo, não a raiz.** Em 35,3–35,5 s o `B` sobe a 0,87/0,83
   **junto com o B2 (125/120 Hz) na banda grave**; do 35,7 s em diante o baixo
   **caminha** (G2 → F2 → G2) e o `B` no croma cai a 0,24–0,42. O `G/B` é a
   **voicing do ataque**, não o trecho inteiro.
3. **O `A` é melodia, não a sétima do acorde.** O `A` é **0,25 da melodia** (o
   terceiro mais cantado do trecho) e 0,90–0,94 no croma até 35,5 s; é a **tensão
   melódica sobre G** — o mesmo caso do `A–G` sobre G que o dono já tinha
   apontado como `Gsus2` → `G`.
4. **O `F#` é a guitarra.** Ele é 0,95 no ataque e 0,40–0,84 no resto, mas é
   **0,02 da melodia**: não é a voz; é o arranjo.
5. **O `Bm7` é um artefato do template de quatro notas.** O conjunto
   `B–D–F#–A` casa com o croma, mas **o `B` (a raiz do nome) é 0,32** e **o `G`
   (0,65–1,00, a classe mais forte) não está no conjunto**. A confiança **0,05**
   é o detector dizendo que o nome não fecha.

**A formação é:** `G` (raiz, banda) + `D` (quinta, banda) + `B` (baixo no ataque)
+ `A` (melodia, tensão) + `F#` (guitarra, ornamento). O `G/B` é a leitura do
**ataque**; o resto do trecho é `G` com baixo caminhante.

## 3. O contraste que impede a regra única: 48,3–50,6 s

O mesmo nome `Bm7` (confiança 0,04) tem outra formação:

| G | B | A | D | F# | C |
|---|---|---|---|---|---|
| 0,55 | **0,73** | 0,56 | 0,34 | 0,25 | 0,41 |

O `B` é **0,97/0,92/0,76/0,85** nos blocos de 0,2 s (sustenta o trecho inteiro), o
baixo é **B3** e a melodia canta **B 0,39**. Aqui o `B` é raiz de verdade; o
`G/B` do trecho anterior **não** se aplica. **A formação difere; uma regra por
lista ("todo `Bm7` vira `G/B`") erraria este trecho.**

## 4. O `Gmaj7` de 28,8 s (o outro lado)

| G | D | F# | B | A |
|---|---|---|---|---|
| 0,73 | 0,76 | **0,55** | 0,40 | 0,40 |

O `F#` é **1,00 no ataque** e 0,56–0,81 no resto — **não é pico**: é a guitarra
sustentada. A melodia é `D` 0,60 e o `F#` **0,08**. O baixo é G2. O dono ouve
`G`; o croma não tem como separar a guitarra da banda — é o
[GAP da camada](../gaps/2026-12-03-extensao-por-camada.md).

## 5. O que a evidência permite concluir — e o que não permite

- **Permite** refutar o `Bm7` do trecho de 35,1 s: raiz fraca (0,32), `G` forte
  fora do conjunto, confiança 0,05, baixo em B só no ataque e `A` na melodia.
  `G/B` é a formação do ataque; `G` é a do resto.
- **Permite** refutar a regra única: o 48,3 s tem `B` 0,73 e baixo B — é
  B-rooted.
- **Não permite** decidir a regra sem mais um dado: **em que unidade o acorde é
  lido** — o trecho de 1,6 s agrega um baixo caminhante e uma tensão melódica; a
  grade do compasso (a cifra põe um acorde por batida) é a unidade que o dono
  ouve. O próximo passo é decompor a **batida** (não o trecho) com o mesmo
  método: croma, melodia e baixo por batida.
- **Não permite** separar guitarra de banda no `Gmaj7`: isso é o GAP da camada.

## 6. O que a implementação precisa (quando a decisão vier)

1. O acorde é uma **unidade de batida**, não um trecho de 1,6 s com baixo
   caminhante — a agregação atual esconde a troca.
2. O **baixo** precisa ser lido por batida (o B2 aparece em 35,3–35,5 s e some).
3. A **raiz** não pode ser a nota que fecha o template com 0,32 quando a classe
   mais forte (0,65–1,00) está fora do conjunto.
4. O **`A` da melodia** é tensão, não a sétima do acorde — a evidência da melodia
   já está no relatório (`MelodiaSegment`), só não entra na nomeação.
