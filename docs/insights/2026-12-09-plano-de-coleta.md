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

Na chegada, cada arquivo passa por
[`tools/triagem_amostras.py`](../../tools/triagem_amostras.py):

| veredito | regra | o que fazer |
|---|---|---|
| **aceita** | bateria+baixo+voz **< 15%** e ≥ 10 s | entra como fonte |
| **suspeita** | 15–40% | ouvir antes; se for fonte, registrar |
| **mix** | **≥ 40%** | não entra como fonte (serve de validação) |
| **nota única** | < 10 s | alvo válido, não evidência de família |

A ferramenta sai **2** quando não consegue medir — ela não inventa veredito.
Prova nos dois sentidos: `scripts/prova-triagem-amostras.sh` (roda no `ci-local`).

## 6. Critério de sucesso do lote

O teste que decide é o de **generalização entre gravações**: treinar nas
gravações antigas e validar em **outra** gravação da mesma classe. Hoje:

| | modelo | mix | oráculo |
|---|---|---|---|
| validação (outra gravação) | **−1,67 dB** | +0,01 | +13,13 |

**O lote funciona quando a validação passar de 0 dB** — ou seja, quando separar
uma gravação nova for melhor que não fazer nada. Não há número mágico de
gravações: o primeiro lote é o teste, e o resultado dele dimensiona o segundo.
