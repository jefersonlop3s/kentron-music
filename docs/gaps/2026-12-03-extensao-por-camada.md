# GAP: a extensão do arranjo não se separa da harmonia no croma do mix

**Data:** 2026-12-03
**Origem:** implementação do item 6 da [ADR-0030](../adr/0030-nomenclatura-de-acorde-por-tonalidade.md)
(extensão por evidência), medida no gabarito de *Tudo é Teu* (o dono ouve `G`
onde o motor escreve `Gmaj7` — o `F#` agudo da guitarra é ornamento do arranjo).
**Severidade:** **média** — o simplificado superestima a extensão em trechos de
arranjo; o avançado mostra a sustentação e o nome completo, então a decisão fica
visível e corrigível. Não há risco de a cifra **inventar** terça (sus/`5`/dim não
se simplificam).
**Status:** aberto — **limite declarado**; a separação de camada depende de stems
(E-002) ou de conjunto rotulado de extensões.

---

## O sintoma

No *Tudo é Teu* (tom `G`, consenso), os trechos que o dono corrige para `G`:

| trecho | motor | sustentação da 7ª | o que o dono ouve |
|---|---|---|---|
| 28,8 s | `Gmaj7` | **0,55** | `G` (F# da guitarra) |
| 89,0 s | `Gmaj7` | **0,42** | `G` |
| 225,4 s | `Gmaj7` | **0,44** | `G` |

E os que o motor mantém como tétrade:

| trecho | motor | sustentação da 7ª |
|---|---|---|
| 179,7 s | `Cmaj7` | **0,52** |
| 35,1 s | `Bm7` | **0,65** |
| 48,3 s | `Bm7` | **0,56** |

**As distribuições se sobrepõem.** Não existe limiar de sustentação que separe o
arranjo (`0,42–0,55`) da tétrade "real" (`0,41–0,65`): o `Gmaj7` de 28,8 s
(0,55) é mais sustentado que o `Cmaj7` de 179,7 s (0,52).

## Por que acontece

O croma é calculado sobre o **mix** e normalizado por quadro; a guitarra, o piano
e a banda entram na mesma classe de altura. O `F#` da guitarra **sustenta** de
fato — mas é a camada da guitarra, não o acorde da banda. O motor não tem como
saber qual instrumento toca a nota sem **separar as fontes** (stems) ou sem uma
anotação por extensão. O item 6 da ADR já declarava: *"a evidência de sustenta ×
ornamento não existe no croma; exige separar camada harmônica de melódica… sem
isso, o item 6 vira heurística e precisa de conjunto rotulado"*.

A melodia **não** explica o caso: nos trechos de `Gmaj7`, o `F#` é 0–8% da
melodia (`MelodiaSegment.contagem`) — o ornamento está no acompanhamento, não no
vocal.

## O que a correção precisa fazer

1. **Separar as camadas**: com stems (E-002) ou separação por instrumento, medir a
   extensão na camada harmônica **sem** o instrumento de arranjo. Sem isso, o
   limiar é arbitrário.
2. **Calibrar com conjunto rotulado de extensões**: anotar, por trecho, se a
   7ª/9ª é do acorde ou do arranjo, e medir a separação (o mesmo que a verdade de
   tonalidade fez para o tom).
3. **Publicar a incerteza**: o avançado já mostra `+7` com a sustentação e a cor;
   falta o músico poder **corrigir** a extensão (o editor de acorde não existe).

## O que foi implementado e o que fica

- **Feito:** `chords::sustentacao` (fração dos quadros em que cada classe
  sustenta, referência = média das três mais fortes), `chords::extensoes`
  (6ª/7ª/9ª/11ª com `no_baixo` e `sobrevive`), `chords::qualidade_simplificada`
  (a avançada sem as extensões que não sustentam; `sus`/`dim`/`5` intactos), o
  `acorde` simplificado × `acorde_avancado` no relatório e o modo avançado na
  tela (nome completo, `+9` colorido, micro-acorde e legenda).
- **Limite:** o limiar **0,50** é operacional, não calibrado. No *Tudo é Teu* ele
  derruba **4** trechos (7ª em 0,28–0,44) e **mantém** o `Gmaj7` de 28,8 s
  (0,55) — o caso que o dono ouve `G`.
- **Micro-acorde:** a detecção é conservadora (curto, raiz diferente, **mais curto
  que os dois vizinhos**); as condições "menor que uma batida" e "onset fora do
  tempo 1" da ADR **não** estão implementadas. No *Tudo é Teu*: 9 micros em 114
  trechos; o simplificado os absorve, o avançado os mostra.
