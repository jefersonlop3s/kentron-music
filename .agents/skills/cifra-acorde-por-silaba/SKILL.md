---
name: cifra-acorde-por-silaba
description: Como a cifra posiciona o acorde na sílaba (não na palavra) e por que o renderer quebrava o alinhamento — o `sheet` com `silabas` + tempo do acorde, o ChordPro `na[D5]da`/`pas[Fsus2]sa`, o "orchestra attack" com 5 acordes num subtoken e frases de 10–11 ataques, e o componente `LinhaDaCifra`, que põe o acorde na sílaba depois de a letra quebrar. Carregar ao mexer na cifra/renderer, quando o acorde aparecer fora da sílaba, e ao dividir linha de acordes/letra.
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

**Primeira correção (2026-12-08), já substituída:** a cifra não quebrava e rolava
de lado. Resolveu o Estudo e a importação. O Palco tinha desenho próprio e
continuou quebrando, e quem toca não tem mão livre para rolar de lado.

**A correção que vale (2026-12-25, E-016 F0.1):** a letra é um texto só e quebra
sozinha. O acorde não entra na quebra: é posto depois, no ponto em que o texto já
disposto diz que a sílaba está. Não há largura nem tamanho de letra que o solte.
O desenho mora em `lib/src/stage/linha_da_cifra.dart`, e Palco, Estudo, editor e
importação usam o mesmo (`LinhasDaCifra`). **Não desenhe linha de cifra à mão.**

## Regras

1. **A régua é a sílaba já desenhada**, não a coluna de caractere. Linha de
   acordes montada com espaços só alinha em fonte mono e só enquanto não quebra.
2. **A posição é da sílaba escrita** (o alvo do músico), não da palavra inteira.
   O acorde dentro da palavra é o caso normal, não a exceção.
3. **Subtokens do ASR ≠ sílabas escritas**: a 13 tem 5 ataques no ASR e 2–3
   sílabas na letra. O `sheet` posiciona na letra; alinhar as duas grades é um
   refinamento (hoje a letra manda).
4. **Orchestra attack**: com 5 acordes num subtoken e 10–11 numa frase, a letra
   abre espaço para os nomes não se encostarem. Abre entre palavras quando há um
   espaço entre os dois acordes, e só então no meio da palavra.
5. **Testar a régua no que foi desenhado**: `test/acorde_na_silaba_test.dart` lê a
   posição do acorde e da sílaba na tela, em 10 larguras (320 a 1440 px) e 6
   tamanhos de letra (100% a 200%). O teste de unidade do `sheet` prova a sílaba.
6. **Texto em colunas é outra coisa.** O núcleo não conhece tablatura (`{sot}`) nem
   acorde digitado em cima da letra: chegam como linha comum, sem acorde marcado.
   Esses trechos vão na mono, sem quebrar, e rolam de lado.

## Ferramentas de medição

- `crates/mir_engine/examples/medir_aderencia.rs`: a cobertura/fora/repetições
  (o `medir`), sem áudio.
- `crates/kentron_ffi/examples/cifra_com_grade.rs`: o ChordPro real da letra +
  palavras do ASR (o `cifra_com_grade`).
