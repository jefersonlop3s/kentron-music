# "Guitarra com efeito": o que o efeito deixa medível (2026-12-08)

**Pergunta:** dá para separar **guitarra limpa** de **guitarra processada**?

**Material controlado:** a **mesma Stratocaster (Tagima Stela)**, o mesmo
guitarrista — `Cmjs4QRBE59` (limpa, "sem nada") × `CmkBsu6BXyx` (reverb + delay +
overdrive). É o melhor par que existe para a pergunta: instrumento e mão iguais.

## O que mediu (por nota, mediana)

| feature | limpa | com OD+delay+reverb | razão |
|---|---|---|---|
| **energia > 2 kHz** | **0,0004** | **0,0079** | **20×** |
| cauda (RMS 300–600 ms / 0–100 ms) | 0,714 | 0,936 | 1,3× |
| crest (pico/RMS) | 2,28 | 2,88 | — |
| eco (autocorr. do envelope 150–600 ms) | 0,17 | 0,14 | — |

**O overdrive deixa marca clara:** 20× mais energia acima de 2 kHz (harmônicos
que a distorção gera). A **reverb** aumenta a cauda em ~30%. O **delay** não foi
detectado pelo eco de envelope — a medida não pegou o período (ou o delay está
fora da janela).

## O confundidor que impede fechar

A toma **limpa é escuríssima**: 0,0004 de energia > 2 kHz — mais escura que o
**violão de nylon** (0,0044) e muito mais que os violões de aço (0,036–0,165).
Isso não é típico de guitarra limpa: sugere captação distante, timbre no grave,
pickup do braço ou tom fechado. Então parte dos 20× pode ser **registro/tom**, não
só o efeito.

## O que validaria

**Uma tomada só, com o pedal desligado e ligado**, na mesma frase e no mesmo
registro (ex.: 4 compassos em C4–C5, 10 s limpo + 10 s com OD+delay). Com isso:

- a energia > 2 kHz e a cauda passam a medir **o efeito**, não o registro;
- o eco do delay entra com um período conhecido (dá para medir o tempo do delay);
- o rótulo "guitarra elétrica com efeito" ganha número, como o do piano × corda.

## O que já se pode afirmar

- **O efeito é medível** — não é impressão: a distorção gera harmônicos (20×) e a
  reverb estende a cauda.
- **A regra de produto existente** (*guitarra processada → "com efeito"*) tem
  base física; o que falta é separar o efeito do **timbre base** — e isso exige o
  par na mesma frase.

## O par controlado (mesma tomada, pedal ligado/desligado) — 2026-12-08

Gravação de 18,9 s com **clean e overdrive na mesma tomada**, corte em ~9,5 s
(SNR 15,6 dB; 2 amostras no teto, desprezível). Por nota (mediana):

| feature | limpa (0–9,3 s) | overdrive (9,7–18,9 s) | razão |
|---|---|---|---|
| **energia > 2 kHz** | **0,0318** | **0,1659** | **5,2×** |
| cauda (300–550 ms) | 0,943 | 0,982 | — |
| crest | 3,01 | 4,04 | 1,3× |

**O overdrive confirma o efeito na mesma tomada: 5,2× mais energia > 2 kHz** —
sem mudar o registro, o violão, a sala ou o microfone. É a confirmação que faltava
do lado do efeito. A **cauda não separa** (as duas metades já soam ~0,95 — a
guitarra sustenta); o **crest** sobe 34% (não é o esperado de compressão, mas é
consistente com o ataque mais duro).

### O limite que o par também mostra

O efeito é detectável **dentro da mesma tomada/timbre**, mas **não em absoluto**:
a toma processada dos reels de ontem deu **0,0079** — *menor* que a limpa limpa
desta tomada (**0,0318**). Ou seja: **a variação entre tomadas é maior que o
efeito**. Um limiar absoluto de "com efeito" (ex.: HF > 0,05) erraria nas duas
pontas.

**Consequência:** o rótulo "guitarra com efeito" precisa de **contexto** — a
distribuição do HF daquele instrumento naquela gravação (o efeito aparece como
salto), ou de um **modelo treinado** com pares limpo/processado. Não é uma
constante de uma linha, como o ataque e a modulação foram.

**O que fica medido:** o efeito **existe e é grande** (5–20×), e a regra de
produto (*processada → "com efeito"*) tem base física. O que **não** fica é um
limiar absoluto — e isso é uma diferença real entre a classe 3 e as classes 1/2,
que têm limiar medido.

## Segunda tomada: clean+reverb × distortion (2026-12-08)

19,2 s, SNR 33,3 dB. A tomada tem três trechos: **clean + reverb** (≈0–9,6 s),
um trecho grave (≈10–12,4 s, HF 0,0008) e **distortion** (≈12,4–19,2 s).

| feature | clean + reverb | distortion | razão |
|---|---|---|---|
| **energia > 2 kHz** | **0,0070** | **0,1192** | **17×** |
| cauda (300–600 ms) | 0,947 | 1,019 | — |
| **decaimento 100→400 ms** | **−2,3 dB** | **−0,5 dB** | 4,6× mais lento |
| crest | 3,38 | 3,05 | −10% |

**Dentro da tomada, o efeito é grande: 17×** de energia acima de 2 kHz. E
apareceu uma segunda marca: a distorção **segura a nota** (decai −0,5 dB contra
−2,3 dB em 300 ms) — compressão; o crest cai 10%, na mesma direção.

> **Correção (2026-12-08, informação do dono):** esta tomada tem **dois
> guitarristas**, os dois com **Gibson Les Paul Studio** — o modelo é o mesmo,
> mas **a mão é diferente**. E a comparação "distorção 17× × overdrive 5,2×" que
> eu escrevi é **inválida**: são tomadas com **guitarras e guitarristas
> diferentes** (a outra é outra guitarra/outra mão). O que vale é **dentro** de
> cada tomada (5,2× e 17×), não entre elas. É o mesmo erro de comparar condições
> diferentes — o terceiro nesta sessão.

**A reverb não se mede pela cauda**: 0,947 × 1,019 — a guitarra já sustenta, e o
decay natural cobre o da reverb. Para medir reverb seria preciso uma nota curta
(palm mute) ou medir a difusão espectral do rabo, não a energia.

**O limite continua o mesmo:** sem limiar absoluto (a variação entre tomadas
supera o efeito). O que esta tomada acrescenta é o **decaimento** como segunda
marca. **Overdrive × distorção não se compara** entre estas tomadas — guitarra e
mão diferentes: para isso seria preciso o mesmo guitarrista, na mesma guitarra,
com os três pedais.

## O rótulo falado × o som medido (2026-12-08)

O dono: *"o camarada fala distorção, mas soa quase como um overdrive"*. O vídeo
tem 61 s e **nomeia** os efeitos; a fala foi transcrita com tempo e os trechos
medidos:

| trecho (o que ele **diz**) | duração | energia > 2 kHz | decay 100–400 ms |
|---|---|---|---|
| **COROS** | 3,5–13,5 s | **0,136** | +0,4 dB |
| **"DISTORÇÃO"** | 14,5–25,5 s | **0,057** | −0,3 dB |
| DELAY | 26,5–30 s | 0,0035 | +1,1 dB |
| TRÊMOLO | 48,5–60 s | 0,0016 | −2,4 dB |

Referências medidas antes: **clean 0,007 · overdrive 0,166 · distortion 0,119**.

**O trecho que ele chama de "distorção" (0,057) é mais escuro que o próprio
trecho de chorus (0,136) e que o overdrive medido (0,166)** — está na faixa de um
overdrive leve, não de distorção. A orelha do dono estava certa; o **rótulo**
está errado (ou o efeito é suave de propósito).

**A lição de método é maior que o caso:** rótulo falado **não** é verdade de
treino. Se um classificador for treinado com os nomes que o vídeo diz, ele aprende
**a fala do demonstrador**, não o som. O material rotulado para o E-002 tem de ser
**medido** (como os pares limpo × processado), não nomeado.

## Música + explicação: overdrive, distorção e fuzz (2026-12-08)

Vídeo de 61,6 s, **a mesma música e a mesma guitarra** com os três efeitos, e a
explicação por cima. Transcrição (pt): *"mesma música, mesma guitarra e três
distorções diferentes: overdrive, distorção e fuzz"*; *"a linha entre o overdrive
e a distorção é bem difícil de entender"*; *"fuzz: mais distorcido que o pedal de
distorção, mas mais claro"*.

Medido por trecho (música + fala misturadas):

| trecho | > 2 kHz | centroide |
|---|---|---|
| **overdrive** (0–18 s) | **0,117** | 859 Hz |
| **distorção** (18–43 s) | **0,108** | 776 Hz |
| **fuzz** (43–61,6 s) | **0,199** | 1035 Hz |

**Overdrive e distorção medem o mesmo** (0,117 × 0,108) — exatamente o que o
apresentador diz ser "difícil de entender". O **fuzz é distinto** (0,199, ~1,8×
acima) e mais agudo, coerente com "mais distorcido, mas mais claro".

**Consequência para o modelo:** a classe 3 ("com efeito") é **uma classe só** —
overdrive e distorção não se separam de forma confiável nem na mesma guitarra. O
**fuzz**, sim, é o separável dentro da classe 3. Não é preciso distinguir OD ×
distorção para o produto; se um dia for, o critério seria o fuzz (HF alto + mais
"cru"), não a magnitude do OD × distorção.

## Quatro pedais, mesma guitarra e mesma mão: a feature certa é o centroide (2026-12-08)

Vídeo de 149,7 s: **PSR Custom 24, mesmo guitarrista, mesmo amp**, quatro pedais
BOSS em sequência — **boost, overdrive, distorção, fuzz** — com narração entre as
demonstrações. Medido **só nos intervalos sem fala** (fala: 27–35, 57–67, 81–88,
111–121 s):

| trecho | > 2 kHz | **centroide** | rms |
|---|---|---|---|
| boost (35–57 s) | 0,0236 | **722 Hz** | 0,105 |
| overdrive (67–81 s) | 0,0339 | **681 Hz** | 0,117 |
| distorção (88–111 s) | 0,0263 | **516 Hz** | 0,110 |
| fuzz (121–149 s) | 0,0355 | **425 Hz** | 0,091 |

**O HF > 2 kHz não ordena o ganho** (boost 0,024 · distorção 0,026 · OD 0,034 ·
fuzz 0,036 — quase todos iguais). **O centroide ordena**: 722 → 681 → 516 → 425 —
quanto mais saturação, **mais escuro** (harmônicos de baixa ordem, compressão e,
no fuzz, o caráter fechado). É o oposto do que as tomadas anteriores sugeriam
(onde a "distorção" aparecia 17× mais brilhante) — e mostra que **o HF era a
feature errada**: ele mede o timbre/registro, não o ganho.

**Consequência para a classe 3:** o cue relativo deve ser o **centroide**
(queda com o ganho) + o **decaimento** (compressão), não a energia > 2 kHz. E
continua **relativo**: entre tomadas, o centroide também varia com registro e
timbre.

**De passagem:** a transcrição **alucinou** no trecho de fuzz (121–149 s): passou
a repetir *"the end of the day is a lot of the time"* — o ASR inventando texto
sobre música instrumental, o mesmo modo de falha que o gate vocal trata.
