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

## 2. Base2 — o só baixo é a régua; o motor não a alcança

- Os dois arquivos têm **393,0 s** e alinham (correlação de envelope **0,651**,
  lag 0). O `mir` analisa 357 s do só baixo (corta a cauda).
- **O registro real do só baixo:** `pyin` de **30,0 a 290,4 Hz** (B0–D4). O
  `baixo.rs` procura em **40–250 Hz** — **corta os dois lados**: o B0 (30,87) e o
  D4 (293,66)/B3 (247) do agudo.
- **No só baixo, o motor acerta a nota mas desconfia:** só **42%** dos trechos
  têm confiança ≥ 0,40 (o corte de `CONFIANCA_MINIMA`); a mediana é **0,28**.
  Acima de B3, o motor acha **1** trecho (B3, 0,38). A banda não é o único
  problema: o **detector** também.
- **Na banda, a linha estimada erra:** contra o só baixo, a **classe** coincide
  em **45,5%** do tempo e **classe+oitava em 25,6%**. É o tamanho do "a banda
  engana o motor".

## 3. O que isso fecha

1. **O corte do Moises é o que o baixista descreveu** — 250–400 Hz pela metade,
   trechos a −9/−14 dB, e a linha/tonalidade/compasso mudam. O "não se deve
   cortar o áudio" tem número.
2. **A banda 40–250 do `baixo.rs` está errada nos dois extremos**: o baixo de 4
   cordas vai a **G4 (392)** — o D4 do só baixo e o B3 do Naves já ficam fora; o
   5 cordas desce a **B0 (30,87)**. A faixa tem de ser ~**30–400 Hz**, com uma
   **porta de timbre/ataque** para o agudo (onde o baixo é a guitarra/teclas).
3. **A confiança do detector não sustenta a inversão** nem no só baixo (58% dos
   trechos abaixo de 0,40). Antes de nomear `G/B`, o `baixo` tem de **acertar o
   só baixo** — e hoje acerta a classe em 42% do tempo com firmeza.
4. **O só baixo é a régua** para a próxima rodada: a banda/registro novos têm de
   subir a classe e a confiança **no só baixo** primeiro; depois, na banda.
