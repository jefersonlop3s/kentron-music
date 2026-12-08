# Sílaba escrita × subtokens do ASR: por que a letra manda (2026-12-08)

**Status:** medido. Fecha o aberto do acorde por sílaba.

## Medição (9 faixas, palavras alinhadas)

| | contagem |
|---|---|
| palavras alinhadas | 231 |
| sílaba escrita = nº de subtokens | **142 (61%)** |
| diferentes | **89 (39%)** |

A 13:

| palavra | subtokens ASR | sílabas escritas |
|---|---|---|
| Quando | 1 | 2 |
| razão | 2 | 2 |
| Parece | 1 | 3 |
| Quanto (ad-lib) | 2 | — |

## Leitura

- Os **subtokens do whisper** são **BPE/fonéticos**, não sílabas: “Quando” é
  **1** token, “Parece” **1**, “razão” **2**. A **sílaba escrita** (“Quan-do”,
  “Pa-re-ce”) é a grade que o músico lê.
- Os **5 acordes** da 13 caem no **token “quando”** (1 subtoken); o `sheet`
  posiciona nas **2 sílabas escritas** — está certo para a cifra. **1 token ≠ 2
  sílabas ≠ 5 acordes.**
- O ad-lib “Quanto” tem **2 subtokens** e não está na letra; o alinhamento o
  deixa fora (`fora_da_letra`).

## Decisão

**A grade escrita manda.** Não carregar os subtokens como sílabas no
`PalavraTempo`; se um dia se quiser a **sílaba cantada**, é um **alinhador de
sílaba** (não o BPE) — e a 13 mostra o tamanho do problema.

O `sheet` já posiciona na sílaba escrita; o renderer já não quebra. O aberto
“alinhar as duas grades” **não paga** com o BPE; fica registrado como limite.
