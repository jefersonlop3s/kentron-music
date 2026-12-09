# PoC do modelo próprio: quatro defeitos encontrados antes do número (2026-12-08/09)

**Pergunta:** *"ou modelo próprio — temos como ter?"* O teto foi medido
(oráculo +9 a +16 dB; Demucs 6s negativo). Este é o PoC: treinar um U-Net de
máscara nas nossas fontes isoladas e medir SI-SDR contra a verdade.

**Veredito curto:** o teto **existe** (+13 dB de oráculo) e a máquina **funciona
dentro de uma gravação** (**+9,56 dB** contra 0,01 do mix), mas com os 17
arquivos isolados **não transfere entre gravações** — e três variações de
modelagem não mudaram isso. O caminho até aqui encontrou **quatro defeitos de
medição** que, se não fossem corrigidos, teriam virado um "não funciona" falso.

---

## 1. Rótulo: o primeiro PoC foi avaliado contra o instrumento errado

A primeira versão usou `/tmp/analise/*.wav` como se fossem fontes isoladas. O
`nomes.tsv` desmente: `14.wav` é *Harmonia_20220207* (pad), não piano; `01.wav` é
`PTT-20220513-WA0065.opus` (nota de voz), não guitarra. **A validação media o
instrumento errado.** Correção: só entra material com identidade **medida**
([rótulos e calibração](2026-12-08-rotulos-e-calibracao.md)).

## 2. Nível: a normalização por pico punha o violão 13 dB abaixo

Medido por classe no mix sintético, antes da correção:

| classe | mix SI-SDR |
|---|---|
| piano | +5,7 dB |
| órgão | +6,5 dB |
| **violão** | **−13,3 dB** |
| guitarra | +1,1 dB |

A causa: normalização por **pico**. O violão é esparso — pico alto, RMS baixo —
então entrava muito mais fraco. A classe mais fraca dominava a média. Corrigido
com normalização por **RMS** por recorte; as quatro classes ficaram em ~0 dB.

## 3. Máscara: o softmax fazia as quatro classes competirem por 1,0

Com `softmax` sobre 4 saídas, o modelo tende a escolher **uma** classe por bin e
**zera a fonte mais fraca** — erro catastrófico de SI-SDR. Trocado por máscaras
**independentes** (`sigmoid`), uma por fonte, com perda na **magnitude**
(|mask·M − S| / Σ|M|), invariante a ganho.

## 4. Objetivo: L1 não ponderado gastava o modelo em bin de baixa energia

A L1 na máscara trata todos os bins igual; os milhares de bins de baixa energia
dominam e o modelo erra os bins que carregam o sinal. Corrigido pela perda na
magnitude relativa à energia da mistura.

## 5. O que sobrou: o modelo aprende a gravação, não o instrumento

Depois das quatro correções, o modelo **não bate o mix** na validação (arquivos
inteiros de fora) e **subajusta no próprio treino**:

| material | modelo | mix | oráculo |
|---|---|---|---|
| validação (4 arquivos de fora) | −0,02 dB | +0,01 dB | **+13,0 dB** |

**Descartadas duas explicações por medição:**

- **Não é normalização:** trocar `BatchNorm` por `GroupNorm` (sem estatística
  acumulada entre lotes) deu −2,5 a −3,5 dB — mesmo resultado. Não era o lote.
- **Não é volume por falta de variação de altura:** o pool aumentado (−4…+4
  semitons, 1.000 recortes) deu o mesmo ~0 dB na validação.

**O teste que isola a causa:** duas fontes, dois arquivos (piano `ig_Clm-63TgcdF`
× guitarra `ig_Cmjs4QRBE59`), treino em misturas aleatórias e validação em
**recortes novos dos mesmos dois arquivos**:

| 2 fontes · mesmos arquivos · recortes novos | modelo | mix | oráculo |
|---|---|---|---|
| piano × guitarra limpa | **+9,56 dB** | 0,01 dB | **+13,15 dB** |

**A conclusão é precisa:** com a mesma gravação, o modelo chega a **73% do
oráculo**. O que ele não faz é **transferir entre gravações** — e as 4 classes
pioram porque o modelo também tem de adivinhar **quais** classes estão na
mistura (2 de 4 são 6 combinações; errar a presença vaza energia para a classe
errada).

**Portanto:** o modelo aprende a **gravação**, não o instrumento. Mais aumento
sobre os mesmos arquivos não resolve isso — o que resolve é **mais gravações**
por instrumento (outros instrumentos, microfones e salas).

## 6. Três explicações arquiteturais, todas descartadas por medição

Antes de atribuir o resultado ao dado, cada hipótese de modelagem foi testada:

| hipótese | teste | resultado |
|---|---|---|
| normalização (BatchNorm preso ao treino) | `GroupNorm` | −2,5 a −3,5 dB — **não era** |
| pouca variação de timbre | aumento −4…+4 semitons, 1.000 recortes | ~0 dB — **não era** |
| ambiguidade de presença (2 de 4 classes) | máscara **condicionada** na classe (estilo CLAPSep) | **−5 a −15 dB** — pior |

**O condicionamento era a aposta mais forte** — ele remove a ambiguidade de
"quais classes estão presentes" e reduz a pergunta a "quanto deste bin é da
classe k". Se o problema fosse a formulação, seria a v4 a funcionar. Ela foi a
**pior**: com a mesma gravação a tarefa é aprendível (+9,56 dB); entre
gravações, nem condicionada.

**Logo, o limite é o número de gravações, não a arquitetura.** O experimento
custa minutos e pode ser repetido quando houver mais material.

## 7. O que isto muda na decisão

- **O modelo próprio é viável** — o teto é grande (+13 dB de oráculo) e a
  máquina acerta **73% do oráculo dentro de uma gravação**. O que não existe
  ainda é um modelo **de instrumento**, e nenhuma variação de treino inventa as
  gravações que faltam.
- **A abstenção continua certa:** o único par que a regra não separa (violão ×
  guitarra limpa) é também o que o modelo tem menos material para aprender.
- **O próximo passo tem nome e é de coleta, não de código:** mais gravações
  isoladas por instrumento (outros instrumentos, microfones e salas). Com o
  material de hoje, o motor deve continuar **abstendo** em vez de separar.
- **O que NÃO se deve fazer:** treinar no material do próprio dono e chamar de
  "modelo de instrumento". O +9,56 dB de mesma gravação é memorização do
  material, e um teste cego em música nova devolveria ~0 — exatamente o viés de
  conjunto de teste que o projeto já conhece.
