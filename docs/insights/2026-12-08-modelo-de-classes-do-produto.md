# Modelo de classes do produto (2026-12-08)

**Decisão do dono:** três classes —

1. **Piano e/ou violão de nylon** (e a pergunta: órgão e pads entram aqui?)
2. **Guitarra limpa e/ou violão de aço**
3. **Guitarra elétrica com efeito**

Confronto com o que está medido. **Duas correções** são necessárias: o **órgão
não cai na classe 1 pelo ataque** (ele é ruidoso, como as cordas), e o **nylon com
vibrato cai na classe 2** — o que é o certo.

## As features e o que cada uma separa

| feature | o que mede | evidência |
|---|---|---|
| **ataque** (flatness 0–20 ms) | ruído do ataque | piano/nylon **0,0000–0,0022** × cordas **0,0030–0,0062**; órgão **0,021** (ruidoso) |
| **modulação** (excursão de altura) | bend/vibrato | cordas **54–84 cents** × piano **22** × aço sem vibrato **6,4** |
| **envelope** (retenção 300 ms) | sustenta ou decai | órgão/pads **0,88–1,07** × piano **0,34–0,62** × cordas **decai** |
| **agudos + cauda** | overdrive/reverb | efeito **20×** mais > 2 kHz; cauda +30% |

## A regra proposta

```
modulação alta (> 45 cents)                 -> CLASSE 2 (corda)      [nylon com vibrato entra aqui]
senão, retenção em 300 ms alta (>= 0,70)    -> CLASSE 1b (teclado sustentado: órgão/pads)
senão, ataque alto (> 0,0028) ou agudos 20x -> CLASSE 2/3 (corda; com efeito se >2 kHz + cauda)
senão                                        -> CLASSE 1a (piano / nylon sem vibrato)
na fronteira (ataque 0,0022–0,0028)          -> ABSTER
```

## Conferindo contra todo o material medido

| material | modulação | envelope | ataque | classe pela regra | certo? |
|---|---|---|---|---|---|
| piano acústico alemão | 22 | decai | 0,0017 | **1a** | ✔ |
| piano SampleTank Berlin | 22 | decai | 0,0001 | **1a** | ✔ |
| piano SampleTank (pedal) | — | decai | 0,0000 | **1a** | ✔ |
| violão **nylon com solo** | **56** | decai | 0,0001 | **2** (modulação) | ✔ |
| violão **nylon base** (sem bend) | baixa | decai | 0,0001 | **1a** | ✗ **gap aceito** |
| violão de aço (escala) | 6,4 | decai | 0,0043 | **2** (ataque) | ✔ |
| guitarra limpa (Strat) | 57,6 | decai | — | **2** | ✔ |
| guitarra blues (Cort) | 54,4 | decai | — | **2** | ✔ |
| guitarra com efeito | 84,2 | cauda longa | — | **3** (agudos+cauda) | ✔ (a confirmar) |
| órgão (amostra + ao vivo) | baixa | **0,88–1,07** | 0,021 | **1b** | ✔ |

## Órgão e pads: **sim, separam** — pelo envelope

O órgão **não** é "ataque limpo": a amostra dá 0,0669 e o ao vivo 0,021 — ele cai
na faixa ruidosa, junto das cordas. Quem o salva é o **envelope**: ele sustenta
(retenção 0,88–1,07 em 300 ms) enquanto o piano decai (0,34–0,62). Então
**órgão/pads entram como 1b**, distinguidos do piano pela sustentação, não pelo
ataque. **Pads não foram medidos** — a classe é esperada, não medida.

## O que é decisão de produto (não medida)

- **Classe 2 junta guitarra limpa e violão de aço** — não temos feature que os
  separe, e a regra do produto já era **abstenção** nesse par. A fusão é honesta.
- **Nylon base = piano** — gap aceito pelo dono (o nylon solo acerta pela
  modulação).
- **Classe 3** é a única que ainda depende de um par controlado (mesma frase,
  pedal ligado/desligado) para virar limiar.
