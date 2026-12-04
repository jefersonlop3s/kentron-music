# GAP: os stems não reconstituem o original — a separação sai do estudo

**Data:** 2026-12-04
**Origem:** escuta do dono das stems de *Eu Sou Livre* (David Quinlan) — *"não
dá pra estudar com estas stems atuais… em nenhuma música"* — e o teste que ele
pediu: *"junte tudo novamente e compara com o audio original… será
indistinguível um do outro. Ou seja, não serve"*.
**Severidade:** **alta** — fecha a promessa de stems para o estudo.
**Status:** **decisão do dono (2026-12-04):** a separação **não serve** para
estudar; os stems saem do estudo. O teste de reconstrução vira **gate**.

---

## O teste (medido)

`tools/bench/reconstrucao_stems.py` soma os seis stems e compara com o original
(*Eu Sou Livre*, 48 kHz, 738,3 s):

| métrica | resultado |
|---|---|
| duração do original × stems | **738,3 s × 678,4 s** — **60 s a menos** (a cauda é cortada) |
| correlação soma × original | **−0,003** |
| erro RMS | **135% do original** |
| desvio de tempo (lag) | **−1,11 s** |
| erro espectral | 42% (40–250) · 46% (250–1k) · 57% (1k–4k) · 80% (4k–16k) |
| pico do `drums` | **1,000** (clipando) |
| `piano` | pico 0,017 (mudo) |
| veredito | **INCONSISTENTE** |

A escuta do dono confirma: baixo sem definição (vazamento de guitarra/voz/
cordas), guitarra com pads e voz, piano mudo, voz grave/distorcida, bateria com
as frequências e o ritmo errados, e a sensação de "0,5×". **Pior que o Moises.**

## A decisão

1. **A separação não é o caminho do estudo.** O Estudo toca **só a gravação**
   (decisão de 2026-12-02, confirmada). As stems saem da promessa do produto;
   ficam, no máximo, como radar de análise — e só se passarem no gate.
2. **O gate de reconstrução:** qualquer separação oferecida tem de fazer
   `vocals+drums+bass+guitar+piano+other ≈ original` (correlação ≥ 0,99, erro
   ≤ 10%, lag < 50 ms, **cauda incluída**). O script é o gate.
3. **A inversão do baixo continua bloqueada** — sem stem de baixo confiável.

## O insight do dono (registrado)

Em vez de **separar** (mutar as fontes), **enfatizar por ganho**: o instrumento
alvo com ganho 1 e os demais **atenuados** (α), preservando a **fase e a soma do
mix**. É o "normalize para baixo de tudo, menos o alvo" — o que o Moises parece
fazer quando funciona. O resultado não é um stem: é o **mix com o alvo
enfatizado**, e por construção a soma não perde o original. O próximo é o
**baixo/timbre no mix** (o `so_bass` como verdade, o gate, a linha) e, se o
ganho por timbre funcionar, vale para **todos** os instrumentos.
