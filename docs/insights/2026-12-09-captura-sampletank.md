# Captura do SampleTank: o que entrou e o que ela revelou (2026-12-09)

**Objetivo:** material de órgão/pad — a única classe sem gravação sustentada —
para o separador e para a regra de identidade.

**Método que funcionou:** o SampleTank standalone **não grava áudio**. O som dele
segue a **saída padrão do sistema**; com um dispositivo agregado
(`Kentron Captura` = BlackHole + caixas) e a captura do BlackHole em 48 kHz, o
áudio chega ao disco. O laço foi provado antes da sessão: um som do sistema
(`afplay Glass.aiff`) entrou na captura com pico 0,31. Um dispositivo só de
saída (`Kentron Captura`) **não** pode ser gravado — quem entrega os dados é o
BlackHole.

## 1. O que entrou (três tomadas, todas aceitas pela triagem)

| arquivo | duração | banda | família pela regra | retenção 300 ms |
|---|---|---|---|---|
| `capturas/orgao_tonewheel_take1.wav` | 97 s | 0,3% | Indefinido | 0,08 |
| `capturas/pad_sigma_centauri_take1.wav` | 195 s | 0,9% | Teclado (1a) | 0,63 |
| `capturas/sustentado_take1.wav` | 69 s | 0,1% | Indefinido | 0,12 |

Nenhuma é mix (a triagem reprova mix); todas servem de fonte. O nível ficou entre
−4 e −2 dBFS de pico, sem clip.

## 2. O que a captura revelou (e o que ela derrubou)

**O tonewheel sustenta — mas só quando a tecla fica presa.** Medido no mesmo
patch, mesma altura (A3 nos dois casos):

| nota | envelope | retenção 300 ms |
|---|---|---|
| 12,3 s | cai a 0,12 em 100 ms e a **0,01 em 250 ms** | 0,05 (solto cedo) |
| 41,1 s | **fica em 0,6–0,9 por 3 s** | **0,90** (sustentado) |

Ou seja: o patch não é percussivo por natureza; os acordes "curtos" foram
**soltos antes**. O trecho sustentado extraído dá **família Teclado, retenção
0,90** — é o primeiro exemplar real de teclado sustentado do acervo.

**A regra de 1b está aberta, e agora com o motivo medido:**

1. `1b` só é alcançado por `ataque_ms ≥ 200`, e **órgão/pad real ataca como
   teclado** — o trecho sustentado mede `ataque_ms 0` com retenção 0,90. A
   subida lenta existe em pad sintético, não no material do dono.
2. A retenção **não separa** órgão sustentado de **piano com pedal**: 0,90 ×
   0,94. O 0,94 é do `ig_Clm-63TgcdF` — **do lote anterior (2026-12-08), não
   desta sessão**; aqui não se gravou piano com pedal. A comparação é entre
   material de datas diferentes, e é válida porque o que se compara é a feature,
   não a sessão. Foi exatamente por isso que a retenção saiu do critério de 1b em
   2026-12-08 — e agora o outro lado do par apareceu.
3. **Candidato a feature, ainda não medido de forma confiável:** o
   comportamento em **1–3 s** (o órgão fica plano por 3 s; o piano com pedal do
   lote anterior decai). A tentativa de medir isso hoje com um script rápido deu resultado
   inválido (0 onsets num arquivo, divisão por pico minúsculo no outro) e **não
   entra como número**.

**O pad `Sigma Centauri` ataca como teclado** (o dono confirmou) e decai
(0,87 em 0,5 s → 0,40 em 1,0 s): é material da classe 1, não o exemplar de 1b.

## 3. Consequência para o produto

- **A classe 1 (piano/órgão/pad) está coberta** com três timbres distintos.
- **1b (sustentado) não é decidível pelas features atuais.** Sem uma feature de
  decaimento em segundos, o motor deve continuar dizendo 1a/Indefinido — e a
  abstenção é preferível a afirmar "sustentado" com 0,90 × 0,94 de margem.
- **Para o separador, o material novo destravou a transferência.** Com as duas
  tomadas de órgão (97 s percussivo + 69 s sustentado) e três de piano, o teste
  entre gravações virou **positivo em duas dobras**: **+6,08 dB** (treina no
  tonewheel, valida no sustentado) e **+3,14 dB** (o inverso), contra **−1,67 dB**
  antes do lote. Limites: mesmo patch nos dois lados, duas dobras, par
  timbrísticamente distante (órgão × piano).

## 4. Horizontes de 1 s e 2 s: implementados, mas o material não sustenta a medição

O motor passou a medir **retenção em 1 s e 2 s** (`retencao_1000ms` /
`retencao_2000ms`, `Option` — nota sem cauda devolve `None`), para atacar o
problema de 1b: 300 ms não separa órgão (0,90) de piano com pedal (0,94).
O teste sintético prova o instrumento: notas de 3 s + 1 s de silêncio, plano dá
> 0,8 em 1 s e em 2 s, decaimento exponencial dá < 0,5 em 1 s.

**No material real a medição não é confiável — e o motivo é medido:** as notas
estão a ~1 s uma da outra, então o horizonte de 1–2 s **cai na nota seguinte**.
Nos arquivos de hoje aparecem razões **acima de 1** (1,14 · 1,16 · 1,27) e zeros
alternados — assinatura de que o "pico" de referência e o instante medido
pertencem a notas diferentes (o detector de onset dispara também na **soltura**,
não só no ataque).

**O que o material precisa para a medição valer:** uma tomada com **3–4 s de
silêncio depois de cada acorde** (não 1 s). Com o gap maior que o horizonte, o
pico é o ataque da nota medida e a cauda é dela — aí o número compara órgão ×
piano sem ambiguidade.

### 4.1 A causa raiz: o tremolo do tonewheel cria onsets falsos

A tomada com o padrão certo (7 acordes de ~4,4 s, silêncio mediano de 6,0 s)
mostrou por que o horizonte longo não mede: o tonewheel tem **tremolo**
(modulação 21 cents; envelope oscilando 0,67–0,97) e o detector de onset — que
usa fluxo positivo — dispara nas **subidas do tremolo**. Os "onsets" caem no
**fim** de cada nota (ex.: 182,86 s = 178,48 s + 4,4 s), e o "pico" passa a ser
a cauda: 6 das 7 notas medem `ret100 ≈ 0,04`, artefato.

A nota que escapou (245,10 s) mede `ret1s 0,89` — consistente com sustentação.
**Mas o horizonte de 1 s não separa do piano com pedal**, cujo `ret1s` é
0,78–0,88. O candidato de 1 s também falha; o que resta é corrigir o detector
(exigir um **degrau de energia** no onset, não só um pico de fluxo) ou trocar a
feature para decaimento espectral. Nenhuma das duas foi feita — e sem isso o 1b
continua **não decidível**.

## 5. Strings sem tremolo: material do YouTube (2026-12-09)

O dono indicou três backing tracks em dó. Medidos:

| vídeo | duração | família | modulação | retenção 300 ms |
|---|---|---|---|---|
| `PbhuEDrLS3Q` — *Pad e Pads em C Maior* | 5:01 | Teclado | 19 cents | 0,52 |
| `ON3ECcNGaWg` — *Pad em C / Worship Pad Shimmer* | 10:00 | Indefinido | **48 cents** | 0,79 |
| `yNsvKbxlnLk` — *String Pad Key of C* | 10:30 | Teclado | **18 cents** | **0,93** |

O terceiro é o **strings sem tremolo** que faltava: triagem **aceita** (voz 0%;
`other` 98,8% — um só instrumento) e retenção alta com modulação baixa. Guardei
120 s em `capturas/pad_strings_youtube_120s.wav`. O "shimmer" tem 48 cents — é
modulação por definição, não serve.

**Licença:** são backing tracks de YouTube, com direitos. Servem para **medir**
(o que este documento faz), **não** para treinar peso publicável — a mesma regra
do SampleTank, e aqui com menos margem ainda.

## 6. Por que o 1b ainda não fecha (e não é o horizonte)

O motor tem **dois caminhos de medição**: `familia()` chama `medir_features`, que
recalcula ataque/retenção a partir dos onsets das notas (janela de pico de
**80 ms**); o dump por nota usa `notas_isoladas`, onde estão `ret1000`/`ret2000`.
A decisão de família **não vê** os horizontes longos que eu acrescentei.

Mesmo que visse, não resolveria: o pad **infla** (ret1s 0,4–1,7 — ele cresce, não
decai) e o piano com pedal fica em 0,78–1,16. Os dois seguram; o que os separa é
o **tempo de subida do ataque** (piano < 20 ms, pad ~400 ms), e esse número o
motor não mede de forma confiável porque o detector de onset dispara no **fluxo
do tremolo/soltura**, não no início da nota.

**Conclusão:** 1b não é um problema de horizonte de retenção — é de **medição do
ataque**. O caminho é uma única implementação de ataque (subida de 10%→90% do
máximo da nota, em 1 s, com o onset tirado da subida de RMS), com teste em piano
(rápido), pad (lento) e tonewheel (rápido e sustentado).

## 7. O que ficou aberto no fim do dia

**Sondas que não deram base:**

- **Centroide** (evolução espectral): tonewheel 1,37 (sobe) × piano com pedal 0,86,
  pad do YouTube 0,91, pad Sigma 0,90 — separa, mas com **n=1** no órgão e por
  margem pequena. Não é base para regra.
- **Retenção em 1 s/2 s**: o pad *infla* (até 1,7), o piano com pedal segura em
  0,78–1,16. Os dois sustentam; não separa.
- **Subida lenta**: identifica o pad (~400 ms) e não o órgão (ataque de teclado,
  0–1 ms). Como a classe 1b de produto é órgão/pad, o ataque sozinho não basta.

**O bloqueio real é o detector de onset.** Um pad sintético com subida de 400 ms
e release suave de 200 ms produziu onsets em **1,99 s** (a soltura), e a réplica
da própria fórmula em Python acha os picos na subida. Ou seja: o onset que
alimenta ataque e retenção pode estar no instante errado — e toda feature
derivada herda o erro.

**Material que fica salvo e limpo:** `capturas/pad_strings_youtube_120s.wav`
(pad sem tremolo, fonte) e `capturas/orgao_tonewheel_longa.wav` (7 notas de 4,4 s
com 6 s de silêncio — o melhor material de órgão do acervo).

**Critério para a correção do detector (próxima tarefa de código):**

1. um **release** não pode gerar onset;
2. **tremolo** não pode gerar onset;
3. um **ataque real**, mesmo lento (subida de 400 ms), gera onset **no início da
   subida**, não no meio nem no pico.

Só depois disso faz sentido discutir o critério de 1b — e com uma única
implementação de ataque (10%→90% em 1 s), testada em piano, pad e tonewheel.

## 8. A subclasse 1b é inalcançável em áudio real (diagnóstico de 2026-12-09)

Ao atacar o detector apareceu um defeito maior que o onset: **a família mede o
ataque amostra a amostra**, comparando cada amostra com `0,1 ×` o valor de **uma
única amostra** no pico (`medir_features`). Uma senoide cruza zero a cada meio
período, então a caminhada para no primeiro cruzamento e o ataque mede **~0 em
qualquer nota**. O caminho por quadro (`notas_isoladas`), que mede 250 ms nos
casos reais, não é o que a família usa.

**Consequência:** a condição `ataque_ms ≥ 200 ⇒ 1b` **nunca dispara** em áudio
real. A subclasse 1b é, hoje, código inalcançável — e os testes dela passam
valores sintéticos direto na função, não medem áudio.

**Tentativa de correção (revertida):** trocar para o ataque por quadro e onsets
por histerese de nível. No sintético funcionou (swell de 400 ms → ataque 250 ms,
**1b**), mas **regrediu o material real**: com limiar de **12% do máximo do
arquivo**, notas mais baixas não disparam, e `ig_Clm` (piano com pedal) virou 1b
com retenção 0,00. Revertido — não se deixa regressão no código.

**Desenho da próxima tentativa, com o que aprendeu:**

1. ataque **por quadro** (uma implementação só), nunca amostra a amostra;
2. onset com limiar **local** (máximo móvel da própria nota, não do arquivo);
3. **linha de base de regressão** antes de medir o novo: `ig_Clm` tem de
   continuar **1a com retenção ~0,94**; o pad do YouTube, 1b; release e tremolo
   não podem gerar onset.

## 9. Três tentativas, três reversões — e o que isso ensina

| tentativa | sintético | material real / testes |
|---|---|---|
| ataque por quadro + histerese com 12% do **máximo do arquivo** | swell → 250 ms, **1b** | `ig_Clm` vira 1b com retenção 0,00 — **revertida** |
| histerese com 15%/8% do **máximo local** (±1,5 s) | — | 3 testes de `tom` quebram (a histerese não re-arma em nota que decai para 24%) — **revertida** |
| só trocar o ataque da família por `nota.ataque_ms` (por quadro) | — | 3 testes quebram: o ataque é medido **para trás do pico**, então numa nota legato ele caminha para dentro da nota anterior (250 ms) — **revertida** |

**A lição:** o ataque não é uma medida independente. Ele depende do **início da
nota**, e o início vem do detector de onset. As três abordagens falharam por
tentar consertar o ataque sem consertar o onset — e o onset tem que acertar ao
mesmo tempo:

- nota que decai (piano legato, `tom`): re-armar para a próxima;
- sweep contínuo (tremolo): **não** re-armar;
- subida lenta (pad): marcar o **início** da subida;
- silêncio: nenhum onset.

Nenhuma heurística de um parâmetro atende aos quatro. **A próxima etapa é uma
bancada de teste do onset, não mais um ajuste:** um conjunto com os quatro casos
rotulados (o tonewheel longo tem 7 notas com 6 s de silêncio; o pad do YouTube,
sustentação; o piano legato e o `tom`, decaimento) e a linha de base atual
(`ig_Clm` = 1a com retenção ~0,94) como regressão obrigatória.

## 10. Separação em dois níveis: o agrupamento medido (2026-12-09)

**Proposta do dono:** o separador entrega **"teclado" × "cordas"** — órgão,
piano, pads e strings são todos do tecladista; guitarra e violão de aço são
"cordas". A subdivisão dentro de cada grupo fica para depois. É honesto porque
não promete identificar cada instrumento.

**Como medir sem treinar nada:** o `htdemucs_6s` já separa `guitar` e `piano`, e
o que não tem classe nele (órgão, pad, strings) cai em `other`. Então
`teclado = piano + other` (opcionalmente `+ bass`) e `cordas = guitar`. Medido em
misturas sintéticas com verdade conhecida (20 s, RMS equalizado):

| mistura | teclado (piano+other) | mix | oráculo | cordas | mix | oráculo |
|---|---|---|---|---|---|---|
| pad + violão | **+12,75** | −2,02 | +13,43 | **+16,02** | +1,98 | +15,49 |
| órgão + guitarra | **+7,69** | −0,29 | +11,07 | **+7,82** | +0,33 | +11,41 |
| piano + guitarra | **−1,66** (−0,29 com `+bass`) | +0,46 | +12,29 | +3,61 | −0,27 | +11,87 |

**Correção de método (dono, 2026-12-09):** parear fontes escolhidas por nós é
vulnerável a **viés de seleção** — parear um **órgão com efeitos** com guitarra
testa o caso que a taxonomia do produto já declara ambíguo (classe 3 / abstenção),
não o desenho. A medida que não depende do pareamento é **cada fonte sozinha**:

| fonte isolada | esperado | teclado | cordas | |
|---|---|---|---|---|
| piano `ig_C8` · `sampletank` · `extremos` | teclado | 88,7 · 98,1 · 89,2% | 7,7 · 1,5 · 3,6% | ✔ |
| **piano `ig_Clm`** | teclado | **5,3%** | **80,2%** | **✘** |
| órgão tonewheel | teclado | **99,6%** | 0,2% | ✔ |
| pad YouTube · pad `Sigma` | teclado | 98,9 · 75,9% | 0,1 · 23,2% | ✔ |
| guitarra `Cmjs` · `Cmk` | cordas | 2,0 · 17,1% | 96,1 · 82,4% | ✔ |
| violão escala · mic | cordas | 0,9 · 0,6% | 93,5 · 80,2% | ✔ |

**10 de 11 fontes corretas.** A falha é **uma gravação de piano** (`ig_Clm`), e a
causa é acústica, como o dono apontou: piano e guitarra são **cordofones com
harmônicos**, e o `ig_Clm` é o piano mais **brilhante** do acervo (centroide
957 Hz × 922 Hz da guitarra e 638/633 Hz dos pianos que funcionam). O conteúdo
mal-atribuído **se identifica**: a regra aplicada ao stem `guitar` desse piano diz
**Teclado** (retenção 0,98; modulação 15), enquanto o de uma guitarra real diz
**Corda** (0,54; 60). Isso permite o app **avisar** em vez de entregar
contaminado. A falha não é o desenho; o órgão sozinho vai **99,6%** para o teclado, então o par
órgão+guitarra mede o caso ambíguo, não a arquitetura. O `pad Sigma` vaza 23% e a
guitarra bend 17% — declarados, não escondidos.

**O agrupamento é em cinco stems, com baixo intocado:** `drums`, `bass`,
`vocals` (inalterados), `cordas = guitar` e `teclado = piano + other`. A
variante que somava `bass` ao teclado recuperava 1,4 dB no `ig_Clm` (−1,66 →
−0,29) e foi **recusada**: tirar energia do baixo para o teclado estraga um stem
que já está bom.

**Completude da classe (dois instrumentos juntos):** somando **órgão + piano**, o
stem `teclado` (piano+other) devolve **+16,16 dB** contra a soma das duas fontes,
com **0,9%** de vazamento para `cordas`; somando **guitarra + violão**, o stem
`cordas` devolve **+27,63 dB**, com **0,4%** para `teclado`. A classe por papel
carrega o conjunto inteiro, não um instrumento.

**Consequência para a decisão:** o nível 1 pode ser prometido para pad/órgão/
cordas e para 3 dos 4 pianos; **piano × guitarra** fica fora **naquela gravação**
(`ig_Clm`) até o separador melhorar. O nível 2 (subdividir teclado; subdividir
cordas) é exatamente o que ficou em aberto no §9 e depende de dado — não de
arquitetura.

## 11. O salto de nível não separa ataque de sustain — medido (2026-12-09)

**A pergunta do dono:** *"Você escolheu 35% com base em quê?"* — e a resposta é:
**não havia base**. Os 35% (e o plano seguinte de 25%) foram escolhidos para
separar os casos **sintéticos** da bancada, não medidos em material real. É
ajuste à própria bancada — circular.

Medido agora, o salto de 30 ms (relativo ao máximo local em ±1,5 s), nos **picos
de envelope** (ataques) × no **resto** (sustain/tremolo):

| arquivo | ataque p50 / p90 | resto p99 / máx |
|---|---|---|
| piano `ig_Clm` | 0,17 / **0,32** | 0,28 / **0,46** |
| piano `ig_C8` | 0,18 / 0,45 | 0,39 / 0,73 |
| guitarra `ig_Cmjs` | 0,24 / 0,80 | 0,39 / 0,95 |
| violão escala | 0,75 / 0,96 | 0,39 / 0,88 |
| pad YouTube | 0,04 / 0,10 | 0,14 / 0,24 |
| shimmer (tremolo) | 0,07 / 0,16 | 0,19 / 0,37 |

**Leitura:** no piano, o salto típico do ataque fica **abaixo** do máximo do
sustain (0,32 × 0,46) — as distribuições se sobrepõem e **nenhum limiar separa**.
No pad, o ataque salta **menos** que o sustain (0,10 × 0,24): um limiar perderia a
nota e dispararia no tremolo. O órgão tem envelope plano e **não produz pico** (o
"pico" degenera em 19.439 quadros).

**Consequência:** o problema do onset **não é limiar** — a feature de salto de
nível **não separa** as classes no material real. O 35% e o 25% ficam
**retirados**, e a bancada continua como especificação (o pedal, o tremolo e a
subida lenta seguem sendo casos que uma solução futura tem de atender). A saída
não é mais um parâmetro: é outra feature (padrão espectral do ataque) ou um
detector treinado — e isso tem de ser medido contra esta tabela, não contra o
sintético.

## 12. Validação do dono nas 5 músicas de celular (2026-12-09)

O dono ouviu as 5 músicas reais (as de celular) com o mix e os cinco stems e
respondeu:

| música | nota | o que ele ouviu |
|---|---|---|
| `ig_ChAQawXgOVN` (órgão Roland) | **parcial** | cordas sem definição e **com órgão**; **teclado/órgão mudo** |
| `ig_Cgn1NaIgArM` | boa | órgão no teclado e guitarra separada; **ataque da guitarra fraco**; baixo vazio (celular) |
| `ig_CiakjxsgY3v` | parcial | baixo mudo; teclado quase sumindo; cordas com distorção que **não é efeito de guitarra** |
| `ig_CtF0jf5ghvn` | **ruim** | sem bateria completa, sem baixo, muita reverberação; vazamento de graves para o teclado; cordas agudas e indistinguíveis |
| `ig_CtFzV2nAjLf` | parcial | a melhor; bateria nítida, baixo audível, voz bem separada; **guitarra sem ataque** |

**Conclusão do dono, que o dado apoia:** *"gravações de celular são os piores
testes possíveis para divisão/separação"*.

**Dois defeitos medidos a partir disso:**

1. **O órgão foi para o `bass`.** No `ig_ChAQawXgOVN`, o stem `bass` tem picos em
   **59–113 Hz** — idênticos aos do órgão original — e `piano+other` fica em
   ~1%: por isso o **teclado sai mudo** e o cordas "tem órgão". Não é o
   agrupamento; é o Demucs sem classe de órgão.
2. **O ataque da guitarra.** No arquivo **isolado** (`ig_Cmjs`), o stem de
   guitarra preserva o crest (11,5 × 11,3 do original) — o ataque **não** é
   removido ali. O que o dono ouviu nas misturas é perda de ataque **no mix
   denso**, compatível com o ataque ir para `drums`/`other` (a triagem já media
   bateria 9–21% em tomadas de guitarra). Fica como hipótese a medir, não como
   causa fechada.

## 13. Estudo de frequência por oitava e nível por stem (2026-12-09)

Pedido do dono: *"vale um estudo de frequências por região (oitavas) e por
instrumento"*. Medido nas fontes isoladas — energia do stem ÷ energia da fonte,
por banda de oitava, normalizada pela razão global (negativo = cortado):

| fonte | 63–125 | 250–500 | 1k–2k | 2k–4k | 4k–8k | 8k–16k |
|---|---|---|---|---|---|---|
| guitarra limpa (`ig_Cmjs`) | +0,1 | −0,1 | 0,0 | 0,0 | +0,1 | −0,5 |
| violão escala | **−5,0** | 0,0 | 0,0 | 0,0 | 0,0 | 0,0 |
| piano `C8` | −1,2 | +0,6 | +1,0 | +0,6 | **−3,7** | **−3,8** |
| piano `Clm` | +9,8 | −0,7 | +7,7 | **−4,3** | **−4,6** | **−5,7** |
| órgão tonewheel | +22,3 | +1,2 | **−10,0** | **−6,0** | −2,2 | +1,8 |

**A guitarra passa reta** — nenhum corte acima de 0,5 dB. O **piano perde os
agudos** (2–16 kHz) e o **órgão perde o médio** (1–4 kHz), onde mora a definição;
o órgão ainda ganha 22 dB nos graves (é o que o joga no `bass`).

**Nível de cada stem relativo ao mix, nas 5 músicas validadas:**

| música | baixo | bateria | voz | teclado | cordas |
|---|---|---|---|---|---|
| 05 | −4,5 | −6,1 | −6,1 | **−17,7** | −14,8 |
| 08 | −7,2 | −8,1 | −3,7 | **−19,1** | −9,4 |
| 11 | −4,1 | −6,0 | −8,7 | **−13,2** | −13,9 |
| 13 | −11,0 | −16,3 | −1,7 | **−36,0** | −8,9 |
| 15 | −3,4 | −16,0 | −4,9 | **−11,3** | −19,7 |

**Consequência de produto:** o "teclado inaudível" é **nível + corte**, não um
bug do agrupamento. O caminho é (a) **ganho por stem** com **portão de conteúdo**
(não amplificar stem vazio — a `StemDinamica::tem_conteudo` já existe, −50 LUFS),
e (b) **curva de correção por instrumento** só se o ganho não bastar — e aí
medida, porque boost de banda também amplifica artefato.
