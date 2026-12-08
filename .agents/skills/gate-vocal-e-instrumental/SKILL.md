---
name: gate-vocal-e-instrumental
description: Como decidir se uma janela tem voz antes de transcrever — a razão vocal/mix por quadro (rejeita instrumental, mantém voz), o `frases_vocais` por banda que NÃO serve, as janelas "sem letra" que na verdade têm vocal, os ad-libs da performance versus o PDF e o alinhamento à letra conhecida. Carregar quando o ASR alucinar em instrumental, quando uma janela não tiver PDF, e antes de cortar/mascarar a cauda do áudio.
---

# Gate vocal: a voz está ali? (e o que é ad-lib)

Caso de origem (2026-12-08): 4 janelas do lote de 15 sem PDF — 03, 06, 07, 09 —
faziam o Whisper large devolver “A CIDADE NO BRASIL”/“Música”. A conclusão fácil
era “4 instrumentais”; a medição mostrou: **só a 03 é instrumental**. A 06/07/09
**têm vocal em inglês**, e o lixo era a **introdução instrumental** da janela.
O `frases_vocais` por banda dava 25 s de “voz” na 03.

## O gate que funciona: razão vocal/mix

Para cada quadro de 50 ms (salto 10 ms), `r = RMS(vocal) / RMS(mix)`:

- **válido** se `r > 0,25` **e** `RMS(vocal) > 2% do p95` (não conta vazamento
  baixo do separador);
- **instrumental** se a fração de quadros válidos for **< 0,1**.

Medido: a **03** deu **0,002** de fração válida (p90 da razão 0,003); as vozes,
**0,44–0,52** (p90 0,75–0,95). O **`htdemucs_ft` que já está no app** basta — não
precisa do SCNet. O gate no app (Dart) usa o `mixarStems` + o vocal do ft; o
`gate_vocal.dart`.

## O que NÃO serve

- **`frases_vocais` por banda (200–3.500 Hz)**: calibrado em uma música; na 03
  devolveu uma “frase” de 25 s; nas 06/07/09, 10–14 s. **Não é gate**.
- **Trim/máscara por frase**: as 9 caíram de 29 para 41/42 erros; a 15 foi a
  **0,964** com um corte de 0,3 s (cortou o “Mandaste Jesus”, que é canto real).
- **Filtro por timestamp da última frase**: 29 → 30; o “Quanto” chega
  timestampado antes, e a 05/11 perdem palavra.
- **Offset fixo** (o 27,7 s): é um **ponto medido**, não regra; 0,2 s troca a
  palavra; a 15 e a 12 provam que a cauda pode ser canto.

## Ad-lib ≠ alucinação; PDF ≠ performance

A 12 termina em “eu não quero ir” e a 13 em “mim”. O “Jesus!” da 12 e o “Quanto”
da 13 são **cantados** (a razão vocal na cauda é alta) — são **ad-libs da
performance**, não o PDF. O WER contra o PDF **penaliza uma transcrição correta**.
É a mesma classe do medley da 01.

**O gate certo para a letra oficial é o alinhamento**, não o corte de áudio: o
`cifraComGrade`/`medir` casa as palavras oficiais com o tempo do ASR; as palavras
**fora da letra** ficam no `fora_da_letra` e **não entram na cifra**. Medido nas
9: cobertura **88–100%**; fora 0–17%; a 13 casou as 15 oficiais com 1 fora (o
ad-lib). A 15 casou “Mandaste Jesus” com 0 fora.

## Regras

1. **Medir a precondição no material**, não supor “instrumental” pela ausência de
   PDF: a energia/razão da voz separada diz.
2. **A voz separada é o sinal**: o mix conflaciona instrumento e voz; o gate por
   banda no mix é falso positivo.
3. **Não cortar a cauda por offset/frase**: a cauda pode ser canto; se a letra é
   conhecida, alinhar; se não, deixar o ASR e revisar.
4. **Ad-lib é performance**: não “consertar” o WER contra o PDF às custas do que
   foi cantado; registrar a incompletude da verdade.
5. **Falar o idioma**: o app força `-l pt`; as inglesas saem traduzidas; o
   `p_min` por música escolhe (08→pt, 11→en) — o `-l auto` piora a 08.
