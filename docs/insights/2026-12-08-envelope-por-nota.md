# Envelope por nota: mede a **articulação**, não o instrumento (2026-12-08)

**Motivo:** a medição dos timbres importados mostrou que o **espectro** coloca
piano e violão no mesmo ponto e que o **envelope** separa — nas amostras de uma
nota. O passo natural era medir o envelope **por nota**, no motor, e testar fora
da amostra.

**Implementado:** `crates/mir_engine/src/identidade.rs` — onset (o detector de
`onset::detectar`) → pico em 80 ms → retenção em +100 ms e +300 ms → classe com
**abstenção** (a menos de 0,04 da fronteira). `notas_isoladas` mede só notas sem
outro ataque a menos de **350 ms**. As classes descrevem o **envelope**
(`Curto`, `Medio`, `Sustentado`, `Percussivo`, `Indefinido`) — os nomes antigos
(`Tecla`, `Dedilhado`) afirmavam instrumento e foram trocados.

## 1. O que passa

| material | ret100 | ret300 | classe |
|---|---|---|---|
| `piano_C4` | 0,83 | 0,43 | **Medio** |
| `violao_C4` / `violao_C6` | 0,31 / 0,38 | 0,23 / 0,11 | **Curto** |
| `orgao_C4` | 1,06 | 1,07 | **Sustentado** |
| `metal_C4` | 0,96 | 1,02 | **Sustentado** |
| stem `drums` (*Tudo é Teu*, isoladas) | 0,12 | 0,05 | **28 de 39 Percussivo** |

**5 de 5** amostras importadas corretas; a percussão é o caso mais forte.

## 2. Onde reprova fora da amostra

**A escala real de violão** (`violao_real_escala_C3-C5_antes_luthier`, 13 notas
de ~2 s cada): **11 de 13 caem como `Medio`** — a classe errada para o
instrumento. A feature é o decaimento **relativo ao pico**, e isso depende de
**como se toca**.

## 3. O experimento controlado — mesma fonte, duas articulações

Captura feita no **SampleTank 4** (mesmo preset de piano, via saída múltipla
“Kentron Captura” = alto-falantes + BlackHole; 48 kHz, 24 bits; cadeia provada
por correlação **0,98** com um sinal conhecido):

| passagem | notas | ret100 | ret300 | classe |
|---|---|---|---|---|
| **legato** (notas deixadas soar) | 13 | 0,50–0,88 | 0,34–0,62 | **12 `Medio` + 1 `Indefinido`** |
| **staccato** (notas curtas) | 13 | 0,26–0,47 | 0,01–0,05 | **13 `Curto`** |
| acorde sustentado | 2 | 0,84–0,90 | 0,71 | `Indefinido` (fronteira, abdica) |

**O mesmo instrumento muda de classe com a mão.** Isso fecha a questão: o
envelope por nota mede **articulação** (curto/médio/sustentado/percussivo), não
**identidade**. A abstention funcionou no acorde (0,71 é a fronteira de
`Sustentado`).

## 4. Nos stems separados não resolve

| stem (*Tudo é Teu*, isoladas) | curto | medio | sustentado | indefinido | ret300 |
|---|---|---|---|---|---|
| piano | 5 | 4 | 0 | 4 | 0,32 |
| guitar | 2 | 8 | 6 | 5 | 0,61 |
| drums | 10 | 0 | 0 | 1 | 0,05 |

O stem de guitarra não vira "curto" — e a causa é o **vazamento guitarra↔piano já
medido (0,27)**: o stem carrega os dois.

## 5. Bug encontrado no caminho (corrigido)

A captura em **24 bits** (formato WAVE extensible, o que DAW grava) era
**recusada** por `wav::ler_estereo` — o caminho do separador não tratava o GUID
`0xFFFE` (o `ler` tratava). Corrigido com teste
(`ler_estereo_aceita_extensivel_24_bits`). Sem isso, nenhum WAV de 24 bits
entrava no separador.

## 6. O que fica

- **Gate útil:** percussão, curto, médio, sustentado e **“não sei”**. É o que o
  produto pode declarar sem mentir.
- **Piano × violão continua aberto** — e agora está provado que **não é o
  decaimento**. Exige features **invariantes ao toque**: transiente de ataque
  (ruído de martelo × palheta), **inarmonicidade** dos partials e ressonância do
  corpo. E material de **piano acústico** — o SampleTank é biblioteca de sampler,
  não piano acústico (skill de instrumentos).
- **O que não se afirma:** que o envelope seja inútil — ele separa percussão e
  sustentado e é o que mediu a articulação. O que ele **não** faz é decidir o
  instrumento.
