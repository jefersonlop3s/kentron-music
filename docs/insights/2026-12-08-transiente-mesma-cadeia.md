# Transiente de ataque na MESMA cadeia: piano × violão (2026-12-08)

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

**O piano acústico real — um alemão de cauda — cai junto da biblioteca (0,0017)** — o confundidor de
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

## Lote de 35 gravações do dono (2026-12-08)

Arquivos em `~/Downloads/` (opus/mp3/m4a), convertidos a 48 kHz mono. Medidos
SNR (mínimo espectral) e flatness mediana do ataque:

| # | arquivo | SNR | notas | flatness |
|---|---|---|---|---|
| 34 | **`violão_sampleTank`** | 35,2 dB | 190 | **0,0030** |
| 13 | **`Guitarras, violões reais, bateria…`** | 25,5 dB | 384 | **0,0062** |
| 35 | `voz e violão real` | 22,9 dB | 687 | 0,0227 |
| 02 | `100percent_SampleTank4` | 42,4 dB | 341 | 0,0030 |
| 04 | `AUD-20220415-WA0009` | 22,4 dB | 499 | **0,0000** |
| 14 | `Harmonia_20220207` | 27,2 dB | 410 | **0,0000** |
| 03 | `8 de nov 16.10` | 27,6 dB | 184 | 0,0001 |
| 17–30 | Oficina G3 (13 faixas) | 14–22 dB | 935–1556 | **0,071–0,204** |
| 05–12, 15, 31, 33 | David Quinlan (11 faixas) | 13–24 dB | 410–3409 | 0,016–0,152 |
| 32 | `Project 1` | 11,7 dB | 1116 | 0,079 |

### O achado: o violão de sampler não vira "piano"

**`violão_sampleTank` = 0,0030** — contra **0,0001–0,0022 do piano** (biblioteca e
alemão de cauda) e **0,0043 do violão real**. Ou seja: um violão **amostrado**
mantém o ataque ruidoso do instrumento, **não** herda a limpeza da biblioteca.
Isso derruba a hipótese "a feature mede biblioteca × instrumento": ela mede o
**instrumento**, com a biblioteca reduzindo um pouco (0,0030 × 0,0043).

**Mas o violão amostrado cai dentro da faixa de abstenção** (0,0028–0,0035). É
exatamente o comportamento desenhado: o gate não o chama de piano — **abdica**.

### O que o lote confirma e o que ele não resolve

- **Confirma a ordem em arquivos independentes**: piano (0,0000–0,0022) < violão
  (0,0030–0,0062) < guitarra/voz (0,010–0,023) ≪ mix (0,02–0,20).
- **O mix não se mede**: as 13 faixas de rock dão 0,071–0,204 — é a banda, não
  um instrumento. A feature é para **stem**, não para o mix (coerente com o que
  já se sabia).
- **`AUD-20220415` e `Harmonia` dão 0,0000** com harmonicidade 0,84/0,61 —
  tonalidade altíssima e ataque sem ruído: provavelmente **sintético/MIDI**, não
  gravação acústica. Precisam de rótulo antes de entrar como classe.
- **A margem piano × violão é apertada**: 0,0022 × 0,0030 = **1,4×**. A banda de
  abstenção salva o caso, mas o limiar não é folgado.
