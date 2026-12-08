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
