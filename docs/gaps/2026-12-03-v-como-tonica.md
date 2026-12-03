# GAP: o `V` como tônica — a cadência confiantemente errada

**Data:** 2026-12-03
**Origem:** medição de tonalidade contra a verdade confirmada (9 obras). No
*Mountain Climbing* (verdade `Gm`), o método de **cadência** aponta `D` — o `V`
do laço — **com a maior margem de todos os candidatos** (0,087), e o desempate
por margem o escolhe.
**Severidade:** **média** — o desempate por margem dá 8/9; este é o único erro,
e é o tipo que **parece** certo.
**Status:** aberto — **para depois das entregas** (decisão do dono, 2026-12-03).

---

## O sintoma

No `Mountain Climbing` (cifra `Dm F Gm`, guitarra em drop D, verdade `Gm`):

| método | resultado | margem |
|---|---|---|
| Motor (Krumhansl) | `D` | — |
| Ciclo (I/IV/V) | `G` | 0,012 (empate) |
| **Cadência** | **`D`** | **0,087** (confiante) |
| Diatônico | `Dm` | — |

O desempate por margem escolhe `D` — que é o **`V` de Gm**, não a tônica.

## Por que acontece

O método de cadência pesa a **chegada** (o último acorde da seção). Se a seção
termina no `V` (meia cadência) ou o laço é `i–VI–VII` com o `V` no fim, a
chegada é o **dominante** — e o método o promove a centro. A margem não detecta
porque a evidência é coerente: o `V` **é** uma chegada.

## O que a correção precisa fazer

1. **Não tratar o `V` como tônica sem evidência de resolução**: se a chegada é
   `V` e não há `V→i`/`V→I` posterior, a seção é **meia cadência** (frase aberta)
   — não uma tônica.
2. **Cruzar com o ciclo**: o `G` (tônica) e o `D` (V) diferem por uma **quinta**;
   quando o ciclo está em empate (0,012) e a cadência aponta o `V`, a resposta é
   **ambíguo**, não `D`.
3. **Teste de aceite**: no `Mountain`, o app tem de dizer **`Gm` com margem
   baixa** ou **ambíguo (`Gm` × `D`)** — nunca `D` com confiança.

## O que **não** se afirma

- Que o erro apareça em outras obras: é **um** caso na verdade de 9. A
  generalização precisa de mais verdade anotada.
