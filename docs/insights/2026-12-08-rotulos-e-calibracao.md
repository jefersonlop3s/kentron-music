# Rótulos do material e calibração de timbre (2026-12-08)

**Pergunta do dono:** *"Todo o material que disponibilizei servirá de treino,
rotulando por família e instrumento; se possível calibrar o timbre, rotular."*

**O que foi feito:** 22 arquivos de `~/Music/kentron-amostras/` rotulados com a
evidência **medida** (`identidade_dump` + centroide/flatness com portão de
energia) e, nos 5 em que a medida abstinha, **ouvidos pelo dono**. Depois, todos
passaram por uma triagem de stems (§5), que encontrou mixes onde a medida não
via. Resultado: **6 arquivos de piano, 4 de guitarra, 5 de violão, 1 nota de
órgão, 5 mixes e 1 guitarra com backtrack**. O manifesto legível por máquina é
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

## 4. Os cinco arquivos: quatro são música inteira (resposta do dono)

O dono ouviu os três trechos de cada um e respondeu:

| arquivo | rótulo do dono | o que ele descreveu |
|---|---|---|
| `ig_Ceew2sdAFXj` | **guitarra limpa** | reverb leve, **com backtrack instrumental ao fundo** |
| `ig_Cgn1NaIgArM` | **mix** | cover (Papo de Loki / banda Resgate): órgão sustentado, bateria com caixa e prato, guitarra distorcida |
| `ig_CiakjxsgY3v` | **mix** | voz e bateria; teclado, violão e guitarra; solo de guitarra |
| `ig_CtF0jf5ghvn` | **mix** | voz, caixa e pratos, três violões de aço |
| `ig_CtFzV2nAjLf` | **mix** | bateria, voz, teclado e guitarra distorcida |

**Quatro de cinco são música inteira** — e o quinto tem acompanhamento atrás
da guitarra, então o alvo está contaminado. **Nenhum dos cinco serve de fonte
isolada**, e a abstenção da regra estava apontando exatamente isso: os quatro
mixes caíram em *Indefinido* ou com retenção alta (0,68–0,96), que é o que uma
mistura de instrumentos produz.

## 5. Triagem por stems: quatro arquivos "isolados" não eram

O separador de 6 stems serve de **detector de mistura**: em música inteira, os
stems de bateria, baixo e voz carregam energia; em fonte isolada, ficam vazios.
Medido em 22 arquivos, com a fração `(drums+bass+vocals)/total` dos stems:

| arquivo | bateria+baixo+voz | veredito |
|---|---|---|
| **mixes rotulados pelo dono** | **53,8% a 82,8%** (mediana 66,9%) | — |
| `ig_CiakjxsgY3v` · `ig_CtFzV2nAjLf` · `ig_Cgn1NaIgArM` · `ig_CtF0jf5ghvn` | 71,9 · 82,8 · 61,9 · 53,8 | **mix** ✔ confere com o ouvido |
| `ig_Ceew2sdAFXj` | 9,9 | guitarra + backtrack ✔ confere |
| **`ig_ChAQawXgOVN`** ("órgão Roland") | **75,9** | **mix** — estava no treino como fonte |
| **`ig_Cktl3vngLJ6`** ("violão nylon") | **21,9** (bateria 21,1) | **suspeito** — precisa do ouvido |
| `ig_Clm-63TgcdF` · `ig_C8ztYqzxbhV` | 14,6 · 3,6 | piano isolado |
| `ig_Cmjs4QRBE59` · `ig_CmkBsu6BXyx` · `ig_CsxMwNHAlFJ` | 1,9 · 0,6 · 2,9 | guitarra isolada |
| `captura_piano_extremos_digital` · `_mic` · `sampletank` | 7,2 · 15,0 · 0,5 | piano isolado |
| `captura_violao_mic` · `violao_real_escala` | 19,2 · 5,7 | violão isolado |
| `metal_C4` · `orgao_C4` | 0,5 · 5,6 | nota única isolada |

**Duas correções que valem mais que a tabela:**

1. **O "órgão Roland" é música inteira.** Ele era o **único** órgão do treino do
   PoC — ou seja, a classe "órgão" treinou com uma música completa como alvo. O
   resultado de 4 classes **não é evidência de generalização**; é um experimento
   com alvo errado.
2. **O "violão nylon" é suspeito** (21,9%, com 21,1% de bateria): pode ser
   violão com percussão ou um trecho de música.

**Limite do detector, medido:** `violao_C6` marca **92,4%** — uma nota aguda
pinçada é atribuída a bateria. A triagem vale para material **sustentado e
polifônico**; nota única não é entrada válida (e já estava fora do PoC por
duração < 4 s).

**O que sobra de fonte isolada de verdade:** piano 5 arquivos, guitarra 4, violão
3 (+2 notas) e **órgão apenas 1 nota de 4,9 s**. Para um separador de 4 classes,
**não existe gravação sustentada de órgão** — esse é o bloqueio concreto, e é
mais específico que "falta dado".

## 6. Recalibração da triagem: voz, não banda (2026-12-09)

A triagem foi calibrada na **soma de banda** (`drums+bass+vocals`). Com o material
novo ela **reprovou tomadas solo de guitarra** (43%, 50,8%, 52,2%, 52,9%) — falso
positivo. A causa, medida por stem: o separador joga as **cordas graves da
guitarra no stem "bass"** (34–52%) e o ataque em "drums". A soma de banda não
distingue guitarra de música.

O que separa é a **voz**:

| conjunto | votos de voz (stem `vocals`) |
|---|---|
| mixes rotulados (5) | **17,2% – 51,3%** (mediana 35,9%) |
| fontes (25 arquivos, incl. as guitarras do Reaper) | **0,0% – 3,2%** |
| duo instrumental (violão + órgão, SampleTank) | 0,0% — pego por piano 49,5% + guitarra 47,4% |

**Regra atual:** voz ≥ 8% ⇒ mix; voz 4–8% ⇒ suspeita (nenhum arquivo caiu aí);
piano e guitarra ambos ≥ 25% ⇒ mix (duo sem voz); < 10 s ⇒ nota única.

**Reclassificações:** `ig_Cktl3vngLJ6` (o "violão nylon" marcado como suspeito)
passa a **fonte** — voz 0,6%; os 21,9% de banda eram o **ataque da guitarra** no
stem de bateria. As 8 tomadas do Reaper (6/12) passam a **fonte**.

**Limites declarados:** um mix **instrumental** com bateria e baixo e sem voz
passaria como fonte (não há caso no acervo); e a triagem vale para material
sustentado, não para nota única (nota aguda pinçada engana o separador).


