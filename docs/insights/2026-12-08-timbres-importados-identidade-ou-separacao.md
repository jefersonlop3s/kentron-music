# Timbres importados: identidade ou separação? (piano/teclado × violão/guitarra)

**Data:** 2026-12-08
**Origem:** o dono: *"o que os timbres importados nos ajudam a definir e ter uma
separação do mix para teclado/piano de violão/guitarra?"*
**Material:** `~/Music/kentron-amostras/` — `piano_C4`, `violao_C4`, `violao_C6`,
`orgao_C4`, `metal_C4` (uma nota por instrumento; duas do violão) e os stems
corrigidos do *Tudo é Teu*.

---

## 1. O que a medição mostra

**Espectro não separa piano de violão.** Na mesma nota (C4), as features dão
praticamente o mesmo número:

| amostra | centroide | flatness | rolloff 85% | crest | harmonicidade |
|---|---|---|---|---|---|
| piano_C4 | **423 Hz** | 0,0000 | 539 Hz | 1,92 | 0,91 |
| violao_C4 | **413 Hz** | 0,0000 | 516 Hz | 2,14 | 0,91 |
| violao_C6 | 1202 Hz | 0,0000 | 1055 Hz | 1,80 | 0,95 |
| orgao_C4 | 905 Hz | 0,0000 | 1055 Hz | 2,07 | 0,91 |
| metal_C4 | 707 Hz | 0,0000 | 1055 Hz | 2,02 | 0,91 |

O centroide difere **2,4%** e o resto empata. Nenhuma combinação dessas features
separa o par — e `flatness`/`crest` também não separam teclado de corda.

**O envelope separa.** O que distingue é o **decaimento** (RMS depois do pico,
relativo a ele):

| amostra | ataque (10→90%) | @100 ms | @300 ms | @600 ms |
|---|---|---|---|---|
| **piano_C4** | 20 ms | **0,83** | **0,43** | 0,14 |
| **violao_C4** | 20 ms | **0,31** | **0,15** | 0,18 |
| violao_C6 | 20 ms | 0,38 | 0,11 | 0,15 |
| órgão_C4 | 700 ms | 0,85 | **0,88** | 0,88 |
| metal_C4 | 440 ms | 0,94 | **0,95** | 0,92 |

- **piano × violão:** 0,83 × 0,31 em 100 ms e 0,43 × 0,15 em 300 ms — o piano
  **sustenta** o que o violão já perdeu. É a feature que carrega a identidade.
- **teclado sustentado (órgão) e guitarra com efeito (metal):** decaimento ~0,9 e
  ataque **lento** (440–700 ms) — formam uma terceira classe, não um par.

**Nos stems corrigidos, a vizinhança espectral é ambígua** (e isso é diagnóstico,
não falha):

| stem (*Tudo é Teu*) | centroide | vizinho mais próximo |
|---|---|---|
| piano | 441 Hz | violao_C4 (0,58) · piano_C4 (0,69) |
| guitar | 1636 Hz | violao_C6 (1,02) |
| vocals | 778 Hz | **violao_C6 (0,45)** |
| drums | 187 Hz | violao_C4 (0,91) |

Até o **vocal** cai perto de uma amostra de violão: nas features espectrais, o
"vizinho mais próximo" não decide nada. A identidade precisa do **envelope por
nota**, e um stem é polifônico — segmentar as notas é o passo que falta.

## 2. A resposta

**Timbre importado define IDENTIDADE, não separação.**

1. **Não separa o mix — e não pode.** As features descrevem uma **fonte
   isolada**; num mix elas medem a mistura (o decaimento de um instrumento não
   existe quando outros tocam junto). Separar é problema de **máscara/modelo**
   (é o que o Demucs faz), não de pós-processamento.
2. **Define o rótulo do stem já separado** — e a **abstenção**: se o envelope não
   é de nenhuma classe conhecida, o produto não afirma instrumento (a regra do
   violão × guitarra limpa).
3. **Define o alvo de um separador multi-target.** Para separar piano de guitarra
   **no mix** é preciso um modelo treinado com esses timbres como alvo — os
   áudios importados são exatamente a **supervisão** que falta (é o E-002).

## 3. O que falta para virar número

- **Mais de uma nota por instrumento** (acordes, outros registros, staccato ×
  sustentado, palheta × dedo): com 1–2 amostras por classe não há como validar
  classificador — só demonstrar a margem.
- **Segmentação de nota no stem** para medir o decaimento por evento (os onsets
  do motor já existem; falta o envelope por evento).
- **Confronto com o rótulo do separador:** os stems do *Tudo é Teu* têm piano
  441 Hz e guitar 1636 Hz — compatíveis com "piano" e "violão" por centroide,
  mas **não é prova**; o teste é o envelope por nota contra o timbre importado.

**O que não se afirma:** que as amostras importadas sejam suficientes para o
produto (são 5, de uma nota) nem que "piano" e "violão" sejam inseparáveis em
geral — a medição é destas amostras e deste par de classes.
