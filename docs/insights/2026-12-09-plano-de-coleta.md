# Plano de coleta das amostras (2026-12-09)

**Por que este documento existe:** o PoC mediu que o modelo aprende a
**gravação** e não o instrumento — **+11,80 dB** nas gravações de treino e
**−1,67 dB** numa gravação nova do mesmo instrumento (oráculo +13 a +17). O
limite não é código; é a quantidade e a variedade de **gravações**. E há um
bloqueio duro: **não existe uma única gravação sustentada de órgão** — só
`orgao_C4`, uma nota de 4,9 s.

Este plano diz o que gravar para o próximo lote ser útil, e como ele será
**verificado na chegada** (nada entra como fonte sem passar na triagem).

---

## 1. O que existe hoje (fonte isolada confirmada)

| classe | gravações limpas | durações |
|---|---|---|
| piano | 5 (`ig_Clm`, `ig_C8`, `captura_piano_extremos_digital`, `_mic`, `captura_sampletank_piano`) | 42–195 s |
| guitarra | 4 (`ig_Cmjs`, `ig_Cmk`, `ig_Csx`, `metal_C4`) | 4–123 s |
| violão | 3 (+1 suspeito, `ig_Cktl` 21,9%) | 27–132 s |
| órgão | **0** (só a nota `orgao_C4`, 4,9 s) | — |

**Prioridade 1: órgão sustentado.** Uma classe sem gravação não se treina.

## 2. O que gravar (por gravação, não por minuto)

O que importa é a **variedade de gravação**, não a duração total. Para cada
instrumento, buscar **pelo menos 6 gravações distintas**, com:

- **3 registros** diferentes (grave, médio, agudo) — o timbre muda com o registro;
- **2 captações** diferentes (linha/DI × microfone, ou microfone perto × sala);
- **2 maneiras de tocar** quando o instrumento permitir (palheta × dedo;
  staccato × sustentado; com e sem pedal).

Duração: **30 s a 3 min por gravação** é suficiente. Uma gravação longa não
substitui várias curtas — o modelo precisa de **outras** gravações, não de mais
recortes da mesma.

## 3. O que NÃO gravar (é o que contaminou o lote anterior)

- **Nada com backtrack, playalong ou música ao fundo.** `ig_Ceew2sdAFXj` tinha
  guitarra + base e virou alvo contaminado.
- **Nada de música inteira.** 5 dos 22 arquivos eram mix; o "órgão Roland" era
  uma faixa completa (75,9% de bateria+baixo+voz).
- **Sem reverb** — exceto nas gravações da classe `guitarra_efeito`, onde o
  efeito **é** o rótulo (e aí se declara qual efeito).
- **Sem clipar** (pico em −3 dBFS ou menos) e **sem normalizar por pico**: a
  normalização por pico foi um dos defeitos do PoC (o violão entrava 13 dB abaixo).

> **Nota de 2026-12-12:** o lote do E-002 é de **guitarras e violões**; ele usa
> quatro das seis pastas abaixo (`violao_nylon`, `violao_aco`, `guitarra_limpa`,
> `guitarra_efeito`). O roteiro exato das 36 tomadas — conteúdo, registros, gestos,
> captações e nomes — está em [Gravação das cordas](../runbooks/2026-12-12-gravacao-das-cordas.md).
> As pastas `piano` e `orgao` continuam válidas para um lote futuro.

## 4. Convenção de pasta (o rótulo vem do caminho)

```text
~/Music/kentron-amostras/lote-2027-01/
  piano/            piano_di_medio_01.wav
  orgao/            orgao_linha_grave_01.wav
  violao_nylon/     violao_nylon_mic_agudo_02.wav
  violao_aco/       violao_aco_di_medio_01.wav
  guitarra_limpa/   guitarra_limpa_di_medio_01.wav
  guitarra_efeito/  guitarra_efeito_distorcao_01.wav
```

`<instrumento>_<captação>_<registro>_<n>.wav`, com instrumento entre os seis
nomes acima. Assim o rótulo é o **caminho**, não uma planilha que se desatualiza.

## 5. Critério de aceite (medido, não combinado)

Na chegada, cada arquivo passa por **dois** gates, em ordem:

1. **`tools/ingerir_lote.py`** — a pergunta de **arquivo**, que não precisa de
   modelo: pasta e nome do plano (§4), WAV PCM, 44,1/48 kHz, mono ou estéreo,
   ≥ 10 s, pico ≤ −3 dBFS, nada de clip digital e RMS ≥ −50 dBFS. Ele escreve
   `manifest.tsv` no lote e sai **1** se qualquer arquivo reprovar (**2** se não
   houver WAV). Prova nos dois sentidos em `scripts/prova-ingerir-lote.sh`, que
   roda no `ci-local`.
2. **`tools/triagem_amostras.py`** — a pergunta **musical** (é fonte isolada ou
   mix?):

| veredito | regra | o que fazer |
|---|---|---|
| **aceita** | bateria+baixo+voz **< 15%** e ≥ 10 s | entra como fonte |
| **suspeita** | 15–40% | ouvir antes; se for fonte, registrar |
| **mix** | **≥ 40%** | não entra como fonte (serve de validação) |
| **nota única** | < 10 s | alvo válido, não evidência de família |
| **mix (dois instrumentos)** | piano e guitarra ambos ≥ 25% | não entra — pega o mix sem seção rítmica |

A ferramenta sai **2** quando não consegue medir — ela não inventa veredito.
Prova nos dois sentidos: `scripts/prova-triagem-amostras.sh` (roda no `ci-local`).

## 6. Render do SampleTank (proposta do dono, 2026-12-09)

O dono propôs gerar o que falta no próprio SampleTank 4 — oitavas `C2`–`C5`,
escala diatônica maior e cromática semitom a semitom. **É o caminho certo para
cobrir registro rápido**, e há duas ressalvas honestas antes de investir tempo.

### 6.1 O que já existe (verificado, não perdido)

| arquivo | o que é | serve? |
|---|---|---|
| `orgao_C4.wav` | **1 nota** de órgão do SampleTank, 4,9 s | é o órgão que existe; falta cobertura |
| `piano_C4`, `violao_C4`, `violao_C6`, `metal_C4` | 1 nota cada | alvo válido, não evidência de família |
| `~/Downloads/100percent_SampleTank4.mp3` | **violão + órgão**, pistas separadas no Reaper (46%/44% nos stems), 106 s | **é mix** — o "piano" de 44% **é o órgão** |
| `~/Downloads/violão_sampleTank.mp3` | demo de **violão** (95% do stem), 168 s | **mais uma gravação de violão** — mover para as amostras |
| `Loops/01 Hip Hop/ Rise Up Organ.caf` | loop da Apple | **não usar**: licença de produção musical, não de treino |

**Correção do dono (2026-12-09), e o que ela ensina:** o arquivo é **violão +
órgão** gravados em pistas diferentes no Reaper. O separador de 6 stems **não
tem classe de órgão**, então ele cai no stem "piano" — foi por isso que a
medição leu "piano 44% + guitarra 46%" e eu chamei de demo de piano. Duas
consequências: (a) **o órgão não é separável pelo Demucs 6s** (ele o mistura com
piano), o que reforça a abstenção da regra de família; (b) a triagem tinha um
**falso aceite** — um mix sem bateria/baixo/voz passava como "isolado" (2,9% de
banda). O detector ganhou a regra dos **dois stems melódicos**: piano e guitarra
ambos ≥ 25% ⇒ mix de dois instrumentos. Com ela, o arquivo é reprovado e as
fontes limpas continuam aceitas (o segundo stem nelas nunca passa de 17%).

### 6.2 Duas ressalvas que mudam o plano

1. **Licença (bloqueia o produto, não a pesquisa).** O SampleTank é uma
   biblioteca de samples; EULAs desse tipo em geral **proíbem treinar modelos**
   e redistribuir o material. Um peso treinado nesses samples é derivado deles —
   provavelmente **não publicável** sem autorização da IK Multimedia. A EULA não
   está na máquina (verifiquei o bundle); **tratar como risco a confirmar** antes
   de qualquer release. Pela regra do projeto ("sem licença, não entra no
   produto"), o SampleTank serve para **provar o método localmente**; o modelo
   publicável precisa de gravação própria ou de dataset licenciado.
2. **Domínio.** O PoC mediu que o modelo aprende a **gravação**. SampleTank é um
   domínio só (mesmo motor, mesma cadeia); um modelo treinado nele pode
   generalizar entre *patches* e **não** para o órgão Roland real. Isso é
   **medível** — e é justamente o experimento que o render habilita (§6.4).

### 6.3 Protocolo de render (para o material ser utilizável)

Por instrumento, **um arquivo por escala**, com estas exigências:

- **Silêncio entre notas ≥ 0,5 s.** A regra de identidade segmenta notas isoladas
  com gap ≥ 0,35 s; sem o silêncio, o arquivo não é analisável.
- **Sem reverb, sem delay, sem arpejador.** Reverb borra o gap e o ataque — e o
  ataque é a feature que separa as famílias.
- **Velocity fixa e declarada** (ex.: 100). Camadas de velocity mudam o timbre.
- **Nota sustentada por ≥ 3 s** no órgão/pad (é o que mede retenção); nas cordas,
  deixe decair naturalmente.
- **Sem modulação** (roda/Leslie/vibrato) no patch "seco"; a versão modulada é
  uma gravação **separada** e rotulada como efeito.
- Mono ou estéreo, 44,1 ou 48 kHz, WAV 16/24 bits — a triagem lê os dois.

| instrumento | patch "seco" | patch "com efeito" |
|---|---|---|
| órgão | B3 sem Leslie | B3 com Leslie |
| pad/cordas | strings/pad | — |
| piano | acústico | — |
| violão | nylon | aço |
| guitarra | limpa | OD/distorção |

Escalas por arquivo: **notas C2, C3, C4, C5**, **maior diatônica C2–C5** e
**cromática C2–C5** (semitom a semitom). Nome:
`<instrumento>_<patch>_<tipo>_<registro>.wav`, na pasta do §4.

**Os MIDI já estão prontos** — `scripts/gerar-midi-amostras.py` escreve em
`~/Music/kentron-amostras/roteiro-midi/`:

| arquivo | notas | duração |
|---|---|---|
| `notas_C2_C3_C4_C5.mid` | 4 | 11 s |
| `maior_C2-C5.mid` | 22 | 60 s |
| `cromatica_C2-C5.mid` | 37 | 102 s |
| `acordes_C_maior.mid` | 21 acordes (7 tríades em C3, C4 e C2) | 58 s |

Cada nota (ou acorde) dura **2 s** e o silêncio entre eventos é **0,75 s**
(verificado: ataque a cada 2,75 s), velocity fixa 100, 120 BPM. O gerador
confere o que escreveu com `--verificar` — ele já produziu um arquivo corrompido
uma vez (evento vazio com delta vira *running status*).

**Acorde é o material que o separador precisa** (polifonia de verdade); as
escalas servem à regra de identidade, que precisa de notas isoladas.

### 6.4 Como gravar no Reaper (o detalhe que silencia a gravação)

Numa pista com o SampleTank, o áudio vem do **plugin**, não de uma entrada —
então o modo de gravação tem de ser **`Record: output (stereo)`**. Com
`Record: input` a gravação sai em silêncio.

- projeto em 48 kHz / 24 bits, master sem efeito, clique desligado;
- sem reverb, sem Leslie, sem drive nesta primeira leva (o patch é o rótulo);
- **carregar o MIDI** e gravar a saída (não precisa tocar) **ou** tocar à mão:
  3 notas por acorde, segurar 2 s, soltar, **esperar 0,5 s**, próximo acorde;
- um arquivo por patch; nome `orgao_tonewheel_<patch>_acordes.wav`;
- o mesmo patch também nos `notas_C2_C3_C4_C5.mid` (é o que mede retenção).

### 6.5 O experimento que isso habilita (e o que ele NÃO prova)

Com dois patches do mesmo instrumento (B3 seco × B3 com Leslie):

- **treinar no seco, validar no Leslie** mede generalização **entre patches**
  dentro do domínio;
- **validar no Roland real** mediria transferência **entre domínios** — mas o
  Roland gravado é mix (75,9%), então **essa metade continua aberta** até haver
  uma gravação limpa do órgão real.

**O que o SampleTank não resolve:** provar que o modelo serve para o instrumento
real. Ele resolve a pergunta anterior: *o pipeline aprende identidade de
instrumento quando o domínio é consistente?* Se nem entre patches ele
generalizar, gravar mais no mesmo sampler não adianta.

## 7. Critério de sucesso do lote

O teste que decide é o de **generalização entre gravações**: treinar nas
gravações antigas e validar em **outra** gravação da mesma classe. Ele está
em [`scripts/medir-transferencia.py`](../../scripts/medir-transferencia.py) — o
**código de saída é o critério**: `0` quando a validação passa de 0 dB, `1`
quando não, `2` quando não há como medir.

```bash
scripts/medir-transferencia.py --dados ~/Music/kentron-amostras/lote-2027-01 \
    --A orgao --B piano --passos 1500
```

Hoje:

| | modelo | mix | oráculo |
|---|---|---|---|
| validação (outra gravação) | **−1,67 dB** | +0,01 | +13,13 |

**O lote funciona quando a validação passar de 0 dB** — ou seja, quando separar
uma gravação nova for melhor que não fazer nada.

**Resultado do primeiro lote (2026-12-09, órgão × piano): cumprido.** Duas dobras,
as duas positivas:

| dobra | treino | validação | oráculo |
|---|---|---|---|
| treina tonewheel → valida sustentado | +10,76 dB | **+6,08 dB** | +14,13 |
| treina sustentado → valida tonewheel | +13,47 dB | **+3,14 dB** | +10,86 |

Antes do lote (piano × guitarra, sem órgão): **−1,67 dB**. A diferença é o
material: o órgão tinha **zero** gravações sustentadas; agora tem duas tomadas.

**O par próximo não transfere — e isso era esperado.** Violão × guitarra limpa,
as duas dobras rodadas (uma com a validação no arquivo suspeito, outra só com
fontes limpas):

| par | dobra | treino | validação | oráculo |
|---|---|---|---|---|
| órgão × piano (distante) | tonewheel → sustentado | +10,76 | **+6,08** | +14,13 |
| órgão × piano | sustentado → tonewheel | +13,47 | **+3,14** | +10,86 |
| violão × guitarra (próximo) | val = `ig_Cktl` (2 guitarras) | +11,67 | **−1,68** | +13,67 |
| violão × guitarra | val = `captura_violao_mic` (2 guitarras) | +14,66 | **−3,97** | +13,06 |
| violão × guitarra | val = `Teste3` (**3** guitarras do Reaper) | +8,31 | **+1,53** | +14,43 |
| violão × guitarra | val = `Escala_C_major_guitarra` (**3** guitarras) | +7,23 | **−1,52** | +17,70 |

As quatro dobras contam uma história mais fina que "é o timbre" ou "é o número":

- com **2** gravações de guitarra: **−1,68** e **−3,97** (claramente abaixo);
- com **3** (as tomadas do Reaper de 6/12): **+1,53** e **−1,52** — **média ≈ 0**.

Ou seja: mais gravações **moveram** o par próximo de "claramente negativo" para
a **fronteira**, mas não o fizeram cruzar de forma confiável. O par distante
segue com **2/2 dobras positivas** (+3,14 e +6,08). **A diferença entre os pares
continua sendo a distância de timbre; o volume de gravações importa, mas o par
próximo precisa de mais do que o distante para cruzar o zero** — e isso não está
estabelecido com duas dobras de cada lado.

**Consequência de produto:** a **abstenção** da regra (violão × guitarra limpa)
fica confirmada por **dois caminhos independentes** — a regra de timbre e o
separador treinado. Ela deixa de ser limitação da regra e passa a ser o estado
medido do material.

**Limites declarados:** treino e validação do órgão são o **mesmo patch**
(performances diferentes), então é transferência entre **tomadas**, não entre
instrumentos; são **duas** dobras por par, sem intervalo de confiança.
