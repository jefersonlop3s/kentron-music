# Análise completa — `Material_Compressor_Distortion_EQ_Band_Phaser_Ampli_Clean.wav`

**Arquivo:** `~/Music/kentron-registros/Material_Compressor_Distortion_EQ_Band_Phaser_Ampli_Clean.wav`
**Pedido:** análise completa do arquivo que “realmente foi para ser reprovado” — a
sujeira que o dono ouviu.
**Método:** `ffprobe`/`ffmpeg` (formato, LUFS, true peak, LRA), `mir --json`
(tempo, tom, acordes, dinâmica, percussão), `librosa`/`numpy` (espectro,
envelope, hum, distribuição por nota), Demucs 6 stems (vocal × guitarra) e
`mir_engine::identidade` (família). Tudo medido neste arquivo; o comparativo é a
outra cadeia, `Material_Compressor_EQ_Band_Phaser_Ampli_Clean.wav`.

---

## 1. Formato e integridade

| item | valor |
|---|---|
| duração | **334,34 s** (5:34) |
| taxa / bits | **48 kHz / 24 bits** PCM |
| canais | 2 (dual mono; correlação L/R **0,999**) |
| tamanho | 96,3 MB |
| pico de amostra | **−2,63 dBFS** |
| true peak | **−2,6 dBFS** |
| DC offset | **0,00000** |
| amostras no teto | **0** (não há clip digital) |
| maior salto entre amostras | 0,184 (nenhum salto > 0,2; **não há clique digital**) |
| RMS | **−14,21 dBFS** |
| crest factor | **11,6 dB** |

O arquivo **não está clipado nem desalinhado**. O defeito não é digital; é de
**nível e processamento** (o gate reprova pelo pico > −3 dBFS).

## 2. Nível, dinâmica e o motivo real da reprovação

| medida | distorção/phaser | cadeia “limpa” |
|---|---|---|
| LUFS integrado (ffmpeg) | **−10,7** | −16,5 |
| LUFS integrado (motor) | **−13,8** | −22,3 |
| LRA (faixa de loudness) | **1,1 LU** | **10,6 LU** |
| pico / true peak | −2,63 / −2,6 | −4,33 / −4,3 |
| crest factor | **11,6 dB** | 17,7 dB |
| janelas de 0,5 s < −40 dBFS | **0 de 668** | **47 de 577** |
| janela mais baixa | **−33,1 dBFS** (em 0,0 s) | **−68,1 dBFS** (em 0,5 s) |
| RMS curto prazo (motor) | min −22,9 · max −12,2 · **σ 0,87 dB** | min −34,6 · max −14,5 · **σ 3,72 dB** |

**A cadeia com distorção é um “tijolo”**: LRA de **1,1 LU** e **nenhuma janela
abaixo de −40 dBFS**. O compressor/limiter tirou a dinâmica e **levantou o piso de
ruído**; o arquivo é 5,8–8,5 dB mais alto que a cadeia limpa. O gate reprova pelo
pico, mas o problema de fonte é maior: **não há silêncio em lugar nenhum** e a
dinâmica foi achatada.

## 3. A “sujeira”: hum, piso e compressão

- **Hum de 60 Hz:** no trecho mais quieto (0,0 s), o pico em 60 Hz está **+9,0 dB**
  acima da mediana local (45–75 Hz). Nas partes altas fica +0,6 a +2,5 dB; o hum é
  constante e o compressor o traz para cima quando o sinal abaixa. A cadeia limpa
  tem hum de +8,2 dB no silêncio, mas em **−68 dBFS** (audível só no silêncio); na
  distorção o mesmo hum está em **−33 dBFS** de piso — muito mais alto.
- **Sem silêncio:** 0/668 janelas < −40 dBFS; a mais baixa é −33,1 dBFS. O
  compressor/limiter não deixa “ar” entre as frases.
- **Sem clip, sem DC, sem clique:** o defeito é analógico/de processamento, não
  digital. O maior salto entre amostras é 0,184 (a cadeia limpa, 0,176).
- **Modulação de 1,00 Hz** no envelope (CV 0,252; a cadeia limpa tem o mesmo 1,00
  Hz com CV 0,855): é o LFO do phaser, mas na distorção o compressor reduz a
  variação e o efeito fica “colado”.

## 4. Espectro e o que cada efeito faz

| medida | distorção/phaser | cadeia limpa |
|---|---|---|
| centroide | **919 Hz** | **1558 Hz** |
| flatness | **0,0017** | 0,0006 |
| energia > 1 kHz | 0,303 | 0,558 |
| energia > 2 kHz | 0,232 | 0,510 |
| energia > 4 kHz | 0,015 | 0,009 |
| energia > 8 kHz | 0,000 | 0,000 |

- **A distorção não é “mais brilhante”**: o centroide cai para 919 Hz e a energia
  > 2 kHz cai pela metade. O EQ/amp/cab da cadeia com distorção **escurece** o
  sinal; a cadeia “limpa” (com phaser e EQ) é mais brilhante.
- O que a distorção faz é **aumentar a flatness** (0,0017 × 0,0006): mais ruído
  no médio, não mais agudo. É por isso que a regra de identidade muda de
  `Corda` (limpa) para `Indefinido` (distorção) — ela mede o **ruído**, não o
  brilho.
- **Phaser:** o envelope modula a **1 Hz** nas duas cadeias; o pitch tracker do
  motor lê **48 cents** de modulação na distorção contra 20 cents na limpa. Não é
  vibrato necessariamente: o notch móvel do phaser e a distorção desestabilizam o
  estimador. O arquivo **não permite separar** vibrato de phaser sem uma nota
  sustentada limpa.

## 5. Conteúdo musical: o motor não analisa esta cadeia

| medida | distorção/phaser | cadeia limpa |
|---|---|---|
| onsets | **859** | 636 |
| intervalo mediano | 0,26 s | 0,28 s |
| silêncio | **0%** | 14% |
| tempo | **72,4 BPM** (confiança 0,029) | **148,1 BPM** (confiança 0,137) |
| tom | **Am** (corr. 0,789; margem 0,252) | **E** (corr. 0,867; margem 0,147) |
| acordes | 160, confiança **0,02–0,08** | 101, confiança 0,03–0,08 |
| seções | 22 | 14 |

- O nome do arquivo diz **C · Am · Fmaj7 · G**, mas o motor devolve `Bb7`, `A5`,
  `C5`, `D5`, `E5`, `F5`, `G` com confiança de 2–8% — **não recupera a
  progressão**. A cadeia limpa também não (tom E, acordes Bb7/C5/D5/E5/F5/G).
- O tempo da distorção (72,4) é a metade do da limpa (148,1); as durações são
  diferentes (334 s × 289 s), então **não são a mesma performance** — o dono
  informou que as primeiras levas foram na mesma performance, mas estas duas
  cadeias não permitem confirmar isso pelo arquivo.
- **Percussão:** o motor conta **593 bumbos e 467 caixas** numa guitarra solo;
  a cadeia limpa conta 384/116. O detector de percussão lê os transientes da
  guitarra/compressor como bateria. **Falso positivo medido.**
- **Textura:** 22 seções, quase todas `S` (sustentado), com algumas `A`; não é
  uma leitura confiável para uma guitarra com phaser.

## 6. Stems: o que é guitarra, o que é vazamento

Demucs 6 stems (energia em relação ao mix):

| stem | distorção/phaser | cadeia limpa |
|---|---|---|
| guitarra | **79,94%** (RMS −15,2) | **95,04%** (RMS −22,2) |
| baixo | **12,22%** (RMS −23,3) | — |
| vocais | **0,34%** (RMS −38,9; 4,4% em RMS) | **0,00%** (RMS −67,9) |
| bateria | 0,00% (RMS −61,1) | — |
| other / piano | 0,00% | 0,03% |

- O “baixo” de 12,22% é a **parte grave da guitarra**, não um baixo.
- O “vocal” de **0,34% de energia / 4,4% de RMS** é **vazamento** do conteúdo
  harmônico da guitarra: similaridade espectral com o stem de guitarra **0,769**,
  centroide **2585 Hz** (agudo), e a cadeia limpa não tem nada nesse stem
  (−67,9 dBFS). **Não há voz na gravação**; o `suspeita` da triagem é um **falso
  positivo** causado pela distorção/phaser. Ouvir confirma; o número não é voz.

## 7. Identidade: por que vira `Indefinido`

| medida | distorção/phaser | cadeia limpa |
|---|---|---|
| família | **Indefinido** | **Corda** |
| flatness do ataque | **0,0257** | 0,0131 |
| modulação | **48 cents** | 20 cents |
| retenção | **0,87** | 0,39 |
| notas medidas | 283 | 201 |

- A regra tem o ramo: **modulação ≥ 45 e retenção ≥ 0,60 → `Indefinido`**
  (guitarra com sustain × órgão com Leslie). A distorção cai exatamente ali: o
  **compressor** sobe a retenção para 0,87 e o **phaser/distorção** sobe a
  modulação para 48 cents.
- Por nota, a flatness mediana é **0,0209** (distorção) contra 0,0080 (limpa);
  as duas passam do limiar de `Corda` (0,0028), mas a decisão final é modulação +
  retenção. **O rótulo está medindo o efeito/produção, não o instrumento.**
- A distribuição por nota da distorção (p10 0,0022 · p50 0,0209 · p90 0,0518)
  **sobrepõe** a do violão (p50 0,0146) e a da guitarra limpa (p50 0,0025); não há
  limiar que a separe das outras classes.

## 8. Veredito

1. **O gate está certo em reprovar:** pico −2,6 dBFS (> −3), sem clip digital,
   mas **sem headroom**; a fonte é um master comprimido/limitado.
2. **A “sujeira” é real e tem nome:** hum de 60 Hz (+9 dB no trecho mais quieto),
   **piso de ruído alto** (nenhuma janela < −40 dBFS; a mais baixa −33,1 dBFS) e
   **dinâmica achatada** (LRA 1,1 LU; σ 0,87 dB). O compressor/limiter é o
   principal culpado; a distorção/phaser contribui com ruído e modulação.
3. **Não é fonte de treino nem de identidade:** é um **caso de borda** — serve
   para provar que a regra não distingue “guitarra com efeito” e que o separador
   confunde distorção com voz (4,4% de vazamento). Não deve entrar no lote.
4. **Atenuar não resolve:** baixar 4 dB para o gate passar não recupera a
   dinâmica nem o piso; o arquivo continua um master. Se um dia for preciso um
   material dessa cadeia, grave **sem compressor/limiter no master**, com pico em
   −6 dBFS e os dois canais.
5. **A cadeia “limpa” também não é referência limpa:** ela tem compressor, EQ,
   phaser e amp; é outro efeito, não a guitarra seca. A única guitarra limpa de
   verdade do material é a `C_Am_Fmaj7_G_Braco_60bpm.wav`, que a regra lê como
   `Teclado` — o falso positivo que o E-002 precisa resolver.

## 9. O que este arquivo ensina para o E-002

- **Efeito não é instrumento:** a mesma guitarra, com cadeias diferentes, muda de
  `Corda` para `Indefinido`; o rótulo segue a produção.
- **Compressor/limiter muda a identidade:** a retenção de 0,87 é o compressor, não
  a guitarra; a regra usa retenção e é enganada.
- **Phaser pode virar “vibrato”:** 48 cents de modulação com 1 Hz de LFO; sem uma
  nota sustentada limpa, o motor não separa modulação de efeito.
- **Separador confunde distorção com voz:** 4,4% de “voz” que é vazamento
  espectral (similaridade 0,769 com a guitarra); a triagem acertou em marcar
  `suspeita`, mas o motivo é o efeito, não uma voz.
- **Percussão e acordes não são confiáveis nesta cadeia:** 593 bumbos e 467
  caixas numa guitarra solo; acordes com 2–8% de confiança. O motor precisa
  **abster** nesse tipo de material, não publicar número.

## 10. Como foi medido (reprodutível)

```text
ffprobe -show_entries format=duration,size,bit_rate:stream=codec_name,sample_rate,channels,bits_per_raw_sample
ffmpeg -i <arquivo> -af ebur128=peak=true -f null -
target/release/mir <arquivo> --json
python3 (librosa/soundfile): espectro, envelope, hum, janelas, F0
tools/triagem_amostras.py <arquivo> --separar   (stems em /tmp/kentron-stems)
cargo run --release --example identidade_dump -- <arquivo>
```

O comparativo usa `Material_Compressor_EQ_Band_Phaser_Ampli_Clean.wav` (mesma
pasta), com o mesmo método.
