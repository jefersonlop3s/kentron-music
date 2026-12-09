# Confronto: os dois estudos de frequência, o script e a minha tabela (2026-12-09)

Recebi dois estudos (estúdio/ao vivo e estúdio vs ao vivo) e o script
`bandas_oitava.py`. Este documento cruza os três com a tabela que eu produzi no
§13 da [captura do SampleTank](2026-12-09-captura-sampletank.md).

## 1. O script é válido — e é melhor que o meu método

Autoteste (`--autoteste`), os quatro sinais com resultado conhecido:

| sinal | esperado | medido |
|---|---|---|
| senoide de 4186 Hz | 4 kHz = 0 dB, resto < −60 | **+0,0** e **< −60** |
| ruído rosa | 63 Hz–8 kHz plano, ±1 dB | **0,10 dB** de variação |
| ruído branco | +3,01 dB/oitava | **+3,03 dB** |
| rosa com pausa | perfil igual, ±0,5 dB | **0,02 dB** |

**4/4.** As regras dele corrigem quatro defeitos da minha tabela: faltavam
bandas (31,5; 63; 125–250; 500–1k), o 0 dB não tinha referência única, não
havia gate de silêncio e eu normalizava pela **mediana das razões** — uma
referência arbitrária.

## 2. O erro de grandeza (a crítica central dos estudos)

A minha tabela era **diferença** (energia do stem ÷ energia da fonte). Os
estudos a leram como **perfil da fonte** — e por isso a guitarra "0 dB de 63 Hz a
8 kHz" parecia impossível. **Os dois estão certos na forma:** eu não declarei a
grandeza, e o número foi lido como espectro. Com o método do script, o perfil
real da guitarra cai **39 dB de 125 Hz a 8 kHz** — a caixa não é plana.

**O que sobrevive, restatedo na grandeza certa:** a guitarra **não sofre corte na
separação** (±0,7 dB por banda); o piano `Clm` perde agudos; o órgão perde
médio. É a mesma conclusão de antes, com a grandeza declarada.

## 3. Perfil real das fontes (script, 10 bandas, referência = banda mais forte)

| fonte | 31,5 | 63 | 125 | 250 | 500 | 1k | 2k | 4k | 8k | 16k |
|---|---|---|---|---|---|---|---|---|---|---|
| piano `ig_Clm` | −18,8 | −8,4 | −4,4 | −0,5 | **0,0** | −4,5 | −10,9 | −23,0 | −30,8 | −37,6 |
| piano `ig_C8` | −54,1 | −40,0 | −8,9 | −5,0 | **0,0** | −16,4 | −23,4 | −35,0 | −47,3 | < −60 |
| guitarra `ig_Cmjs` | −50,0 | −30,9 | **0,0** | −0,8 | −6,1 | −18,8 | −21,3 | −23,8 | −39,3 | −39,4 |
| violão escala | −36,4 | −18,9 | −21,2 | −2,1 | −0,2 | **0,0** | −4,7 | −5,3 | −10,1 | −15,4 |
| órgão tonewheel | −49,9 | −34,0 | −3,5 | **0,0** | −8,3 | −3,8 | −21,9 | −33,6 | −44,0 | < −60 |
| pad (strings) | −26,4 | −4,4 | **0,0** | −1,0 | −9,9 | −14,1 | −28,2 | −44,0 | < −60 | < −60 |

Isto concorda com o mapa dos estudos: piano concentra em **250–500 Hz**, guitarra
em **125 Hz** e cai 39 dB até 8 kHz, violão desta gravação é **brilhante** (pico em
1 kHz), órgão em **250 Hz**. E confirma o item "dois pianos, dois espectros":
`Clm` e `C8` diferem **35 dB em 63 Hz** e **23 dB em 1 kHz** — é o patch e a
captação, não "o piano".

## 4. A diferença stem × fonte, em absoluto (a tabela corrigida)

| fonte | 31,5 | 63 | 125 | 250 | 500 | 1k | 2k | 4k | 8k | 16k |
|---|---|---|---|---|---|---|---|---|---|---|
| piano `ig_Clm` | −20,7 | −20,0 | −20,1 | −25,5 | −30,2 | −24,3 | −27,3 | −34,6 | −34,5 | −35,7 |
| piano `ig_C8` | +4,6 | −0,2 | −2,0 | −1,1 | −0,4 | +0,2 | −0,3 | −0,9 | −3,2 | +4,9 |
| guitarra `ig_Cmjs` | +0,5 | −0,7 | −0,2 | −0,1 | 0,0 | 0,0 | 0,0 | +0,1 | −0,4 | −0,7 |
| violão escala | +1,0 | −7,7 | +0,7 | +0,9 | +0,9 | +0,9 | +0,9 | +0,9 | +0,9 | −0,0 |
| órgão (teclado) | **+13,5** | +5,9 | +0,1 | −3,9 | −6,5 | **−12,0** | −10,0 | −11,2 | −9,3 | −0,1 |

**O +22,3 dB do órgão que os estudos chamaram de inviável era inflação da minha
normalização**: em absoluto é **+13,5 dB em 31,5 Hz** e **+5,9 em 63 Hz** — ainda
um artefato real (o stem tem mais subgraves que a fonte), mas não o número
absurdo. E o **−10 dB em 1–2 kHz** do órgão se confirma (**−12,0**), que é a
perda de definição.

## 5. Confronto, crítica por crítica

| crítica dos estudos | procede? | o que muda |
|---|---|---|
| bandas faltando | **sim** | a tabela nova tem 10 bandas |
| 0 dB sem referência | **sim** | referência = banda mais forte, ou dBFS; nunca as duas |
| dois pianos, dois espectros | **sim** | 35 dB de diferença em 63 Hz; o rótulo precisa de patch e captação |
| rótulo sem definição de fonte | **sim** | corrigido com metadados; e um par meu estava errado (o pad foi comparado ao stem `piano`, mas pad cai em `other`) |
| magnitude implausível (+22,3) | **sim, em parte** | era inflação de normalização; o valor absoluto é +13,5 |
| três tabelas numa só | **sim** | espectro, diferença e ajuste de EQ são grandezas distintas |
| guitarra 0 dB até 8 kHz | **não é do perfil** | era diferença; o perfil real cai 39 dB |

## 6. O que isso muda no produto

1. **A curva por instrumento deve usar os intervalos dos estudos** (mapa e EQ de
   referência), não a minha tabela — ela descreve a **separação**, não o
   instrumento.
2. **A compensação por stem é pequena e específica:** guitarra não precisa de
   nada (±0,7 dB); o **órgão** precisa repor **1–4 kHz**; o piano `Clm`, de
   prateleira de agudos e ganho (está 20 dB baixo); o `C8` está fiel.
3. **O defeito de extração** (artefato de ruído na 13) segue como limite do
   Demucs — e é mais uma razão para não aplicar EQ de realce às cegas.
4. **Ganho por stem** continua sendo o primeiro passo, com portão de conteúdo.
