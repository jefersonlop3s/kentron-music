---
name: cifra-acorde-por-silaba
description: Como a cifra posiciona o acorde na sílaba (não na palavra) e por que o renderer quebrava o alinhamento — o `sheet` com `silabas` + tempo do acorde, o ChordPro `na[D5]da`/`pas[Fsus2]sa`, o "orchestra attack" com 5 acordes num subtoken e frases de 10–11 ataques, e a correção `softWrap: false` + scroll horizontal. Carregar ao mexer na cifra/renderer, quando o acorde aparecer fora da sílaba, e ao dividir linha de acordes/letra.
---

# Acorde na sílaba e o renderer que quebrava

Caso de origem (2026-12-08): o dono pediu “espaçamento entre palavras quando há
acordes” e “acordes por sílaba / orchestra attack”. A medição nas 9 mostrou que a
maioria dos acordes cai **dentro** da palavra; a **13** tem **5 acordes num
subtokens** (32 chars), a **11/15** têm frases com **10–11 ataques** e linha de
**271 chars**. O `cifra_com_grade` da 13 já saía certo:

```
[Esus4][A5]quando na[D5]da [C]tem [Csus2][C]razao [G5]o dia pas[Fsus2]sa
[F5]sem se ver [C]pare[E5]ce estar [C]tudo con[E5]tra [Cmaj7]mim
```

## O que já estava certo

- O `sheet` (`montar`/`acordes_da_linha`) usa o **tempo do acorde** dentro da
  linha e a grade de **`silabas(&linha.texto)`** — o acorde cai no índice da
  sílaba escrita (`na[D5]da`, `pas[Fsus2]sa`, `pare[E5]ce`, `con[E5]tra`).
- O `cifraComGrade` (bridge) faz a análise + o alinhamento + o `sheet`; o áudio
  entra nos acordes/tempos, não na posição da sílaba.
- A `Aderencia`/`medir` já entrega **cobertura**, **fora da letra**, **repetições**
  e os tempos por linha (é o alinhamento à letra conhecida).

## O defeito era o renderer

`CifraRenderizada` desenhava a **linha de acordes** e a **linha da letra** como
dois `Text`s separados. Cada um quebrava no próprio ponto quando a linha passava
da largura; a partir daí o acorde deixava de cair sobre a sílaba. Com a linha de
**271 chars** e o subtoken de **32 chars**, a quebra era certa.

**A correção:** a cifra **não quebra** (`softWrap: false`) e o bloco rola na
**horizontal** (`SingleChildScrollView`). O acorde e a sílaba ficam na mesma
coluna; a frase densa rola em vez de desalinhar. Teste de widget: a rolagem é
horizontal e os dois `Text` têm `softWrap: false`.

## Regras

1. **A régua é a coluna de caractere**: a linha de acordes e a de letra têm de
   quebrar no **mesmo** ponto (ou não quebrar). `Text` separado com quebra
   automática desalinha sempre que a linha é longa.
2. **A posição é da sílaba escrita** (o alvo do músico), não da palavra inteira.
   O acorde dentro da palavra é o caso normal, não a exceção.
3. **Subtokens do ASR ≠ sílabas escritas**: a 13 tem 5 ataques no ASR e 2–3
   sílabas na letra. O `sheet` posiciona na letra; alinhar as duas grades é um
   refinamento (hoje a letra manda).
4. **Orchestra attack**: 5 acordes num subtoken e 10–11 numa frase são legíveis
   se o espaçamento for preservado; o scroll horizontal é melhor que a quebra
   que desalinha.
5. **Testar a régua**: um widget test com uma linha longa + um par de acordes
   prova o `softWrap`/scroll; o teste de unidade do `sheet` prova a sílaba.

## Ferramentas de medição

- `crates/mir_engine/examples/medir_aderencia.rs`: a cobertura/fora/repetições
  (o `medir`), sem áudio.
- `crates/kentron_ffi/examples/cifra_com_grade.rs`: o ChordPro real da letra +
  palavras do ASR (o `cifra_com_grade`).
