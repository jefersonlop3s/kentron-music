# A régua do baixo: o Moises corta o agudo, a banda engana o motor

**Data:** 2026-12-03
**Origem:** os quatro áudios do baixista/dono — *Naves Imperiais* (intro, limpo ×
Moises) e *Base2* (banda × só baixo). O dono: *"em Naves Imperiais, nitidamente o
Moises errando o corte das frequências… a so_bass, uma verdadeira aula de como o
baixo deve soar… exatamente o que se espera de um stem para o baixo"*.
**Método:** bandas espectrais e RMS em blocos de 0,5 s (librosa); o `baixo` do
motor em cada arquivo; `pyin` no só baixo; comparação por 0,5 s.
**Status:** medido; a correção do detector (banda/registro) fica como próximo
passo.

---

## 1. Naves Imperiais — o corte do Moises é medível

| banda | limpo (bass + piano) | Moises |
|---|---|---|
| 40–250 Hz | **85,4%** | 93,5% |
| **250–400 Hz** | **10,7%** | **5,1%** |
| 400 Hz–1 kHz | **2,8%** | **0,7%** |
| 1–4 kHz | 0,8% | 0,3% |

- O Moises **corta o agudo do baixo** (250–400 Hz pela metade; 400–1k por um
  quarto) e **atenua trechos inteiros**: a razão RMS Moises/limpo fica em
  **0,20–0,35** em 2–18 s, 32–36 s e 50–54 s (o "trecho mutado" que o baixista
  ouviu) e **>1** em 20–26 s, 38–48 s e 56–66 s (o Moises também **muda o
  equilíbrio**, não só corta).
- **A linha de baixo muda:** comparando o `baixo` do motor nos dois, a **classe**
  coincide em **47,8%** do tempo (39,7% com a oitava). No agudo (≥ E3), são 32 s
  na referência e só **36,5%** de classe certa; o limpo tem **B3**, **Ab3**,
  **Gb3** e **E3**, o Moises **perde o B3**.
- **O tom e o compasso mudam:** o limpo lê **B, 2 batidas**; o Moises **E, 3
  batidas**. O corte do agudo não erra só a nota: erra a tonalidade e o pulso.

## 2. Base2 — o só baixo é a **verdade**; o motor entrega segmento, não a linha

O dono corrigiu a leitura: o `so_bass` **não é um stem** — é o baixo **puro,
retirado da mix**, "tudo o que um baixo deve representar". Ele é a **verdade** da
linha, não uma estimativa.

- Os dois arquivos têm **393,0 s** e alinham (correlação de envelope **0,651**,
  lag 0). O `mir` analisa 357 s do só baixo (corta a cauda).
- **A linha verdadeira** (`pyin` no só baixo, mediana por 0,5 s): **G 144 · Bb 43
  · F 35 · E 30 · C 29 · Gb 21 · Eb 15 · D 10 · Ab 9 · B 9** — uma linha que
  **se move** (G menor/blues), com passagens em Bb, C, E e Gb. Faixa de quadro
  **30,0–290,4 Hz** (B0–D4); a mediana de 0,5 s chega a **Bb3 (234)**.
- **O que o motor entrega no só baixo:** **188 segmentos longos** — `E1`, `G1`,
  `F3` —, não a linha. A confiança mediana é **0,28**; só **24%** do tempo fica
  ≥ 0,40. Contra a linha verdadeira, a **classe** coincide em **17,1%** (13,7%
  com a oitava): o segmento engole as passagens.
- **Na banda**, contra a mesma linha: **16,2%** de classe (3,9% com a oitava).
  O 45,5% que eu tinha medido era **segmento contra segmento** (motor na banda ×
  motor no só baixo) — não era a verdade.
- **A banda 40–250 do `baixo.rs`** corta os dois lados da faixa real (B0 30,87 e
  o agudo 250–290), mas o problema maior é outro: **o `baixo` é por trecho de
  acorde**, e a linha do baixo **não é o acorde**. Para representar "tudo o que
  um baixo deve representar", o motor precisa da **linha por quadro**, não da
  maioria do segmento.

## 3. O que isso fecha

1. **O corte do Moises é o que o baixista descreveu** — 250–400 Hz pela metade,
   trechos a −9/−14 dB, e a linha/tonalidade/compasso mudam. O "não se deve
   cortar o áudio" tem número.
2. **A banda 40–250 do `baixo.rs` está errada nos dois extremos**: o baixo de 4
   cordas vai a **G4 (392)**; o só baixo desce a **B0 (30,87)** e sobe a **D4
   (290)** — os dois fora. A faixa tem de ser ~**30–400 Hz**, com uma **porta de
   timbre/ataque** para o agudo (onde o baixo é a guitarra/teclas).
3. **O `baixo` por trecho de acorde não é a linha.** O motor entrega `E1`/`G1`/
   `F3` longos onde a verdade tem **G/Bb/F/E/C** se movendo; a classe acerta
   **17,1%** do tempo. Antes de nomear `G/B`, o motor tem de entregar a **linha
   por quadro** — e o só baixo é a régua.
4. **O só baixo é a verdade** para a próxima rodada: a linha por quadro + a
   banda/registro novos têm de subir a classe e a confiança **no só baixo** (a
   linha pura) primeiro; depois, na banda.
