# Transiente de ataque na MESMA cadeia: piano × violão (2026-12-08)

**Status (corrigido em 2026-12-08, duas vezes):** a flatness do ataque separa
**piano × violão em material solo** (margem 1,4–2,6×); para **guitarra** o gate
está **indeterminado** — toda a evidência de guitarra é **mix** (backtrack, voz,
banda), e o conteúdo do mix domina. Ver "Correção" no fim.

**Objetivo:** testar o ruído de ataque sem o confundidor de produção — as duas
classes passando pelo **mesmo microfone, mesma sala, mesmo ganho**.

**Montagem:** SampleTank 4 (piano) tocado **pelo alto-falante do notebook** e
gravado pelo **microfone do notebook**; violão acústico gravado pelo **mesmo
microfone**, ganho de entrada 50 nos dois, 48 kHz/24 bits. Ou seja: o piano tem
um estágio **a mais** (alto-falante) e ainda assim foi o mais limpo — o viés age
**contra** o resultado, não a favor.

**Feature:** flatness espectral do ataque (0–20 ms, 200–8.000 Hz) — o quanto o
primeiro instante é ruído em vez de tom.

## O resultado

| MIDI | piano (biblioteca) | violão | margem |
|---|---|---|---|
| 33 | 0,0013 | 0,0027 | 2× |
| 34 | 0,0012 | 0,0453 | 38× |
| 35 | 0,0005 | 0,0028 | 6× |
| 36 | 0,0001 | 0,0028 | 28× |
| 46 | 0,0004 | 0,0177 | 44× |
| **48 (C3)** | **0,0005** | **0,0058** | **12×** |
| 58 | 0,0020 | 0,0084 | 4× |
| **60 (C4)** | **0,0002** | **0,0175** | **88×** |
| **72 (C5)** | **0,0010** | **0,0063** | **6×** |
| 73 | 0,0011 | 0,0120 | 11× |
| 74 | 0,0022 | 0,0048 | 2× |

**A margem existe em todos os registros comparáveis** e é grande em C4 (88×) e
C3 (12×). O piano fica sempre ≤ 0,0022; o violão, de 0,0048 a 0,045. (O MIDI 36
do violão é provável erro de oitava do E2, 40 — o violão não tem C2.)

## Sobrevive à separação (stems do *Tudo é Teu*)

| stem | flatness do ataque (C3–C5) |
|---|---|
| `piano` | **0,0013** |
| `guitar` | **0,0275** |
| `vocals` | 0,0078 |

Os dois stems caem nas faixas esperadas — o de piano junto da biblioteca, o de
guitarra junto do violão. **Mas o vocal também cai do lado "ruidoso"** (0,0078):
a feature mede **ataque ruidoso × ataque tonal**, não "guitarra". Isso é
suficiente para separar piano de guitarra entre stems, e insuficiente para dizer
"isto é guitarra".

## O que não funciona: acorde

O final da captura tem **dó maior dedilhado e depois com palheta**: flatness
**0,0918 (dedo) × 0,0686 (palheta)** — a palheta saiu *menos* ruidosa. Em acorde,
seis cordas soando junto dominam o espectro do ataque e a medida deixa de
significar o transiente. **A feature vale para nota isolada, não para acorde.**

## Limites

- **Biblioteca × instrumento cru:** o piano amostrado tem o martelo limpo; parte
  da margem é produção. Para fechar, falta um **piano acústico cru** gravado no
  mesmo microfone (não existe no acervo).
- **Uma amostra por classe/registro** (mediana de 1–57 notas): a margem é
  consistente em 11 registros, mas não é um classificador validado.
- **F0/onset aproximados** na captura contínua; o agrupamento por registro pode
  errar a oitava no grave.

## Consequência

- **Candidato a gate de identidade**: entre stems separados, o ataque separa
  piano (0,0013) de guitarra (0,0275) por 20×, e a medida **não depende de
  decaimento** (o que media articulação).
- **Não é identidade fechada**: falta piano acústico cru, e acorde exige outra
  medida (onset por corda / fluxo espectral).

## Material de uso real (Instagram, 2026-12-08)

Sete gravações do dono, baixadas dos reels (44,1 kHz).

### Correção de método: o piso de ruído

A primeira versão usou o **percentil 10 do RMS** como piso. Isso só vale quando a
gravação tem **silêncio**: em música contínua o percentil é a passagem mais baixa
da música, não o ruído — e o veredito saiu **errado** ("piano real e piano+violão
inutilizáveis"). O estimador correto é o **mínimo estatístico por bin de
frequência** (percentil 10 do espectro ao longo do tempo). Refeito:

| gravação | SNR (mínimo espectral) |
|---|---|
| piano solo (SampleTank, celular) | 24,8 dB |
| piano acústico real (alemão de cauda, filho gravou) | **14,7 dB** |
| piano + violão sem mixagem | 15,5 dB |
| banda inteira (guitarra) | 13,7 dB |
| guitarra ao vivo (solo + banda) | 12,6 dB |
| teclado/órgão ao vivo (Roland) | 10,9 dB |
| violões (3) | 14,5 dB |

**Todas são usáveis** (SNR ≥ 10,9 dB). A regra que fica: medir o piso pelo
**mínimo espectral**, não pelo RMS; e em música contínua não existe "silêncio"
para estimar.

### Flatness do ataque por material

| material | notas | mediana | p10–p90 |
|---|---|---|---|
| SampleTank direto / pelo mic | — | 0,0001–0,0022 | — |
| **piano acústico real (alemão de cauda, celular)** | 171 | **0,0017** | 0,0007–0,0047 |
| violão (mesma cadeia do mic) | — | 0,0058–0,0175 | — |
| **violões (3, ao vivo)** | 988 | **0,0043** | 0,0011–0,0136 |
| **guitarra ao vivo (solo + banda)** | 420 | **0,0104** | 0,0020–0,0442 |
| **teclado/órgão ao vivo (Roland)** | 907 | **0,0210** | 0,0048–0,0680 |
| piano + violão (misturado) | 336 | 0,0390 | 0,0100–0,1205 |

**O piano acústico real — alemão de cauda, na gravação do filho — cai junto da biblioteca (0,0017)** — o confundidor de
produção é menor do que eu temia. E a ordem é estável: **piano < violões <
guitarra < órgão**.

**O limite é a sobreposição por nota:** o p90 do piano (0,0047) passa o p10 dos
violões (0,0011). A separação vale pela **mediana do arquivo/stem**, não por nota
isolada:

| classe | mediana | decisão |
|---|---|---|
| piano (acústico, biblioteca, stem) | 0,0001–0,0022 | **teclado/piano** |
| violões / guitarra / órgão | 0,0043–0,0275 | **não-piano** |
| fronteira | 0,0028–0,0035 | **abster** |

A margem é apertada contra os violões (0,0043 × 0,0022 = ~2×) e folgada contra a
guitarra (12×). Para virar constante do motor, falta **mais de um arquivo por
classe** — hoje é 1 por instrumento.

**A mistura piano+violão não se atribui** (0,0390): sem separação, a feature mede
os dois juntos. É o mesmo motivo pelo qual ela é aplicada a **stem**, não ao mix.

## Lote de 10 gravações do dono (baixadas em 2026-12-08)

Arquivos em `~/Downloads/` com data de **2026-12-08** (18:22–18:36), convertidos
a 48 kHz mono. SNR (mínimo espectral) e flatness mediana do ataque:

| arquivo | SNR | notas | flatness |
|---|---|---|---|
| `violão_sampleTank` | 35,2 dB | 190 | **0,0030** |
| `Guitarras, violões reais, bateria loop…` | 25,5 dB | 384 | **0,0062** |
| `voz e violão real` | 22,9 dB | 687 | 0,0227 |
| `Necessito do seu amor - IBG - Jeferson Lopes` | 14,2 dB | 1140 | 0,0244 |
| `100percent_SampleTank4` | 42,4 dB | 341 | 0,0030 |
| `Project 1` | 11,7 dB | 1116 | 0,0790 |
| `AUD-20220415-WA0009` | 22,4 dB | 499 | **0,0000** |
| `Harmonia_20220207_21h09m` | 27,2 dB | 410 | **0,0000** |
| `8 de nov 16.10` | 27,6 dB | 184 | 0,0001 |
| `PTT-20220513-WA0065` (opus) | 19,7 dB | 389 | 0,0192 |

> **Nota de escopo:** os outros 25 arquivos de `~/Downloads` são de **2026-11-21**
> (mixes de Oficina G3 e David Quinlan, já usados no WER) — **não** fazem parte
> deste lote. Servem só de contexto: como mix, dão 0,016–0,204, o que confirma
> que a feature não se aplica ao mix.

### O achado: o violão de sampler não vira "piano"

**`violão_sampleTank` = 0,0030** — contra **0,0001–0,0022 do piano** (biblioteca e
alemão de cauda, medidos antes) e **0,0043 do violão real**. Um violão
**amostrado** mantém o ataque ruidoso do instrumento, **não** herda a limpeza da
biblioteca: a hipótese "a feature mede biblioteca × instrumento" cai. A
biblioteca reduz um pouco (0,0030 × 0,0043), mas não zera.

**Mas ele cai dentro da faixa de abstenção** (0,0028–0,0035) — o gate não o chama
de piano; **abdica**. É o comportamento desenhado.

### O que o lote confirma e o que não resolve

- **Confirma a ordem em arquivos independentes**: piano (0,0000–0,0022) < violão
  (0,0030–0,0062) < guitarra/voz (0,010–0,024) ≪ mix (≥0,016).
- **A margem piano × violão é apertada**: 0,0022 × 0,0030 = **1,4×**.
- **Dois arquivos dão 0,0000** (`AUD-20220415`, `Harmonia`) com harmonicidade
  0,84 e 0,61 — tonais demais, ataque sem ruído: provavelmente **sintético/MIDI**.
  Precisam de rótulo; sem ele não entram como classe.
- **`100percent_SampleTank4` também dá 0,0030** — se for demo multi-instrumento,
  sai da classe de piano; se for piano, entra na faixa do violão.

## Correção (2026-12-08): o que é solo e o que é mix

Os rótulos do dono e duas confirmações mudaram a leitura **outra vez**: o reel
novo tem **backtrack** (neosoul), o `PTT` tem **voz no começo**, e o
`Guitarras, violões reais…` tem **loop de bateria e vozes**. Confrontando com o
que é **instrumento sozinho**:

| material | solo? | flatness |
|---|---|---|
| piano SampleTank 4 — Berlin Grand (reel *Ousado Amor*) | **solo** | 0,0001 |
| piano SampleTank (pedal) — `AUD`, `Harmonia` | **solo** | 0,0000 |
| **piano acústico alemão de cauda** (gravação do filho) | **solo** | **0,0017** |
| piano SampleTank (captura de ontem) | **solo** | 0,0001–0,0022 |
| violão SampleTank | **solo** | 0,0030 |
| violão real (captura C3–C5, mesma cadeia) | **solo** | 0,0043–0,0058 |
| guitarra — reel com backtrack neosoul | **mix** | 0,0001 |
| guitarra — `PTT` (voz + guitarra) | **mix** | 0,0192 |
| guitarra — reel ao vivo (banda) | **mix** | 0,0104 |
| guitarra/órgão/baixo/loop — `Project 1` | **mix** | 0,0790 |

**Em material solo, piano (0,0000–0,0022) × violão de aço/eletrificado
(0,0030–0,0058) se separa** — margem **1,4–2,6×**, apertada mas consistente.

**A exceção declarada é o violão de nylon.** O `8 de nov 16.10` — violão real,
**cordas de nylon**, dedo, solo — dá **0,0001**, dentro da faixa do piano. Não é
erro de medição: é o nylon (ataque macio) somado ao toque de quem também toca
piano. **A separação piano × violão não vale para nylon.** Em banda/popular o
nylon é raro (estudo e peça clássica), mas quando aparece o gate tem de **abdicar**,
não afirmar.

**Um indício de nylon existe, e é só indício:** o material escuro tem pouca
energia acima de 2 kHz — `8 de nov` **0,0044**, `violão_sampleTank` 0,0124,
violões de aço **0,036–0,165**, guitarra ao vivo 0,042. A ordem é a esperada, mas
o sampler cai no meio e o valor depende do registro e da unha — **não é detector
validado**; serve, no máximo, para acionar a abstenção.

**Guitarra não foi medida isolada.** Os 0,0001 a 0,0790 vêm de mixes, e o
conteúdo do mix (backtrack, voz, banda) domina o ataque — inclusive o reel com
backtrack dá 0,0001, o que não é a guitarra sozinha. A sobreposição que eu
reportei **comparava mix com solo** — era erro de método, não da feature.

**Portanto:** o gate está **indeterminado para guitarra** e **medido apenas para
piano × violão em solo**. Ele não está retirado; ele não foi provado nem refutado
na classe que importa para o produto (a guitarra).
