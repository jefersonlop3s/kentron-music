# Envelope por nota: o que ele decide e onde ele reprova (2026-12-08)

**Motivo:** a medição dos timbres importados mostrou que o **espectro** coloca
piano e violão no mesmo ponto e que o **envelope** separa — nas amostras de uma
nota. O passo natural era medir o envelope **por nota**, no motor, e ver se ele
resolve a identidade dos stems.

**Implementado:** `crates/mir_engine/src/identidade.rs` — onset (o detector de
`onset::detectar`) → pico em 80 ms → retenção em +100 ms e +300 ms → classe com
**abstenção** (`Indefinido` a menos de 0,04 da fronteira). `notas_isoladas` mede
só notas sem outro ataque a menos de **350 ms** (sem isso, um stem polifônico
mede sobreposição). 5 testes, incluindo ataque/decay sintéticos calibrados pelas
amostras reais (τ 90 ms para o violão, 350 ms para o piano).

## O que passou

| material | ret100 | ret300 | classe |
|---|---|---|---|
| `piano_C4` | 0,83 | 0,43 | **Tecla** |
| `violao_C4` / `violao_C6` | 0,31 / 0,38 | 0,23 / 0,11 | **Dedilhado** |
| `orgao_C4` | 1,06 | 1,07 | **Sustentado** |
| `metal_C4` | 0,96 | 1,02 | **Sustentado** |
| stem `drums` (*Tudo é Teu*, notas isoladas) | 0,12 | 0,05 | **28 de 39 Percussivo** |

**5 de 5** amostras importadas corretas; a percussão é o caso mais forte.

## Onde reprova — fora da amostra

**A escala real de violão** (`violao_real_escala_C3-C5_antes_luthier`, 13 notas
isoladas, cada uma soando ~2 s): **11 de 13 caem como `Tecla`**, mediana
0,68 / 0,48 — a classe **errada**.

**Causa:** a feature é o decaimento **relativo ao pico**, e isso depende de
**como se toca** (nota deixada soar, reverb, palheta), não só do instrumento. A
calibração em uma nota curta de violão (τ 90 ms) não sobrevive a uma nota
deixada soar (τ ~0,5 s).

**Nos stems separados também não fecha:**

| stem (*Tudo é Teu*, isoladas) | dedilhado | tecla | sustentado | indefinido | ret300 |
|---|---|---|---|---|---|
| piano | 5 | 4 | 0 | 4 | 0,32 |
| guitar | 2 | 8 | 6 | 5 | 0,61 |
| drums | 10 | 0 | 0 | 1 | 0,05 |

O stem de guitarra não vira "dedilhado" — e a causa é o **vazamento
guitarra↔piano já medido (0,27)**: o stem carrega os dois instrumentos. Não é
falha do envelope; é o material de entrada.

## O que fica

- **Gate útil:** o módulo separa **percussão** e **sustentado** e sabe dizer
  **"não sei"**. É o que o produto pode usar hoje (aviso/abstenção), não um
  rótulo de instrumento.
- **Piano × violão continua aberto** — e não por falta de código: o limiar
  depende da mão. O próximo passo exige features **invariantes ao toque**
  (transiente de ataque, **inarmonicidade** dos partials — o piano é esticado, a
  corda não) e **material real de piano/teclado** para o teste fora da amostra,
  que hoje não existe no acervo (só há uma nota de piano C4 importada).
- **O que não se afirma:** que o parse de decaimento seja inútil — ele é o que
  separa percussão e sustentado, e é o que mediu a margem do par nas amostras.
  O que ele **não** faz é decidir o par em material real.
