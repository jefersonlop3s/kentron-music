# PoC do modelo próprio: quatro defeitos encontrados antes do número (2026-12-08/09)

**Pergunta:** *"ou modelo próprio — temos como ter?"* O teto foi medido
(oráculo +9 a +16 dB; Demucs 6s negativo). Este é o PoC: treinar um U-Net de
máscara nas nossas fontes isoladas e medir SI-SDR contra a verdade.

**Veredito curto:** o teto existe (+13 dB de oráculo) e a máquina funciona
dentro das gravações de treino (**+11,80 dB**), mas numa **gravação nova do mesmo
instrumento** cai a **−1,67 dB**. O acervo é menor e mais contaminado do que
parecia: **5 dos 22 arquivos são música inteira** — inclusive o único "órgão" — e
**não existe órgão sustentado** no material. O caminho até aqui encontrou quatro
defeitos de medição que, sem correção, teriam virado um "não funciona" falso.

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

## 5.1 Correção: o alvo de "órgão" era música inteira

A triagem por stems ([§5 dos rótulos](2026-12-08-rotulos-e-calibracao.md)) mediu
**75,9%** de bateria+baixo+voz em `ig_ChAQawXgOVN` — o **único** arquivo usado
como órgão. O experimento de 4 classes pediu ao modelo que separasse uma música
inteira chamando-a de órgão.

**Logo, o ~0 dB daquele experimento não é evidência de que o modelo não
generaliza** — é evidência de alvo errado. As três variações arquiteturais
(`GroupNorm`, aumento por semitons, máscara condicionada) rodaram com o **mesmo
alvo contaminado** e não podem ser lidas como teste de arquitetura.

O que continua valendo: o teste de **2 fontes limpas** (piano `ig_Clm` ×
guitarra `ig_Cmjs`, ambos < 2% de banda), com **+9,56 dB** em recortes novos dos
mesmos arquivos. Ele mostra que a máquina funciona; não mostra transferência
entre gravações, porque a validação é dos mesmos arquivos.

## 5.2 O teste que decide: 2 classes limpas, validação em outra gravação

Só fontes com **< 15% de banda**: piano (`ig_Clm`, `captura_piano_extremos_digital`,
`captura_piano_extremos_mic`, `captura_sampletank_piano`) × guitarra
(`ig_Cmjs4QRBE59`, `ig_CmkBsu6BXyx`, `metal_C4`). A validação são **outras
gravações de cada classe** (piano Berlin `ig_C8ztYqzxbhV`, guitarra com efeito
`ig_CsxMwNHAlFJ`), que o modelo nunca vê:

| | modelo | mix | oráculo |
|---|---|---|---|
| **treino** (mesmas gravações, recortes novos) | **+11,80 dB** | 0,00 | +16,84 |
| **validação** (gravação de fora) | **−1,67 dB** | +0,01 | +13,13 |

**O contraste é o resultado:** +11,80 dB nas gravações que o modelo viu e
**−1,67 dB** numa gravação nova do **mesmo instrumento**. Com alvo limpo o padrão
se repete — **não era o órgão contaminado**. O modelo decorre a gravação
(70% do oráculo) e não transfere o instrumento.

## 6. As variações de modelagem (não conclusivas, alvo contaminado)

Rodaram com o alvo de órgão errado, então **não valem como teste de
arquitetura**; ficam registradas porque o número é o número:

| hipótese | teste | resultado |
|---|---|---|
| normalização presa ao treino | `GroupNorm` | −2,5 a −3,5 dB |
| pouca variação de timbre | aumento −4…+4 semitons, 1.000 recortes | ~0 dB |
| ambiguidade de presença | máscara **condicionada** na classe (estilo CLAPSep) | −5 a −15 dB |

Depois do teste limpo da §5.2, a hipótese de que o problema é arquitetura
perdeu o sentido: o mesmo modelo, nos mesmos passos, chega a **70% do oráculo**
dentro das gravações de treino. O que falta é **gravação de fora**, não
formulação.

## 7. O que isto muda na decisão

- **O modelo próprio é viável** — o teto é grande (+13 dB de oráculo) e a
  máquina acerta **70% do oráculo** nas gravações de treino. O que não existe é
  um modelo **de instrumento**: ele não transfere para uma gravação nova.
- **O bloqueio é concreto e por classe:** piano tem 5 gravações limpas, guitarra
  4, violão 3 (e 1 suspeito) e **órgão tem 1 nota de 4,9 s** — não há uma única
  gravação sustentada de órgão. Uma classe sem gravação não se treina.
- **A abstenção continua certa** — e agora com um motivo a mais: o motor não tem
  como separar o que não aprendeu a reconhecer.
- **O próximo passo é de coleta, não de código:** várias gravações por
  instrumento, com microfones e salas diferentes, e **órgão sustentado** como
  prioridade. Com o material de hoje, o motor deve **abster** em vez de separar.
- **O que NÃO se deve fazer:** treinar no material do próprio dono e chamar de
  "modelo de instrumento". O +11,80 dB de treino é memorização da gravação, e a
  validação de fora devolve −1,67 dB — o viés de conjunto de teste que o projeto
  já conhece.
