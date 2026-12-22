# Gate vocal: o que era instrumental, o que era ad-lib (2026-12-08)

**Status:** medido. Muda a leitura do gate/trim e do WER das caudas.

> **Correção (2026-12-22):** a leitura de que o "A CIDADE NO BRASIL" era *só* a introdução instrumental estava incompleta. O mesmo crédito sai também sobre janelas **com voz** e então engole a janela inteira de 30 s (30 s de canto viraram 4 palavras). O gate de presença por faixa continua certo para rejeitar o instrumental, mas **não enxerga o trecho**: o perfil vocal por trecho, a janela variável e a autocorreção estão em [GAP 2026-12-22](../gaps/2026-12-22-transcricao-inventa-creditos-e-engole-voz.md) (F6). O separador também não é a causa: o stem do MIMO small2 repete os mesmos blocos perdidos do `htdemucs_6s`.

## As 4 janelas “instrumentais” não eram todas instrumentais

| janela | o que é | mix (antes) | vocal MIMO |
|---|---|---|---|
| **03** | instrumental de verdade | “A CIDADE NO BRASIL” | “O que é isso?” (alucinação) |
| **06** | **tem vocal (inglês)** | “A CIDADE NO BRASIL” | “Did you never worry…” |
| **07** | **tem vocal (inglês)** | “Música” | “If I ever leave you…” |
| **09** | **tem vocal (inglês)** | “Música” | “That I'm in… / Dreams…” |

O “A CIDADE NO BRASIL”/“Música” era a **introdução instrumental** da janela, não
a janela inteira. Só a **03** não tem voz.

## A razão vocal/mix separa a 03

`r = RMS(vocal) / RMS(mix)` por quadro:

| janela | p90 da razão | fração de quadros válidos (r>0,25) |
|---|---|---|
| **03** | **0,08** | **0,005** |
| 06 | 0,82 | 0,47 |
| 07 | 0,96 | 0,47 |
| 09 | 0,75 | 0,52 |
| 9 válidas | 0,63–0,99 | 0,31–0,94 |

Um gate por **fração válida < 0,1** rejeita a 03 e mantém todas as outras. É o
gate que funciona; o `frases_vocais` por banda, não.

## O trim/máscara por `frases_vocais` piora

- **Máscara total** (todos os vãos): 9 faixas **29 → 42** erros; mix **34 → 56**.
- **Máscara de borda**: 29 → 41 (a 13 piora para 0,933 ao zerar 15 s de intro).
- **Filtro por timestamp** da última frase: 29 → 30 (o “Quanto” chega
  timestampado antes; a 05/11 perdem palavra).
- **Trim da cauda em 0,3 s**: 13 vai a 0, mas a **15 vai a 0,964** (corta o
  “Mandaste Jesus”, que é canto real).

O detector de frases foi calibrado em **uma** música e não generaliza; o
comentário do próprio código já pedia o repertório.

## As “inserções” da 12/13 são ad-libs, não alucinação

A razão vocal/mix na cauda é alta; o vocal MIMO tem energia; o “Quanto” da 13 e
o “Jesus!” da 12 são **cantados**. O PDF é a **letra oficial**, que não repete o
refrão nem registra o ad-lib. O WER contra o PDF **penaliza uma transcrição
correta da performance**. É a mesma classe do medley da 01: a verdade é
incompleta para o que foi cantado.

## O gate certo para o produto

1. **Música com letra conhecida (a biblioteca):** alinhar o texto à **letra
   oficial** (o PDF) e exibir só o que alinha; os ad-libs ficam fora por
   definição. É o `lyrics::alinhar` que já existe; não é trim de áudio.
2. **Música sem letra conhecida:** transcrever o **vocal separado**; o gate por
   razão (>0,1) rejeita instrumental (03); a 06/07/09 passam.
3. **Nunca** cortar a cauda por um offset fixo ou por `frases_vocais`: o
   27,7 s é ponto, e a 15 mostra que a cauda pode ser canto real.
4. **Idioma:** o app força `-l pt`; as músicas em inglês (05/08/11 e 06/07/09)
   saem em inglês ou **traduzidas** (“Se eu ever…”). O `-l auto`/idioma por
   música é um GAP separado, e afeta o WER dessas faixas.

## Limite

O gate por razão foi medido em **4 janelas + 9 válidas**; a 06/07/09 não têm
PDF (a letra transcrita não tem verdade). A generalização para o catálogo
continua pendente; o que está provado é que **03 é instrumental** e que o
`frases_vocais`/trim não serve como gate.
