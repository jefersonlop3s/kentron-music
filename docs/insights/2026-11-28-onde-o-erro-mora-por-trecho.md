# Insight — Onde o erro mora: por música, por trecho, e por quê

**Data:** 2026-11-28 · **Autoria:** sessão de engenharia · **Escopo:** análise **por trecho** das 17 músicas com verdade, sobre a decodificação de **`-tp 0,4`** (o melhor instrumento medido) · **Questão do dono:** em quais músicas e em quais trechos os algoritmos vão melhor e pior, por quê — e se vale **corrigir por trecho** em vez de globalmente.

**Método (sem a verdade no detector):** alinhamos **palavra a palavra** a letra do dono ao fluxo do ASR (**Needleman-Wunsch**, cobertura 0,587 contra 0,205 do cursor guloso), o que dá a cada **linha** da letra uma janela de tempo no áudio; o **WER da linha** sai da comparação da linha com as palavras do ASR naquela janela; e a **atividade de voz** vem do `silencedetect` (−35 dB, 0,5 s). 616 linhas e 1.726 erros no total.

## O erro está concentrado — a premissa da correção por trecho se sustenta

| piores linhas | carregam |
|---|---|
| 10% (61) | **30,2%** do erro |
| **20% (123)** | **53,9%** |
| 30% (184) | 72,0% |
| 50% (308) | 95,1% |

**20% das linhas carregam 54% do erro** — três vezes a fatia uniforme. Há onde mirar.

## Por que os trechos vão mal: o ASR **derruba** a linha

| trecho | linhas | WER por linha |
|---|---|---|
| com voz ≥ 0,5 na janela | 421 | **0,301** |
| **derrubada** (nenhuma palavra do ASR casou) | **194 (31%)** | **1,000** (por definição) |

- **Das 261 linhas ruins (WER > 0,8), 74% são derrubadas** ou têm janela sem voz.
- **Das 267 linhas boas (WER < 0,2), 100% passam** o detector.

**Isto é um detector utilizável sem a verdade: precisão ≈ 99%, recall ≈ 74%.** Não é um palpite — é a contagem de linhas em que o alinhamento **não achou nenhuma palavra**. E ele é exatamente o nosso modo de falha declarado (**omissão**), agora medido **por trecho**: a cobertura de 0,587 significa que **41% das palavras da letra não têm tempo**.

## Por que as músicas vão mal: quanto da faixa é VOZ

| música (tp 0,4) | WER | voz | linhas derrubadas | fala/total |
|---|---|---|---|---|
| *Vinho e Pão* | **0,201** | 0,89 | 11% | 172s/192s |
| *Raridade* | 0,204 | 0,95 | 5% | 283s/299s |
| *Perdão* | 0,261 | 0,78 | 21% | 212s/272s |
| *Aos Pés da Cruz* | 0,292 | 0,79 | 20% | 193s/244s |
| *Juntos como família* | 0,324 | **1,00** | **0%** | 286s/287s |
| *Desde os confins* | 0,729 | **1,00** | **0%** | 229s/229s |
| *O Verbo* | 0,836 | 0,43 | **57%** | 109s/254s |
| *Maior é Jesus* | **0,867** | **0,37** | **63%** | 115s/314s |

**Correlações:** **WER × voz média da música = −0,62**; **WER × fração de linhas derrubadas = +0,63**. ⚠️ **Mas ver a correção abaixo: as duas são a MESMA coisa** — a primeira é a segunda contada duas vezes.

**O "especial" das músicas ruins é a razão entre instrumento e canto** — e o mecanismo é direto: **onde não há voz, o ASR inventa, e a linha que devia ser cantada ali é derrubada**. *O Verbo* tem só **43%** da duração em voz e derruba **57%** das linhas; *Maior é Jesus*, **37%** e **63%**.

**Mas há um segundo modo de falha, e ele separa o VAD da resposta:** *Juntos como família* e *Desde os confins* têm **voz 1,00 e 0% de derrubadas** — e WER **0,324** contra **0,729**. Mesmo perfil de atividade de voz, resultados muito diferentes ⇒ existe falha **de escuta** (timbre, mixagem, andamento) que **não** é explicada por "onde há voz". Fica nomeada, não explicada.

## A variante do VAD que faltava: testada e **reprovada — pelo instrumento errado**

"Pular trechos sem voz mantendo as janelas de 30 s" (áudio só com fala + decodificação normal, `-tp 0,4`): 2 empates e 5 piores nos primeiros 10 casos, e **a coluna que denuncia é a cobertura de "fala"**: *O Verbo* **253 s de 254 s**, *Diante de Ti* 261 s de 265 s.

> **O `silencedetect` encontra SILÊNCIO, não AUSÊNCIA DE VOZ.** Neste repertório os trechos instrumentais são **música (alta)**, não silêncio — então a variante quase não mudou o áudio, e o que mudou o WER foi **o re-encode das emendas**, não o VAD.

**O instrumento certo para "onde está a voz?" nós já produzimos: a energia do stem vocal do Demucs** (`vocals.wav`). É a próxima medição — e é ela que dá o sinal por trecho da proposta do dono.

## CORREÇÃO (mesma data): um artefato meu, e o que sobra depois dele

**O erro:** nas linhas **derrubadas** (sem casamento, portanto sem janela de tempo) eu gravei **`voz = 0` por construção** — e elas ficaram **dentro** do balde das linhas ruins. Isso contaminou a leitura que eu publiquei primeiro ("o motivador é a fração de voz: boas 0,99 × ruins 0,26").

**A conta refeita, sem as derrubadas:**

| conjunto (só linhas com janela, 422) | silêncio (`silencedetect`) | energia vocal / mix | energia vocal (stem) |
|---|---|---|---|
| boas (WER < 0,2, n=267) | **1,00** | 0,60 | 3604 |
| meio (0,2–0,8, n=88) | **1,00** | 0,58 | — |
| ruins (WER > 0,8, n=67) | **1,00** | 0,62 | 3345 |

**Plano.** Entre as linhas que o ASR **achou**, nenhum traço de áudio — **silêncio, energia vocal absoluta ou proeminência da voz sobre o mix** — separa bom de ruim. E a correlação por música cai de −0,62 para **−0,03** quando se usa a proeminência em vez do "voz binária": **os −0,62 eram o mesmo fato que o +0,63, medido duas vezes** (música com mais linhas derrubadas tem média de "voz" menor **e** WER maior).

**O que sobra, e agora com um sinal só:** **a linha derrubada.**

| detector (sem a verdade) | sinaliza | recall nas ruins | falsos nas boas |
|---|---|---|---|
| **derrubada (nenhuma palavra casada)** | **194** | **74%** | **0%** |
| derrubada **ou** proeminência < 0,4 | 231 | 77% | **9%** |
| derrubada **ou** proeminência < 0,6 | 413 | 87% | **48%** |
| derrubada **ou** proeminência < 0,8 | 549 | 93% | **85%** |

**Acrescentar o critério de energia vocal compra recall pagando caro em falsos positivos.** O detector de uma linha só — **"o ASR não casou nenhuma palavra"** — é o melhor: **74% de recall, zero falso positivo nas boas**. E o **modo de falha "escuta"** (*Juntos* 0,324 × *Desde os confins* 0,729, ambas com proeminência 0,60 × 0,61) **continua sem explicação por nível de áudio**.

**Lição de método, registrada:** um valor **sentinel** (o `0` das linhas sem janela) misturado na mesma média de um valor **medido** produz uma conclusão falsa com aparência de número. Foi assim que "o motivador é a fração de voz" nasceu.


1. **Detector por trecho que já existe:** linha **derrubada** (nenhuma palavra casada) → precisão ≈ 99%, recall ≈ 74%, **sem usar a verdade**.
2. **Substituir o detector de voz:** usar **energia do stem vocal** em vez de `silencedetect` (que mede silêncio) — e re-medir a correlação com o WER por linha.
3. **Correção especializada por trecho** (não global): reprocessar **só** os trechos sinalizados com o método próprio (stem vocal, léxico, `-tp 0,4`) — o alvo medido são os **31% de linhas derrubadas**, que carregam a maior parte do erro.
4. **Limite declarado:** as correlações são **entre músicas** (n=17) e a atividade de voz veio de silêncio; nenhuma das duas coisas sustenta uma regra de produto ainda. Vinculado ao [PENDING](../PENDING.md), à [nota técnica](../runbooks/transcricao-de-letra-experimental.md) e aos [estudos](2026-11-28-segunda-leva-4-projetos-dub-formato-omr-visualizador.md).
