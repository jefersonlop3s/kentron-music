# Baseline de identidade no corpus de 58 — o que o material existente resolve (2026-12-12)

**Pergunta:** com o corpus atual (55 violões + 3 piano), dá para resolver a
identidade do instrumento? **Resposta curta:** o material resolve **nylon × aço**
como protótipo (90,9% por gravação), **não resolve piano × cordas** (0/3 piano) e
**não toca no par violão × guitarra limpa** (não há guitarra limpa no corpus).
O produto continua na **abstenção**; o que o material compra é o **método** e a
régua para a próxima feature.

## Método

- **58 gravações** do conjunto derivado `validacao-violaos` (44,1 kHz, mono
  derivado), rótulo por pasta: `nylon` (14), `aco` (41), `piano` (3).
- **Segmentação por nota:** onsets do `librosa` (backtrack), janela de **0,6 s**
  por nota; 14.150 notas no total (7.574 nylon · 6.499 aço · **77 piano**).
- **88 features por nota:** MFCC (20, média+desvio), contraste espectral (6
  bandas), croma (12), centroide, largura de banda, rolloff, flatness e ZCR —
  todos de **forma** espectral (sem nível absoluto).
- **Validação por gravação, não por nota:** `leave-one-recording-out`; o modelo
  treina nas notas das outras gravações e a decisão é **por arquivo** (média das
  probabilidades das notas). É a pergunta do produto: “que instrumento é esta
  gravação?”, não “que instrumento é esta nota”.
- **Modelo:** Random Forest (300 árvores, `class_weight=balanced`) +
  `StandardScaler`. É um baseline; não é o modelo final.

## Resultado

| tarefa | acurácia por gravação | acerto por classe |
|---|---|---|
| **nylon × aço** (55, **sem normalização**) | **90,9%** | aço **38/41** · nylon **12/14** |
| **3 classes** (58) | 87,9% | aço 38/41 · nylon 13/14 · **piano 0/3** |
| **piano × cordas** (58) | 87,9% | cordas 51/55 · **piano 0/3** |

- **Nylon × aço funciona como protótipo:** 50 de 55 gravações certas, com
  validação por gravação. É o primeiro número que **usa o corpus inteiro** e não
  uma feature escolhida a dedo.
- **Piano não funciona:** 0/3 gravações; o modelo confunde piano com nylon. São
  **3 gravações e 77 notas** contra 14.150 notas de corda — o material não
  sustenta a classe.
- **A acurácia de 3 classes é enganosa:** 87,9% é quase todo aço/nylon; o piano
  fica em 0%. Não apresentar 87,9% como “identidade resolvida”.

## 3. O teste que decide: normalização por gravação

O 90,9% acima foi medido **sem normalizar** e não é o teste certo: ele mistura
canal, sala e nível com o instrumento. O teste correto é **cross-estilo e
cross-modelo com o teste balanceado** (nylon de fora incluído) e cada feature
**normalizada dentro da própria gravação** (z-score das notas do arquivo), o que
remove o offset de captação. Resultado:

| teste | acurácia | balanceada | nylon | aço |
|---|---|---|---|---|
| **stroke → arpejo** (teste: arpejo + 7 nylon de fora) | **96,0%** | **97,2%** | 7/7 | 17/18 |
| **arpejo → stroke** (teste: stroke + 7 nylon de fora) | **100%** | **100%** | 7/7 | 19/19 |
| **L series → FG/FS** (teste: FG + 7 nylon de fora) | **95,7%** | **96,9%** | 7/7 | 15/16 |
| **FG/FS → L series** (teste: L + 7 nylon de fora) | **100%** | **100%** | 7/7 | 22/22 |

- **O material existente resolve nylon × aço**: o modelo generaliza para um
  **estilo** que não viu e para uma **série de modelos** que não viu, acertando
  também os 7 nylon de fora. O 90,9% bruto era o número errado; o cross
  balanceado é **96–100%**.
- **A normalização é a peça que faltava** — não mais material. Sem ela, o
  cross-estilo caía (7/18 num sentido); com ela, sobe para 17/18 e 19/19.
- **O modelo tem de ser não linear:** uma regressão logística no mesmo conjunto
  prevê tudo como aço (balanced 0,50); Random Forest é o protótipo que funciona.
  Isso importa para o produto: o descritor precisa de um modelo (RF/ONNX/MLP),
  não de uma fórmula linear.
- **O que continua fora:** piano **0/5** e guitarra limpa **7/9** (as 9 gravações
  são de **uma** guitarra/cadeia); o par violão × guitarra limpa segue
  **abstinente** até haver gravações independentes.

## 4. Os 17 pianos novos: a classe que faltava

O dono acrescentou `amostras_pianos_teclados/pianos/`: **17 gravações, só piano**
(204,7 min; uma compilação de 147 min foi truncada em 15 min para a análise, e
cada arquivo contribui com no máximo 200 notas). São **covers/interpretações**;
o rótulo é `piano`; nenhum nome de obra é publicado; a referência fica só no
manifesto local, se houver.

Com os 17 novos + os 5 antigos (**22 gravações de piano**), o mesmo protocolo
(normalização por gravação, Random Forest, validação por gravação):

| tarefa | acurácia | balanceada | piano | nylon | aço | guitarra limpa |
|---|---|---|---|---|---|---|
| **3 classes** | **88,3%** | **84,3%** | **19/22** | 10/14 | 39/41 | — |
| **4 classes** | 87,2% | 82,7% | **19/22** | 10/14 | 39/41 | 7/9 |

- **O piano agora funciona:** 19 de 22 gravações certas (86,4% de recall). O 0/5
  anterior era **tamanho de classe**, não falta de feature; com 22 gravações o
  modelo aprende.
- **O que ainda confunde:** 2 piano viram aço e 1 vira nylon; 2 aço viram nylon e
  4 nylon viram aço. É a faixa de **abstenção** que o produto deve usar; o modelo
  não precisa ser onisciente.
- **Guitarra limpa continua em 7/9** — e as 9 são de **uma** guitarra/cadeia. O
  par violão × guitarra limpa **não** está resolvido; para isso faltam gravações
  independentes, não mais piano.
- **O material de piano e de nylon × aço está completo para calibração.** O
  material novo melhorou a **recall interna** (elétrica 12/14, nylon 12/15), mas
  a **validação externa** (Ana ao vivo) falhou e os **mixes** passaram no gate de
  voz. O que falta é **lote externo/ao vivo** e um **gate de mix instrumental**,
  não mais violão de estúdio.

## 5. O material novo: elétrica, nylon e os mixes

O dono acrescentou **5 guitarra elétrica** (Alexander Guitar, solo; triagem com
voz 0,0–0,1%), **2 nylon** (Ilona, estúdio; Ana Vidovic, concerto ao vivo) e **3
mixes de guitarra + banda** (Little Wing, Messing around, Voodoo Child).

| tarefa | acurácia | balanceada | piano | nylon | aço | elétrica |
|---|---|---|---|---|---|---|
| 3 classes + Ilona | 88,5% | 85,6% | 18/22 | **12/15** | 39/41 | — |
| 4 classes + elétrica nova | 87,0% | 84,0% | 18/22 | 11/15 | 39/41 | **12/14** |
| cordas × elétrica (14) | 87,1% | 82,3% | — | 11/15 | 39/41 | 11/14 |

- **A elétrica melhorou de 7/9 para 12/14** (+5) com as 5 gravações solo novas;
  **o nylon melhorou de 10/14 para 12/15** (+2) com a Ilona. O piano oscilou
  19/22 → 18/22 (ruído de uma gravação).
- **A validação externa falhou:** o concerto da Ana Vidovic (nylon ao vivo, sala
  diferente, 0,4% de voz) foi previsto como **piano** (0,352) contra nylon
  (0,239). O cross dentro do corpus não generaliza para uma gravação ao vivo; o
  número interno é **calibração**, não prova externa.
- **Os mixes são um furo do gate, não material de identidade:** Little Wing e
  Messing around são **guitarra + bateria + baixo** (stems: drums 35%, guitar
  34%, bass 30% no Little Wing; bass 36%, guitar 33%, drums 22% no Messing), mas
  a triagem os marcou **“aceita”** porque ela mede **voz** (0,0% e 1,7%), não
  banda. O modelo de identidade os chamou de **aço**. O **detector de mix
  instrumental** foi medido e implementado (2026-12-12) no `triagem_amostras.py`:
  a fração do stem de **bateria** mede **22,1–36,0%** nos quatro mixes (inclui o
  Watchtower) × **≤1,0%** em 44 fontes com stems; limiar **5%**, provado nos dois
  sentidos. Falta levá-lo à identidade no produto.

## 6. Ana Vidovic: 15 cortes só de música — e o teste que não passa

Cortei o concerto em **15 trechos de 30 s**, removendo aplausos/falas pelos
intervalos de baixa harmonicidade e pico de ruído (flatness > 0,12 ou RMS < −45
dBFS); cada trecho foi rotulado **`nylon`** e nomeado `nylon_ana_01…15` (sem nome
de obra). O trecho de 2 min usado antes (5:00) já estava **dentro de música** —
não era aplauso.

**Modelo atual, sem treinar na Ana:**

| previsão | trechos |
|---|---|
| `nylon` | **1/15** |
| `aço` | 9/15 |
| `piano` | 5/15 |

A probabilidade de nylon ficou em **0,21–0,32**, sempre abaixo do vencedor; o
trecho de 2 min também saiu `piano`.

**Treinando com 10 cortes e testando nos 5 de fora (mesmo concerto):**

| previsão nos 5 | resultado |
|---|---|
| `nylon` | **0/5** |
| `aço` | 3/5 |
| `piano` | 2/5 |

E os **10 cortes no treino não melhoraram as classes existentes** (3/4 classes:
88,5% → 84,8%; piano 18→17, nylon 12→11). Ou seja: **cortar voz/aplauso é
necessário, mas não resolve**; o modelo não reconhece o **timbre/sala ao vivo** do
violão clássico, e forçar o rótulo no treino não generaliza — só dilui.

**O que a Ana é:** a **validação externa** que expõe o limite. Ela não deve entrar
no treino para “fazer o número subir”; deve ficar como teste de fora. O caminho
para o ao vivo é **domínio/representação** (mais gravações ao vivo, adaptação de
domínio, features invariantes à sala), não mais cortes da mesma gravação.

## 7. O treino final (50 features, ONNX, com abstenção)

O treino foi feito no material próprio do dono, **sem a Ana e sem os mixes**
(eles são validação externa). O modelo final usa **50 features** — as 20 DCT do
log-power (média e desvio) + os 5 escalares (centroide, largura, rolloff 0,85,
flatness, ZCR) em média/desvio. O contrato está em
[model card](2026-12-12-model-card-identidade.md).

| item | valor |
|---|---|
| gravações / notas | **92 / 13.543** |
| classes | piano **22** · nylon **15** · aço **41** · elétrica **14** |
| features | **50** por nota (DCT cepstral 20 + 5 escalares, média/desvio) |
| normalização | **z-score por gravação**, dentro do ONNX |
| modelo | Random Forest 80 árvores, profundidade 12, folha 5; ONNX **5,38 MB** |
| LOOCV por gravação | **89,1%** · **87,5% balanceada** |

**Confusão (linha = verdade):** piano 18/22 · nylon 12/15 · aço 39/41 · elétrica
13/14. Os erros são vizinhos: 2 piano→nylon, 2 piano→aço; 3 nylon→aço; 2
aço→nylon; 1 elétrica→nylon.

**Confiança e abstenção:**

| limiar | cobertura | acurácia no coberto |
|---|---|---|
| 0,40 | 73,9% | **94,1%** |
| **0,45** | **42,4%** | **100%** |
| 0,50 | 12,0% | 100% |

**Validação externa (Ana, 15 cortes + 2 min):** com **0,40**, **2/16** passam
(previstos como aço, errados); **14/16 abstêm**. Com **0,45**, **todos abstêm**.
**Mix Little Wing:** `maxp` **0,433** — abstém em 0,45; em 0,40 seria aço (o gate
de mix continua necessário).

**Artefato:** `~/Music/kentron-amostras/modelo-identidade/` —
`modelo50_preproc.onnx` (5.380.580 bytes; sha256 `fa3c3bed…`), `modelo50.joblib`,
`metricas50.json`, `features.txt`. **Features em Rust:**
`crates/mir_engine/src/identidade_descritor.rs` (teste dourado sintético,
tolerância 2%); **inferência ORT:** `classificar_notas`; **prova:**
`cargo run --release --example identidade50 -- <audio.wav> <modelo50_preproc.onnx>`.
O modelo **não está integrado** ao produto: falta a chamada na tela/motor e a
decisão do limiar (ADR-0019); o peso não é distribuído (ADR-0027 pendente).

**Recomendação:** **limiar 0,45** (100% no que cobre; 42,4% de cobertura) e o gate
de mix; 0,40 serve para pesquisa, mas aceita os 2 erros da Ana. A decisão é da
ADR-0019.

## O que o resultado significa## O que o resultado significa

1. **O material existente é suficiente para nylon × aço.** O cross-estilo e o
   cross-modelo, com normalização por gravação e teste balanceado, dão **96–100%**
   — inclusive nos nylon de fora. A ressalva é de **escopo**: é material (nylon ×
   aço), não família (violão × guitarra limpa); e o modelo é não linear.
2. **Piano × cordas não está resolvido** porque faltam **gravações de piano**:
   3 vídeos curtos não são uma classe. Para o produto, a abstenção é a resposta
   correta; para treinar, precisa de **≥6 gravações de piano** na mesma cadeia
   (ou o sampler e o piano real antigos, que somam 3 arquivos e ainda é pouco).
3. **Violão × guitarra limpa não está resolvido**: o corpus tem 9 arquivos
   limpos de **uma** guitarra/cadeia; o modelo acerta 7/9, mas aprende a guitarra,
   não a identidade. Sem ≥6 gravações limpas em cadeias diferentes, a ADR-0019
   manda **abster** nesse par.
4. **Guitarra com efeito** é o caso que a ADR-0019 resolve por **descritor de
   cadeia**: o efeito é o rótulo; não precisa de identidade de instrumento.

## Como resolver de verdade (com o material e com o que falta)

### O que dá para fazer agora

- **Nylon × aço como descritor de material** — o cross balanceado passou
  (96–100%). Implementar exige um **modelo não linear** (RF/ONNX/MLP) e a
  **normalização por gravação** no motor, com a **ADR-0017** (licença/tamanho/
  portão) e a **ADR-0019** (saída + abstenção). Não é uma fórmula linear.
- **Abstenção** no resto: a regra de 2026-12-12 (37 `Corda` / 1 `Teclado` / 19
  `Indefinido`; 0 cordas → `Teclado`) já impede o falso “teclado” em corda.

### O que falta para fechar a identidade

| pergunta | material que falta | por quê |
|---|---|---|
| **piano × cordas** | **nada** — 22 gravações, 19/22 | o material novo resolveu a classe |
| **violão × guitarra limpa** | **≥6 gravações de guitarra limpa** (DI e amp, modelos diferentes) | o corpus só tem uma guitarra/cadeia; 7/9 não é identidade |
| **nylon × aço** | **nada** — o material existente passou no cross balanceado | 96–100% com normalização por gravação |
| **validação externa** | gravações que **não** entraram no treino | o cross já usa estilo/modelo de fora; falta um lote independente |

### O caminho técnico, em ordem

1. **Nylon × aço está resolvido como protótipo** (96–100% cross balanceado com
   normalização por gravação). O próximo passo é **implementar o descritor**:
   features + normalização por gravação + modelo não linear (RF/ONNX/MLP), sob
   **ADR-0017** e **ADR-0019**, com abstenção fora da confiança.
2. **Piano entrou** (22 gravações; 19/22; 3 classes 88,3%). **Guitarra limpa**
   continua fora: 9 gravações de uma guitarra; sem gravações independentes, a
   abstenção é a resposta para o par violão × guitarra limpa.
3. **Validação externa:** o cross já usa estilo/modelo de fora; falta um lote que
   nunca entrou no treino (idealmente as 36 tomadas do runbook) para dizer o
   número final.
4. **Não** usar o mesmo corpus como treino e validação; o 96–100% é cross dentro
   do corpus, não prova externa.

## O que não prometer

- **Não** dizer que 87,9% “resolve a identidade”: piano 0/3.
- **Não** usar o corpus como validação e treino ao mesmo tempo; o número de
  90,9% é **calibração**, não prova externa.
- **Não** chamar nylon × aço de “violão × guitarra”: é **material**, não família;
  a guitarra limpa não está no experimento.
- **Não** dizer que a guitarra limpa está resolvida: 7/9 de uma guitarra. O
  piano **está** resolvido como protótipo (19/22), com abstenção na faixa de
  confusão.
- **Não** publicar dados nem nomes de obras; o corpus é material próprio do dono,
  para treino interno, rótulo de instrumento (cover/interpretação só com
  referência, sem publicar o nome).
