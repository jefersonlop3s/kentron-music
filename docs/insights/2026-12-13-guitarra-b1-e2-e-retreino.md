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

## O teste do DI (só ele, com as duas funções)

Rodando **só o DI** pelos dois ONNX:

| modelo | decisão | p(piano) | p(guitarra) |
|---|---|---|---|
| pitch bend (antigo) | **piano** | 0,589 | 0,242 |
| notas reais (atual, in-sample) | **guitarra** | 0,157 | 0,767 |

O pitch bend **não** aferiu o DI (piano). O modelo atual acerta **in-sample**
(viu o DI), mas no **OOF** (DI held out) ele volta a piano — 9/10. Testei também
a receita **v2 completa** (50 + invariantes + F0 + rel_f0) no material real: o
DI **continua piano** no OOF (9/10). Os invariantes **não fecham** o DI.

## Por que o piano não separa do DI limpo

O piano **soa** diferente, mas as features do modelo não capturam a diferença no
DI limpo:

| feature (mediana) | DI gtr | piano (corpus) | elétrica (corpus) |
|---|---|---|---|
| `f_ataque_flatness` | **0,000001** | 0,000011 | 0,000102 |
| `f_decai_h1_db_s` | −3,10 | −4,96 | −3,13 |
| `f_am_desvio_db` | 0,25 | 2,06 | 2,45 |
| `f_centroid_mean` | 361 Hz | 790 Hz | 1.389 Hz |

- O **ataque não separa**: o DI é **mais limpo** que o piano (1e−6 × 1e−5). A
  `f_ataque_flatness` foi útil contra a guitarra **processada** (1e−4), não contra
  o DI.
- O **decaimento e o AM** diferem na **mediana** (DI mais lento e mais estável),
  mas o **piano do corpus tem dispersão** que cobre o DI — não há corte limpo.
- O **centroide** do DI é **mais escuro** (361 Hz) que o piano (790 Hz), mas o
  MFCC do DI grave ainda se parece com o piano grave.

**O AM separa no nível da gravação (a ideia da tabela).** O decaimento **não**
separa (o piano cobre a faixa do DI), mas o **AM** (`f_am_desvio_db`) sim: no
nível da **gravação**, o DI tem mediana **0,249** e o piano tem o **mínimo
0,951** (22 gravações); as outras guitarras ficam em 0,95–1,84. Um **veto de
piano com AM < 0,7** atinge **só o DI** e **nenhum piano** do corpus — o DI
passaria a **`Indefinido`** (a abstenção desejada), e o piano continuaria piano.
O custo é computar o invariante de AM por nota no `classificar_material` (o
modelo pitch-free não o usa). Fica como **correção cirúrgica** proposta; ainda
não integrada.

**Conclusão:** o DI limpo é **lacuna de domínio**, não de regra. Fecha com **mais
DI** (outras guitarras/captadores) — o modelo precisa ver o timbre do pickup cru
em vários instrumentos — ou com um **especialista** "piano × DI limpo" treinado
com o decaimento/AM e mais DI. Uma guitarra só não basta para generalizar.

## A caixa dos 3 (implementada): o DI vira guitarra

A ideia da tabela virou **regra medida e implementada**: a caixa
`ataque_flatness < 1e-5` **e** `centroid_mean < 500` **e** `am_desvio_db < 1.0`,
com **fração de notas ≥ 30%**. A validação, com o modelo que **não viu** o DI
(pitch bend):

| gravação | modelo (piano) | fração na caixa | decisão final |
|---|---|---|---|
| **DI** | 0,589 (piano) | **57%** | **guitarra** |
| Clean amp | 0,206 | 24% | guitarra (modelo) |
| `C_Am_Fmaj7` (elétrica) | — | 35% | guitarra |
| piano_03 | 0,945 | 0% | piano |
| piano_06 | 0,882 | 11,7% | piano |
| violão (novo) | — | 0–14% | violão |

O DI deixa de ser piano e passa a ser **guitarra** (não `Indefinido`); o piano
(máx. 11,7%) e o violão (máx. 14,3%) ficam **intactos**. A margem do corte 30% é
2,6× o pior piano e 1,7× abaixo do DI.

**Custo:** o `classificar_material` passa a calcular o **MIDI (YIN)** e os
**invariantes** (ataque/AM) por nota — a classificação de material é sob demanda,
então o custo é aceitável. **Limite:** a caixa é específica ao DI **escuro, limpo
e estável** (as notas graves, pickup cru); um DI **brilhante** (centroide > 500)
não entra e continua a depender do modelo. Uma guitarra validada, não todas.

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
