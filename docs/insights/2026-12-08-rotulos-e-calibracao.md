# Rótulos do material e calibração de timbre (2026-12-08)

**Pergunta do dono:** *"Todo o material que disponibilizei servirá de treino,
rotulando por família e instrumento; se possível calibrar o timbre, rotular."*

**O que foi feito:** 22 arquivos de `~/Music/kentron-amostras/` rotulados com a
evidência **medida** (`identidade_dump` + centroide/flatness com portão de
energia), separados em **17 confirmados** e **5 sem instrumento confirmado**. O
manifesto legível por máquina é
[`2026-12-08-rotulos-amostras.tsv`](2026-12-08-rotulos-amostras.tsv).

---

## 1. Correção de leitura: o que o dump chamava de "ataque"

O campo `ataque` do `Veredito` é a **flatness do ataque (0–20 ms)** — não o tempo
de subida. O `ataque_ms` existia e não era impresso; agora o dump mostra os dois:

```text
família Teclado · ataque_ms 0 · flatness_ataque 0.0015 · modulação 17 cents · retenção 0.94
```

**Medido em material real: `ataque_ms` = 0–1 ms em todos os 22 arquivos.** A
regra "subida ≥ 200 ms ⇒ 1b" foi calibrada num **pad sintético** (700 ms) e no
piano (20 ms); em gravação real o ataque é sempre rápido. Ou seja: a regra do
tempo de subida **não** é o que separa órgão de piano no material do dono — o que
separa ali é a **modulação + retenção**, e por isso o órgão cai em *Indefinido*
(abstenção) em vez de ser forçado numa classe.

## 2. A calibração: a cadeia de gravação varia mais que o instrumento

Mediana por arquivo, com centroide e flatness calculados **só em janelas acima de
−40 dB do pico**. Sem esse portão, silêncio (espectro plano) leva a flatness a
~1 — foi o caso do `captura_sampletank_piano`, que dava **0,97** antes do portão.

| instrumento | arquivos | segundos | centroide (Hz) | retenção |
|---|---|---|---|---|
| piano | 6 | 603 | **636** | 0,24 |
| órgão | 2 | 224 | **1257** | 0,38 |
| violão | 5 | 267 | **1640** | 0,26 |
| guitarra | 4 | 259 | **1009** | 0,38 |

**O número que importa não é a mediana — é a dispersão dentro da classe:**

| piano | centroide |
|---|---|
| `captura_piano_extremos_digital` | 584 Hz |
| `captura_sampletank_piano` | 633 Hz |
| `piano_C4` | 623 Hz |
| `ig_C8ztYqzxbhV` (Berlin) | 638 Hz |
| `ig_Clm-63TgcdF` (alemão) | 957 Hz |
| `captura_piano_extremos_mic` | **1238 Hz** |

O **mesmo piano** varia **584 → 1238 Hz** conforme a captação (linha ×
microfone). A faixa intra-classe do piano (2,1×) é **maior** que a distância entre
a mediana do piano (636) e a da guitarra (1009). **Nenhum centroide calibrado
separa as famílias** — o que confirma, agora com o material inteiro, o achado
anterior de que espectro não separa piano de violão (2,4% de diferença no C4).

**Consequência para o produto:** calibração de timbre serve para **rotular um
stem isolado com a cadeia declarada** (a mesma gravação), não para decidir
instrumento entre gravações diferentes. É a mesma conclusão da
[análise de timbres importados](2026-12-08-timbres-importados-identidade-ou-separacao.md),
agora medida em 22 arquivos.

## 3. Uma nota não basta para a regra de família

`piano_C4`, `orgao_C4`, `violao_C4`, `violao_C6` e `metal_C4` saem
**`Indefinido`, 0 notas**: `familia()` exige **≥ 3 notas isoladas** (gap ≥ 0,35 s)
e um arquivo de 2–5 s com uma nota não as tem. Isso é a **abstenção funcionando**,
mas limita o uso: para calibrar por nota é preciso uma **variante da regra para
nota única**, ainda não escrita. Os cinco continuam válidos como **alvo de
treino** (uma nota de piano é piano), só não como evidência de família.

## 4. Os cinco arquivos sem instrumento confirmado

Medidos como Corda/Indefinido, mas o instrumento não é o mesmo do rótulo de
nenhum grupo. Ficam **fora do treino** até o dono dizer o que são:

| arquivo | medida | hipótese |
|---|---|---|
| `ig_Ceew2sdAFXj` | Corda, flatness 0,006, retenção 0,41, 14 notas indefinidas | guitarra ou violão? |
| `ig_Cgn1NaIgArM` | Corda, retenção 0,84, 33 notas sustentadas | guitarra com sustain? |
| `ig_CiakjxsgY3v` | Indefinido, flatness **0,084**, retenção 0,96 | pad/sintetizador? |
| `ig_CtF0jf5ghvn` | Indefinido, retenção 0,74, modulação 54 | órgão/pad? |
| `ig_CtFzV2nAjLf` | Corda, flatness 0,050, modulação 35 | guitarra? mix? |

**Por que não chutar:** os cinco estão exatamente na fronteira em que a regra
abstém (modulação alta com retenção alta). Rotulá-los por palpite contaminaria o
treino com o erro que o motor evita.
