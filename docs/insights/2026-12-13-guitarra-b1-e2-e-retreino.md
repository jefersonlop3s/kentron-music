# Guitarra em B1–E2 e o retreino com as notas reais (2026-12-13)

**Status:** medido e integrado. O material real (violão + guitarra em B1–E2)
substitui o pitch bend no treino; o corpus fica em **97,83% OOF** e o material
novo em **9/10 OOF** (10/10 in-sample). O **DI limpo** é a exceção e fica aberto.

## O material de guitarra

Em `guitarra_capturas/`, 5 takes de 48 kHz/24 bits/2 canais, ~262 s cada,
cobrindo **B1, C2, Db2, D2, Eb2 e E2** (dedos, unhas, palheta):

| take | processamento |
|---|---|
| `Guitarra_B1,C2,Db2,E2_DI_…` | **DI** (cru, sem amp) |
| `…_Amplitube_Clean_…` | amp/cab clean |
| `…_Amplitube_Fuzz_…` | fuzz |
| `…_Amplitube_Distortion_…` | distorção |
| `…_Amplitube_Overdrive_…` | overdrive |

## O que o modelo anterior fazia

O modelo do pitch bend (sem ter visto as notas reais) deu **4/5 guitarra**:

| take | decisão | p(piano) | p(guitarra) |
|---|---|---|---|
| Clean | guitarra | 0,206 | 0,513 |
| **DI** | **piano** | **0,589** | 0,242 |
| Distortion | guitarra | 0,278 | 0,491 |
| Fuzz | guitarra | 0,234 | 0,538 |
| Overdrive | guitarra | 0,267 | 0,542 |

O **DI limpo** (pickup cru, sem amp) nas notas graves foi chamado de **piano** —
o confundidor conhecido "guitarra limpa × piano". O amp/cab clean passa porque a
coloração muda o timbre.

## O retreino com as notas reais

Juntando os **10 takes** (5 violão + 5 guitarra) ao corpus, sem o pitch bend:

| conjunto | OOF | in-sample |
|---|---|---|
| corpus (92 gravações) | **97,83%** (90/92) | — |
| material novo (10 takes) | **9/10** | **10/10** |

- O **corpus não regride** (97,83%).
- O material novo acerta **9/10 no OOF**; o único erro é o **DI** (held out →
  piano). In-sample, o DI é guitarra (0,767) — o modelo viu a nota.
- A calibração pública foi **refeita** com o modelo novo: ECE **0,013**
  (coeficientes em `calibrar_publico`).

## O DI limpo fica aberto

O DI é o teste honesto: uma gravação **nova** de guitarra limpa (outro captador,
outra guitarra) pode cair no piano. O `p_piano` do DI é **0,589** — logo acima do
limiar 0,50. O que fecha:
- **mais material de DI limpo** (outras guitarras/captadores) para o modelo
  aprender o timbre do pickup cru; e/ou
- uma feature de **ataque/resíduo** que separe o martelo do piano da palheta.

Até lá, o DI é uma **abstenção desejável** que o produto ainda não faz: o certo
seria **não chamar de piano** um DI limpo duvidoso. Fica registrado como aberto.

## Modelos

| modelo | bytes | sha256 |
|---|---|---|
| piano | **2.786.983** | `40d1bcc2…` |
| material | **5.361.869** | `99bc0cf0…` |

## Referências

- [Violão B1–E2](2026-12-13-violao-baixo-b1-e2-medido.md).
- [ADR-0036](../adr/0036-notas-abaixo-de-e2-captura.md) (protocolo das 4 notas).
- [Port e onsets](2026-12-13-port-invariantes-e-app-onsets.md) §9 (calibração).
