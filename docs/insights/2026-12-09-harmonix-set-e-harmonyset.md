# Harmonix Set × HarmonySet: o que é aproveitável (2026-12-09)

**Pedido do dono:** avaliar quatro links. **Um deles não é o dataset que o nome
sugere** — e essa é a primeira coisa a separar.

## 1. Dois conjuntos diferentes com nome parecido

| link | o que é | serve? |
|---|---|---|
| `github.com/urinieto/harmonixset` | **Harmonix Set** — batidas, downbeats e estrutura **funcional** de 912 faixas de pop | **sim** — régua para andamento, compasso e estrutura |
| `harmonyset.github.io` | **HarmonySet** — alinhamento semântico **vídeo × música** e sincronização temporal | **não** — não temos vídeo no roadmap |

## 2. O que o Harmonix Set tem (e o que **não** tem)

**Tem**, por faixa:

- **batidas e downbeats** com `beat_position_in_bar` e `bar_number` — compasso
  explícito em cada batida;
- **segmentos funcionais** com rótulo humano: `intro`, `verse`, `chorus`,
  `bridge`, `pre-chorus`, `outro`, `silence`, `end`;
- **metadados**: BPM, `Time Signature` (`4|4`…), `Ratio Bars in 4`, gênero,
  MusicBrainz/AcoustID.

**Não tem**: acordes, stems, instrumentos, letra. **Nada disso.**

## 3. Licença (o ponto que decide o uso)

- **Anotações e código: MIT** (`LICENSE` do repositório, © 2019 Oriol Nieto). É a
  licença mais permissiva do lote pesquisado hoje — pode entrar como **fixture**
  no repositório, não só como medição.
- **Áudio: NÃO é distribuído.** O repositório publica só **espectrogramas mel**
  (~1,2 GB), sob um **acordo de pesquisa** que o usuário precisa aceitar, mais as
  **URLs do YouTube** das faixas. O áudio original é obra de terceiros.
- **`m-a-p/harmonixset_bigvgan`** (Hugging Face): o `.jsonl` é só a **verdade de
  estrutura** com os splits (`test`/`val`); o `.zip` de 8,5 GB é **áudio
  sintetizado** a partir dos mels com BigVGAN — **sem licença declarada** na
  ficha (`region:us`). **Não usar**: áudio reconstruído de obra alheia e sem
  licença é o pior dos dois mundos.

## 4. O que isso resolve no nosso motor

| o que medimos | régua hoje | o que o Harmonix dá |
|---|---|---|
| **andamento (BPM)** | nosso material | BPM humano por faixa |
| **compasso / 5/4** | nosso material | `Time Signature` e posição na batida |
| **batida / downbeat** | **nenhuma** | 912 faixas anotadas |
| **estrutura** | nosso material, rótulo A/B/C | **fronteiras + função humana** |
| acordes | validação do dono | **nada** |
| stems / identidade | MoisesDB, nosso material | **nada** |

**Cuidado de método:** o nosso `structure.rs` rotula por **repetição** (A, B, C —
"rótulo não é semântica", diz o módulo), e o Harmonix rotula por **função**
(verso/refrão). Não são a mesma grandeza. O que se compara honestamente é a
**fronteira**: F-medida de fronteiras contra as humanas. Comparar "A" com
"chorus" mediria o vocabulário, não o detector.

## 5. O limite de transferência (declarado antes de medir)

As 912 faixas são **pop ocidental** do jogo Harmonix (R&B, hip-hop, pop). O nosso
repertório é **gospel/CCM/hinário**. O vocabulário estrutural (intro/verso/refrão/
ponte) é o mesmo; a **distribuição** não. Então o número do Harmonix é um piso de
referência, não o número do produto — medir nos dois é o protocolo.

## 6. Veredito

**Aproveitável, e no lugar certo:** é a **régua que falta** para andamento,
compasso, batida e **fronteiras de estrutura** — e a única do lote com licença
**MIT**, o que permite versionar as anotações como fixture.

**Como usar**, quando entrar na fila: amostra estratificada de ~30 faixas (não as
912), áudio obtido **localmente pela regra de sempre** (YouTube mede, não embarca;
ou os mels sob o acordo de pesquisa), e o medidor devolve **F-medida de
fronteiras + erro de BPM + acerto de compasso**. Nada disso toca o produto: as
anotações são verdade de teste, não peso.

**O que não fazer:** citar o Harmonix como se medisse acorde ou stem (não mede), e
usar o zip do `m-a-p` como áudio de teste (é reconstrução sintética, sem licença).

## 7. A régua implementada (2026-12-09)

`tools/regua_estrutura.py` consome o **relatório JSON do motor** (`mir <audio>
--json`) e o conjunto no layout original, e mede cinco coisas:

| medida | comparação | tolerância | por que assim |
|---|---|---|---|
| **fronteiras de estrutura** | `sections[].inicio_s` × segmentos anotados | **±3 s** | a janela da avaliação de estrutura; o rótulo não se compara (A/B/C é repetição, o conjunto é função) |
| **BPM** | `tempo.bpm` × `metadata.BPM` | **4%**, com dobra | 94 lido como 188 é oitava, não erro — a dobra fica **declarada** (`0,5×`, `1×`, `2×`) |
| **compasso** | `compasso.batidas_por_compasso` × numerador de `Time Signature` | exato | `4\|4` → 4 |
| **batidas** | `tempo.batidas_s` × anotações | **±70 ms** | janela padrão de avaliação de batida |
| **downbeats** | derivados do compasso (`inicio_s` + k × `compasso_s`, só onde há batida detectada) × posição 1 | ±70 ms | **não** é detector próprio — o número diz isso |

**Provado nos dois sentidos:** `--autoteste` (23 checagens) e
`scripts/prova-regua-estrutura.sh` (10 checagens, no `ci-local`): relatório
idêntico pontua **F 1,00** nas cinco medidas; deslocado 10 s zera as fronteiras;
sem relatório ou faixa fora do conjunto sai **2** — a régua não inventa número.

**Fixture real e MIT:** `tools/fixtures/harmonix/` traz os segmentos completos da
faixa `0004_abc` (*ABC*, Jackson 5), 12 das 280 batidas e a linha de metadados —
o suficiente para o **leitor**, não para medir a faixa.

## 8. O que falta para o número real

**Áudio.** O conjunto **não distribui** o áudio (só mels sob acordo de pesquisa e
as URLs do YouTube), e o pacote do `m-a-p` é reconstrução sintética sem licença.
O caminho pela regra do projeto: pegar o áudio **localmente** (mede, não embarca)
para uma **amostra estratificada de ~30 faixas**, rodar `mir --json` e a régua.
Até lá o que existe é a **régua provada** — não um placar.

## 9. Como baixar e medir (o áudio é seu, o número é nosso)

A seleção está em [`tools/fixtures/harmonix/selecao.tsv`](../../tools/fixtures/harmonix/selecao.tsv):
**30 faixas**, com **alinhamento ≥ 0,973** entre o YouTube e o áudio anotado
(o `youtube_alignment_scores.csv` do próprio conjunto), duração 100–330 s, e a
cobertura que o 4/4 não ensina: **6|8 ×2, 6|4 ×2, 3|4 ×2, 2|4 ×1** e 23 em 4|4,
com BPM de 59 a 237 e 10 gêneros.

**Baixar** (o nome do arquivo **tem de ser o id** — é ele que casa com a
anotação):

```bash
mkdir -p ~/Music/harmonix && cd ~/Music/harmonix
while IFS=$'\t' read -r faixa compasso bpm dur genero alinhamento url; do
  [ "$faixa" = "faixa" ] && continue
  yt-dlp -x --audio-format mp3 --audio-quality 0 -o "${faixa}.%(ext)s" "$url" \
    || echo "FALHOU $faixa"
done < /caminho/para/kentron-music/tools/fixtures/harmonix/selecao.tsv
```

**m4a serve** — medido: o motor decodifica AAC (duração exata, BPM e compasso
calculados) e o render da presença mantém **estéreo**. O `1 canal` que o
relatório imprime num m4a é o **cabeçalho do MP4**, não o áudio decodificado; a
análise usa mono, então a medida não muda. Pode trocar `--audio-format mp3` por
`--audio-format m4a` (ou omitir, que o `yt-dlp` guarda o container de origem) —
o `scripts/medir-harmonix.sh` procura `mp3, m4a, wav, flac, opus, webm, ogg`.

**Medir:**

```bash
git clone --depth 1 https://github.com/urinieto/harmonixset ~/harmonixset
./scripts/medir-harmonix.sh --audio ~/Music/harmonix --harmonix ~/harmonixset/dataset
```

O script roda `mir --json` em cada faixa presente, guarda em `/tmp/harmonix-rel`
e chama a régua em **modo lote**, que imprime por faixa (F de fronteiras, BPM
com a dobra, compasso) e o resumo: **F médio de fronteiras, BPM acertado,
compasso acertado, F de batidas e de downbeats, e a distribuição das dobras**.
Faixa sem áudio é pulada, e o resumo diz quantas entraram.

**Custo medido:** 6,5 min de áudio em **9 s** de motor (~43× tempo real) — as 30
faixas medem em poucos minutos.

## 10. Primeiro número real (1 faixa, 2026-12-09)

Baixada **uma** faixa (`0362_crazygirl`, Country 6|8, 200 s, alinhamento 0,995)
para validar a cadeia inteira — e o resultado já mostra onde o motor erra:

| medida | motor | anotação | resultado |
|---|---|---|---|
| BPM | 151,3 | 150 | **acertou** |
| compasso | 3 | `6|8` = 3 semínimas | **acertou** (a unidade foi corrigida — ver abaixo) |
| fronteiras de estrutura | **13** seções | 9 fronteiras | **F 0,19** |
| batidas | 394 | 466 | **F 0,17** |
| downbeats | derivados | 117 | **F 0,00** |

**O que o número diz (n = 1, não é tendência):**

1. **Estrutura: o motor corta num período fixo.** As 13 seções caem a cada
   **15,5 s** (21,3 · 36,8 · 52,2 · 67,8 · 83,2 · 98,8 · 114,2 …), enquanto as
   fronteiras musicais estão a 10 · 29 · 52,9 · 72 · 91 · 110 · 128 · 147 · 185 s.
   Ele está medindo **regularidade de energia**, não mudança de seção — e as duas
   coincidem só duas vezes.
2. **Compasso: a unidade estava errada na régua, não no motor.** O motor diz 3 e
   o `6|8` tem **3 semínimas** por compasso. A batida do motor é a semínima
   (`periodo_s` 0,793 s = 75,7/min; o `bpm` de 151,3 é o dobro — o conjunto conta
   colcheias no 6|8). Comparar 3 com o numerador 6 comparava colcheia com
   semínima; a régua passou a usar `numerador × 4 / denominador`.
3. **Batida: F 0,17** com 394 detectadas contra 466 anotadas — o detector acha
   quase o dobro de batidas onde deveria (e a confiança do compasso foi **0,14**,
   o próprio motor duvidando).

**Leitura honesta:** a régua já pagou o custo. O gargalo do andamento/compasso é
**unidade** (resolvida); o da estrutura é o **detector**, que hoje mede
periodicidade de energia e não fronteira musical. As 29 faixas restantes dizem se
isso é sistemático.

## 11. O placar das 26 faixas, e a primeira correção do detector (2026-12-09)

26 das 30 faixas baixadas e medidas (4 sem áudio — vídeo removido). Placar:

| medida | antes | depois da correção |
|---|---|---|
| **fronteiras de estrutura (F)** | **0,28** | **0,33** |
| BPM | 21/26 | 21/26 |
| compasso | 16/26 | 16/26 |
| batidas (F) | 0,31 | 0,31 |
| downbeats (F) | 0,05 | 0,05 |

### O que a régua pegou (e o que cada número significa)

1. **A "grade de 15 s" era o parâmetro.** O intervalo mediano entre seções do
   motor era **~15,2 s em 23 das 26 faixas** (CV 0,00 em algumas) — com
   `trecho_minimo_s = 15` e limiar global, o corte era "o primeiro pico depois de
   15 s". Isso não é música: é a grade.
2. **Tirar a grade não melhorou nada** (F 0,27 numa tentativa com
   `1 − cos` de croma). Medido o desvio: mediana **5,5 s** do corte mais próximo
   à fronteira — o motor cortava **perto**, não **no** ponto.
3. **O que melhorou foi o método**: matriz de **auto-similaridade** (croma
   normalizado + energia em 7 bandas, escala de 1 s) e **kernel de tabuleiro de
   Foote** (±8 s, proporcional ao material). A F foi a **0,33**, e o desvio
   passou a **mediana +0,5 s** — quando acerta, acerta no lugar.
4. **O limite agora é precisão, não desvio:** 31% dos cortes caem a ≤3 s da
   fronteira e o resto é corte espúrio **dentro** de seção (41% a ≤5 s). Não há
   viés sistemático para corrigir com deslocamento constante — isso seria
   ajustar ao conjunto de teste.

### O que **não** foi resolvido (declarado)

- **F 0,33 é fraco**, e melhorar exige outra classe de método (novidade
  aprendida/embeddings), não mais um parâmetro. Não vou vender 0,33 como bom.
- **BPM 21/26**: os 5 erros são **razão 4:3 e 3:4** (96↔128, 95↔126, 101↔136,
  137↔92) — não é oitava, então a dobra de ×2/×0,5 não alcança. Se for para
  tratar, tem de ser uma dobra **métrica** declarada (3:4), e decidida com o
  dono, porque 3:4 é uma relação musical real (hemíola), não um erro de leitura.
- **Compasso 16/26**: os erros são 2 ou 3 onde a verdade é 4 — o motor pega
  **meio compasso** na maioria. `5/4` numa faixa 4|4 (0330) é erro puro.
- **Downbeats F 0,05** — derivados do compasso, e o compasso erra em 10/26; o
  número baixo é consequência, não medida independente.

## 12. Compasso: os 10 "erros" eram 6 de nível, e o motor agora declara (2026-12-09)

Placar: **16/26 exatos**. Lido o detalhe, a maior parte não é erro de leitura:

| caso | motor | anotação | razão | margem | o motor sabia? |
|---|---|---|---|---|---|
| 0091, 0276 | 3 | `6|4` (6) | **2,00** | 0,092 / 0,011 | não declarava |
| 0340, 0342, 0751, 0834 | 2 | `4|4` (4) | **2,00** | 0,005–0,035 | **sim** — o 4 era 2ª alternativa |
| 0071 | 2 | `3|4` (3) | 1,50 | 0,017 | **sim** — o 4 era 2ª alternativa |
| **0330** | **5** | `4|4` (4) | 0,80 | 0,000 | não — erro puro |
| **0383, 0711** | **3** | `4|4` (4) | 1,33 | **0,150 / 0,169** | não — erro confiante |

**O que os números dizem:**

1. **Seis erros são "metade da barra"** (razão exata 2,00). O áudio **não separa**
   2/4 de 4/4 numa música com acento a cada dois tempos — a mudança de harmonia
   a cada dois tempos descreve as duas. Forçar o motor a preferir 4 seria adotar
   a convenção do conjunto (97,6% das faixas são `4|4`), não medir o áudio.
2. **Cinco dos seis casos o motor já sabia** e não dizia: `alternativas` listava
   o dobro com escore dentro da margem (0,005 a 0,035).
3. **Os erros de verdade são 3** (0330 dizendo 5 numa 4/4; 0383 e 0711 dizendo 3
   numa 4/4 **com margem alta** — aí ele está confiante e errado).

**O que foi entregue:** o campo **`nivel_ambiguo`** no `Compasso` — quando o
dobro (ou o triplo) da barra fica a menos de `MARGEM_MINIMA` de escore, o
relatório passa a dizer "barra 2, mas 4 batidas ficam a 0,005 — nível métrico
ambíguo". Não muda a decisão; torna a ambiguidade **visível** para a camada de
cima (e para o placar). Medido: **5/26** faixas agora se declaram ambíguas, e são
exatamente as cinco em que o dobro empatava.

**Placar revisitado, com a métrica certa:** **16/26 exatos · 22/26 no mesmo nível
métrico · 5 declaram ambiguidade · 3 desacordos reais**. A régua passou a imprimir
os três números, porque "compasso 16/26" sozinho mentia sobre o que o motor faz.

## 13. Kernel do Foote: sondado, não é a alavanca (2026-12-09)

A hipótese era que ±8 s borrasse seções de 10 s (metade destas faixas). Medido
com **±4 s**: **F 0,32** contra **0,33** do ±8 s. Pior, e dentro do ruído. O
tamanho do kernel **não** é o que limita a F — o que limita é a **novidade**
(combinação croma + bandas, sem aprendizado). A sonda está registrada na
constante, para ninguém repetir a ideia achando que é nova.

## 14. Novidade aprendida: não supera o DSP com 26 faixas (2026-12-09)

A pergunta que sobrava era se **aprender** o peso das features moveria a F de
0,33. Protocolo, para não medir engano:

- features **as do motor** (`examples/estrutura_dump`: 12 de croma + 7 de banda
  por segundo, normalizadas);
- validação **por faixa** (leave-one-out) — validar por segundo dentro da mesma
  faixa vaza, porque a mesma batida aparece dos dois lados;
- métrica **a mesma** da régua: F de fronteiras com **±3 s**;
- regressão logística, features de **dois lados** (8 s antes, 8 s depois, e
  `|antes − depois|` — sem a terceira parte um modelo linear só exprime "alto",
  nunca "**mudou**"; foi o primeiro erro que a medição pegou).

**Resultado: F 0,31** (LOO, 26 faixas) contra **0,33** do DSP. Não supera.

**Dois defeitos do experimento que a régua pegou no caminho** (registrados porque
custaram rodadas):

1. **Rótulo de ±3 s marcava 35% dos segundos** como fronteira numa faixa de 10
   seções — o modelo aprendia "quase tudo é fronteira" e o F ia a **0,03** com
   zero picos em metade das faixas. Fronteira é **ponto**; a tolerância de 3 s é
   da avaliação, não do rótulo.
2. **Regra de pico da curva errada:** `1,5 × média local` é do Foote (curva
   linear, pode ser negativa). Numa **probabilidade** (0–1) ela rejeita pico por
   construção — com limiar absoluto de 0,5, a mesma medida subiu de **0,08 para
   0,31**. Comparar métodos exige dar a cada curva a regra de pico da sua escala.

**Veredito:** com 26 faixas o teto é **dado**, não método — a mesma parede do
nível 2 (+11,5 no treino, −9,6 na validação) e do PoC do modelo próprio. A linha
de novidade aprendida fica **fechada até o E-002**: quando houver mais material,
o protocolo está pronto e é reprodutível (`tools/novidade_aprendida.py` +
`examples/estrutura_dump`).

## 14. A.1/A.2: o compasso no semínima refinado (2026-12-15)

**A.1 (baseline, 26 faixas locais, anotações MIT do Harmonix):** BPM **21/26**,
compasso **16/26** exatos (nível **22/26**, ambiguidade declarada em **5**),
barra em 1× **8/26**, F fronteiras **0,32**, F batidas **0,31** e F downbeats
**0,05**.

**O diagnóstico do A.2:** o fator de tactus (2 / 0,5 / 2/3 de `tempo.bpm`)
estava sendo usado como unidade da barra, e o `periodo_s` escolhido por
`com_ataque` (fração de batidas com ataque) nem sempre era o semínima: em
**15/26** `compasso_s` saía 2×/0,5×/1,5× a anotada e o downbeat caía no pico de
harmonia (ex.: `0001_12step`, `inicio_s = 3,08 s`, terceiro tempo, contra a barra
em 2,12 s). A régua, por sua vez, comparava a contagem de `batidas_por_compasso`
(em semínimas) sem olhar a unidade em segundos; para medir a barra em segundos
neste corte usei o **espaçamento mediano dos downbeats anotados**, não
`sem * 60/BPM_do_metadado` (que erra 6|8 e 6|4).

**O que ficou no motor (`crates/mir_engine/src/compasso.rs`):** (1) a barra é
medida no **semínima refinado** em torno de `60/tempo.bpm` por busca 2D
período×fase na novidade — o refinamento recuperou o período anotado a ~0,01%
em 9/9 faixas testadas (o lag inteiro da autocorrelação erra ~0,1–0,3% e a
grade fixa deriva >70 ms ao longo da faixa); (2) o refinamento só é aceito com
ganho >5% sobre `p0` (no áudio sem pulso da fixture dourada o ganho é 1,6% e o
período do tempo fica); (3) o **5/4** só vence com `MARGEM_MINIMA` sobre o melhor
outro compasso (o 5/4 sintético tem 0,152 e fica; o 5 falso-frágil da fixture,
0,050, e o `0711`, 0,002, saem); (4) o **6** é avaliado só como **rival de
nível** (6|4 lido como 3 declara `nivel_ambiguo = 6`; como candidato cru ele
trocava 4/4 por 6/4 em três faixas); (5) o downbeat usa a fase do tempo 1 na
grade (o teste de escolher a fase só pelo acento caiu F downbeats de 0,08 para
0,03 — o croma ainda ajuda o **tamanho** da barra e a fase combinada ficou).

**Placar A.2 (medido com o áudio bruto, antes do recorte — ver §15):** BPM
**21/26** · compasso **16/26 exatos, nível 25/26** (1 outro: `0827` 4/4 lido 3
frágil com alternativas incluindo 4) · ambiguidade declarada em **13** · barra
1× **11/26** · F fronteiras **0,33** · F batidas **0,31** · F downbeats **0,14**.

**O que o A.2 não resolve (e o limite de medição):** o `0362` (6/8) e o `0067`
(3/4) leram a barra na oitava (0,5× e 1,98×) — é a pauta do A.3; o 5/4 real
(`Take Five`) fica para o A.4. O limite de duração do áudio local — 26 faixas
do YouTube com cauda maior que a original anotada — foi corrigido no §15.

## 15. Medição corrigida: corte à duração anotada (2026-12-15)

**O defeito de medição:** as 26 faixas locais são downloads do YouTube cuja
duração difere da original anotada (ex.: `0001` 204,4 s × 142,5 s; `0116`
236,9 s × 130,2 s; `0276` 537,3 s × 327,5 s). A sobra é **cauda** (os primeiros
beats anotados caem perto de t=0; não há intro deslocada grande) — o BPM e a
contagem de compasso não sentem o offset global, mas F de fronteiras/batidas/
downbeats contava a cauda como falso positivo.

**A correção:** `scripts/medir-harmonix.sh` corta cada áudio à `Duration` do
`metadata.csv` antes de chamar o motor (`ffmpeg -t`, WAV temporário; relatório
existente com duração maior que `Duration` + 5 s é regerado; falha alto sem
ffmpeg). `tools/regua_estrutura.py` também descarta defensivamente seções e
batidas além do `Duration` e registra o `recorte` no resultado — um relatório
antigo ou não cortado não vira falso positivo. Provado com `--autoteste`
(36 checagens) e `scripts/prova-regua-estrutura.sh` (inclui um relatório com
seção e batida além do `Duration` que continua F 1,00 e declara o descarte).
O cache do medidor foi exercitado nos dois sentidos num caso de 1 faixa:
relatório antigo de 204,4 s foi regerado para 142,47 s; a segunda rodada não
regerou.

**Placar re-medido (26 faixas cortadas):** BPM **22/26** (era 21: `0116`
recupera 102,2 contra 101, era 136) · compasso **16/26 exatos, nível 26/26**
(eram 22; `0827` fecha 4/4 exato) · ambiguidade declarada em **12** · barra em
1× **12/26** · F fronteiras **0,35** · F batidas **0,32** · F downbeats
**0,14**. A régua nova aplicada aos relatórios antigos (defensiva, sem
recortar áudio) já subia F fronteiras a 0,34; o corte do áudio melhorou o BPM
e o nível porque o motor passou a analisar só o trecho anotado.

**O que segue em aberto:** o início é assumido no tempo 0 (offset residual de
anotações/áudio de ~0,1–0,3 s; não se estima shift pelas anotações de batida
para não circular com a avaliação) e `0067`/`0071` são mais curtas que o
anotado (não dá para estender). Então F de batida/downbeat ainda é piso, e as
próximas alavancas são o A.3 (6/8×3/4 e alternados: `0362` e `0067` ainda leem
a barra na oitava; `0091`/`0276` 6/4 em mesmo nível) e o A.4 (5/4).

## 16. A.3: o ternário na oitava certa, 6/8 × 3/4 e alternados (2026-12-15)

**Alvos:** o A.2 deixou `0362_crazygirl` (6/8) com 3 batidas certas mas barra **0,5×**
(1,19 s contra 2,38 s) e `0067_deep` (3/4) com 3 certas e barra **1,98×**
(2,16 s contra 1,08 s); `0091`/`0276` (6/4) ficaram em mesmo nível com
`nivel_ambiguo` 4/6; *Our Film* é o primeiro caso de **alternados**.

**O que ficou no motor (`crates/mir_engine/src/compasso.rs`):**

1. **Arbitragem de oitava do ternário.** Quando a leitura é de 3 tempos, o
   motor avalia as três oitavas do semínima (`fator 1, 2, 0,5`, período
   refinado em cada uma) com a barra na faixa `0,85–3,60 s`; fica a de maior
   contraste, **mas se uma barra menor empata dentro de `MARGEM_MINIMA` fica a
   menor** (3/4 lido como 6/4 de dois compassos é hypercompasso). Casos:
   - `0362` (6/8): oitiva base m3 barra 1,19 s; `fator 0,5` m3 barra **2,38 s**
     com contraste bem maior (0,348 contra 0,126) → 1×, `dobra emdois`,
     sugestão **6/8**. `0362` era o caso em que o tempo de 151 BPM está no nível
     da **colcheia** (o semínima é o dobro).
   - `0067` (3/4): base m3 barra 2,16 s; oitiva menor `fator 2` m3 barra
     **1,08 s** fica a 0,037 (< 0,06) → menor vence, 1×, `dobra emtres`,
     sugestão **3/4** (o tempo de 83,3 BPM estava na metade).
   - `0071` (3/4): a barra menor (1,22 s) empata dentro da margem com a dobra
     (2,44 s) → fica a menor, como antes.
   - `0276` (6/4): fica em 3 batidas/1,03 s com `nivel_ambiguo=6` (a decisão
     entre 3/4 e 6/4 não é forçada; o 6 só é rival).
2. **Reconciliação sem sobrescrita.** A leitura do envelope (barra refinada,
   dobra, nome sugerido) é preservada; a relação bumbo×caixa entra como
   evidência no texto (`fonte = envelope+percussão`). O reconciliador antigo
   sobrescrevia 19/26 barras e nomes como `4/4` em 3/4 (`0067`/`0276`) e `6/8`
   em 4/4 (`0827`); a sugestão de nome passou de **6/26 para 14/26** acertos de
   nome (continua sugestão com alternativas, nunca `{time:}`).
3. **Alternados (`metrica_instavel`).** Novo campo booleano em `Compasso`:
   divide a grade em blocos de **8 compassos** e, em cada um, recalcula o melhor
   compasso; um bloco é discordante se outro compasso vence com evidência forte
   (`≥0,15` e mais de `0,15` acima do global do bloco). Se **≥1/3** dos blocos
   (e ≥2) discorda, `metrica_instavel = true`, `grade_confiavel()` é falso e a
   `regra` diz quantos blocos discordam. *Our Film* (arquivo local
   `tmp/anth/live16.wav`, fora do repo) fica **3 batidas, barra 1,08 s,
   margem 0,010, 23/40 blocos discordantes, sem grade** — o acerto de quem não
   sabe num metro que muda. Nos 26 do Harmonix só `0538` (4/10) e `0651` (que já
   eram frágeis, margem 0,003/0,004) sobem o campo; `0001` (2/12) e `0362`
   (1/11) ficam estáveis.

**Placar A.3 (26 faixas cortadas à duração anotada):** BPM **22/26** · compasso
**16/26 exatos, nível 26/26** · ambiguidade **11** · barra em 1× **14/26**
(era 12) · F fronteiras **0,35** · F batidas **0,32** · F downbeats **0,14** ·
sugestão de nome **14/26** (era 6). Os dois testes sintéticos antes ignorados
(`acha_a_valsa_ternaria` e `ve_o_compasso_fantasma_e_conta_a_entrada`) agora
passam e foram des-ignorados; foram adicionados
`a_oitava_do_ternario_arbitra_3_4_e_6_8`,
`a_percussao_nao_sobrescreve_a_leitura_do_envelope` e
`compassos_alternados_nao_ganham_grade_unica` (4/4 estável × blocos 4/4↔5/4).
`cargo test -p mir_engine` = **234** na unidade + integração; clippy, fmt e
`cargo check -p kentron_ffi` limpos.

**O que não foi forçado:** `0091` e `0276` (6/4) continuam em mesmo nível com
ambiguidade 4/6; `0113/0116/0538/0868` são erros de BPM 4:3/3:2 e ficam para a
pauta própria; *Our Film* é o único alternado real e foi medido no arquivo local
(não versionado). O piso de F batidas/downbeats segue o declarado no §15
(offset residual de início e `0067`/`0071` mais curtas que o anotado).

## 17. A.4: o cinco (5/4) arbitra a oitava e a grade subdividida não decide a barra (2026-12-15)

**Alvo:** o 5/4 (*Take Five*, Kenny Banks Jr., piano puro) e o 5 falso residual. O A.2 já tinha posto o 5 entre os candidatos com guarda de `MARGEM_MINIMA` sobre o melhor outro compasso e o `o_motor_le_cinco_por_quatro_pela_harmonia` verde; faltava o **5/4 numa oitava errada do tempo** (como o 3/4 e o 6/8 do A.3) e a grade de tempo que é subdivisão.

**O que ficou no motor (`crates/mir_engine/src/compasso.rs`):**

1. **Arbitragem de oitava do cinco.** A arbitragem do ternário virou `matches!(melhor, 3 | 5)`: o 5/4 testa as três oitavas do semínima (metade/igual/dobro) com a barra em `BARRA_MIN_S..BARRA_MAX_S` e fica com a que explica mais; empate dentro de `MARGEM_MINIMA` fica com a barra menor. A regra passa a dizer `unidade do compasso arbitrada entre oitavas`.
2. **Cobertura de ataque (`com_ataque_grid`).** Só concorre à arbitragem a grade em que pelo menos 75% das batidas têm ataque (`acento > 0,2 × máximo`) do melhor candidato. Sem o filtro, a grade de 0,25 s (metade do pulso) do 5/4 sintético de 120 BPM entrava por "barra menor" e o 5/4 de harmonia pura lia margem negativa (`-1,740`, com `alternativas 2 (1,878)`). Uma subdivisão com batidas vazias não é pulso; com o filtro o teste existente volta a ler 5 com margem ≥ `MARGEM_MINIMA`.
3. **Grade de tempo subdividida.** Se a grade do tempo é subdivisão (cobertura de ataque < 65% da grade uma oitava mais grossa), a unidade passa a ser a grade mais grossa. Ex.: 5/4 a 120 BPM com `tempo.bpm` declarado em 240 (tempo no dobro) tem p0 = 0,25 s contra o pulso real de 0,5 s; sem isso a leitura virava 2 batidas por compasso.

**Provas:** teste novo `o_cinco_por_quatro_arbitra_a_oitava_do_tempo_e_le_os_grupos`: 5/4 a 120 BPM com tempo em 60 e em 240 lê 5 batidas e barra ~2,5 s; as duas subdivisões aditivas (bumbo no 1 e caixa no 4 ou no 3) seguem 5/4. `o_motor_le_cinco_por_quatro_pela_harmonia` segue verde. A régua das 26 faixas cortadas ficou **idêntica ao A.3** (BPM 22/26, compasso 16/26 exatos, nível 26/26, ambiguidade 11, barra 1× 14/26, F fronteiras 0,35, F batidas 0,32, F downbeats 0,14, sugestão de nome 14/26) e nenhuma lê 5; *Our Film* segue 3 batidas, barra 1,08 s, margem 0,010, `metrica_instavel=true`. `cargo test -p mir_engine` = **235** na unidade + integração; clippy, fmt e `cargo check -p kentron_ffi` limpos.

**Limite declarado:** *Take Five* real não está no material local; o A.4 foi validado em 5/4 sintético (harmonia e bateria aditiva) e a medição da faixa real fica pendente do arquivo. Seguem abertos `0091`/`0276` (6/4 em mesmo nível), erros de BPM 4:3/3:2, **B** (transcrição/tablatura/partitura) e **C** (renderer S5).

## 18. B: da análise à notação — MusicXML, tablatura GPIF e abstenção (2026-12-15)

**A lacuna:** o `notation_bundle` só **lia** MusicXML/ATEX (e o parser ATEX só extraía acordes/letras, sem notas) e o motor não gerava partitura nem tablatura. O C (renderer) precisava de dado para desenhar; o B produz e valida esse dado no domínio, sem tocar a ponte FFI.

**O que entrou:**

1. **Modelo e escritores (`crates/notation_bundle`).** Novo módulo `notacao`: `Partitura` com compassos, eventos em **ticks de semicolcheia** (`TICKS_POR_SEMINIMA = 4`), notas MIDI, corda/traste e acorde; `validar()` recusa título vazio, fórmula não convencional (`7/5`), afinação fora de ordem, corda/traste que não fecha o MIDI, evento que passa do compasso e evento sem acorde nem nota. `musicxml::write` gera `score-partwise` 4.0 (attributes com divisions/key/time, direction de tempo, `<harmony>` com root/alter/kind/bass, `<note>` com pitch/duração/type, forward/backup) e `atex::write` gera GPIF/ATEX (MasterBars, Tuning/Pitches, Bars/Voices/Beats/Notes com String/Fret/Pitch na numeração GPIF, 1 = mais aguda). No caminho, o round-trip achou que o parser MusicXML ordenava harmonia de compassos diferentes empatada em `time = 0`; ele passou a acumular `measure_offset` (semínimas por compasso) e a ordem entre compassos sobrevive.
2. **Transcrição (`crates/mir_engine::notacao`).** `transcrever(&Report, titulo)` só começa se `Compasso::grade_confiavel()` — sem grade, devolve o motivo com os números (batidas, margem, aviso, instável) e não inventa compasso. Com grade, escolhe a fórmula (nome sugerido → primeira alternativa → `N/4`), posiciona `chords` na grade (evento só de acorde) e converte `linha_baixo` em tablatura de contrabaixo de 4 cordas (E1–A1–D2–G2 = 28/33/38/43), escolhendo o **menor traste** (`posicao_no_braco`) e a numeração GPIF; quantiza em ticks, evita sobreposição na mesma barra, corta na borda do compasso e **conta** notas fora da afinação, fora da grade e cortadas. Só compassos completos a partir de `inicio_s`.
3. **CLI.** `mir <audio> --musicxml` e `mir <audio> --atex` (mutuamente exclusivos), com resumo dos contadores na saída de erro e falha alta quando a grade não é confiável.

**Medido:** `0362_crazygirl` (6/8 confiável) → **88 compassos, 101 acordes, 98 notas de baixo**, 1 fora da afinação, 7 cortadas no compasso; `0001_12step` (4/4) → **95 compassos, 66 acordes, 147 notas**, 0 fora da afinação, 2 cortadas; MusicXML e GPIF bem formados (parser XML do Python) e relidos pelo parser do projeto. **Prova negativa:** `0538_you` (margem 0,002, `metrica_instavel`) sai com **erro** "sem grade confiável para notação" (exit 1).

**Provas:** `notation_bundle` **222** testes (novos `tests/notacao_tests.rs`: escrita/leitura MusicXML com acordes, baixo em barra, bemóis e sustenidos, escape de XML; escrita/leitura GPIF com tablatura; erros altos para sufixo desconhecido, traste errado, tablatura sem afinação/sem notas) e `mir_engine` **237** na unidade + integração (novos `tests/notacao_tests.rs`: 4/4 sintético até o MusicXML relido, 5/4 sintético com 20 ticks/barra, abstenção no silêncio); clippy `-D warnings`, fmt e `cargo check -p kentron_ffi` limpos.

**Limites declarados:** a partitura é **cifra com grade + linha do baixo**, não redução de piano/melodia — não há rastreador de pitch polifônico nem peso ONNX (exigiria `MANIFEST`); a cauda menor que um compasso e notas fora da grade são contadas e descartadas; o GPIF escrito ainda vai ser confrontado com o renderer no C; *Take Five* real segue sem arquivo local. **Próximo:** C — renderer S5 (alphaTab/OSMD) na `ScorePage`.

## 19. C: o renderer nativo da `ScorePage` e a ponte `notacao_da_analise` (2026-12-16)

**O que faltava:** o corte B produzia a notação no domínio/CLI, mas a tela era um placeholder (`ScorePage` sem dado) e a ponte não expunha a notação. O corte C fecha o caminho **motor → ponte → tela** sem embarcar alphaTab/OSMD/WebView: o renderer é **nativo em Flutter** (`CustomPainter` + `TextPainter`), offline e igual em mobile/desktop/web.

**O que entrou:**

1. **Ponte (`crates/kentron_ffi/src/bridge.rs`):** `notacao_da_analise(caminho, titulo) -> NotacaoResumo` adapta `mir_engine::notacao::Transcricao` a DTOs (`CompassoNotacao`, `EventoNotacao`, `NotaNotacao` com MIDI/nome/corda/traste e contadores de fora da afinação/da grade/cortadas). A função valida `is_file`, decodifica e analisa, chama `transcrever` e **devolve erro legível** quando não há grade confiável; título vazio cai no nome do arquivo. Bindings regerados com `flutter_rust_bridge_codegen` 2.13.0; `cargo fmt --all` pago.
2. **Renderer (`score_renderer.dart`):** `_ScoreStaffPainter` desenha 5 linhas de fá, clave `𝄢`, fórmula de compasso, compassos numerados, acordes acima, notas com altura por `BassChart.meiosEspacos` + deslocamento de oitava (`8vb`/`8va`), hastes e linhas suplementares; `_ScoreTabPainter` desenha uma linha por corda com nomes da afinação (MIDI→classe), barras, acordes e números de traste em chip de fundo. `ticksDaBarra` usa 4 ticks/semínima (4/4=16, 3/4 e 6/8=12, 5/4=20); `compassosPorSistema` distribui 1–4 compassos conforme a largura, com rolagem vertical.
3. **`ScorePage`:** carrega a notação do caminho analisado via carregador injetável (`carregar`), exibe título/tom/compasso/BPM/compassos/notas/instrumento, alterna **Partitura × Tablatura** (só quando `temTablatura`: afinação + nota com corda/traste), mostra **abstenção** sem grade, "sem eventos" quando não há acorde/nota e os contadores de avisos. O `BassChart` da importação passa caminho e título (título via `partesDaGravacao`).
4. **l10n e auditoria:** 15 chaves `score*` nos três ARBs; relatório `docs/audit/2026-12-16-notacao-e-scorepage.pdf` com 0 crítico/alto/médio e achado informativo **N-1** (a ScorePage reanalisa o áudio a cada abertura — custo, sem cache).

**Provas:** `flutter analyze` sem achados; `flutter test` **712 verdes, 5 pulados**, sendo **9 novos**: 7 hermeticamente em `score_page_test.dart` (render, alternância, abstenção, sem origem, sem linha do baixo, sem eventos, avisos) e 2 pela **ponte real** em `score_bridge_test.dart` (WAV sintético 4/4 gerado no teste devolve `compassoNum=4`, `compassoDen=4`, BPM ~120, compassos e eventos; arquivo inexistente falha alto). Rust: `kentron_ffi` 176, `mir_engine` 237 unidade + integração, `notation_bundle` 222. Gates: `clippy -D warnings`, `fmt --check`, `verificar_l10n.py`, `check_arb.py`, `verificar_refs.py`, `auditoria_seguranca.py --entrega`.

**Decisão e limites:** S5 (alphaTab/OSMD) **não foi executado**; o renderer nativo resolveu a tela sem JS/WebView e sem bundle externo, e fica como base para o que o motor um dia transcrever. O corte C **não** traz rastreador de pitch polifônico nem peso ONNX: a notação é cifra com grade + linha do baixo monofônica (tablatura de contrabaixo). O pedido do dono foi registrado no PENDING como pauta própria (**"R4 · rastreador de pitch polifônico e/ou peso ONNX para partitura completa"**): exige escolher/medir a técnica, declarar peso/licença/sha256 no `models/MANIFEST.toml` e ADR antes de integrar; *Take Five* real segue sem arquivo local.

## 20. Take Five real: o que o áudio desmente no 5/4 sintético (2026-12-16)

**Material:** o vídeo de referência <https://www.youtube.com/watch?v=WmGFM0j-fus> foi obtido localmente pelo fluxo já usado no acervo (`yt-dlp`, cliente `mweb`; o cliente padrão pedia cookies/“not a bot”), convertido a WAV em `tmp/takefive/WmGFM0j-fus.wav` — **403,2 s, 44,1 kHz, estéreo, 67,8 MiB, fora do versionamento**. O link continua sendo a referência (ADR-0013); o arquivo mede, não embarca.

**O que o motor A.1–A.4 lê no real:** `4/4`, `periodo_s 0,702 s`, `compasso_s 2,807 s`, `bpm 171,6`, `margem 0,021` (alternativas `4 (0.051), 3 (0.030), 6 (0.029)`), `metrica_instavel=true` (6/17 blocos), `grade_confiavel=false`; o `--musicxml`/`--atex` **abstém** (exit 1, “sem grade confiável”). O relatório tem 133 acordes (confiança baixa 0,03–0,09, tom Bbm/Ebm), 12 notas de baixo (gate monofônico), 26 seções por repetição.

**Diagnóstico medido:**

- **Tempo variável de solo.** Autocorrelação global da novidade: batida **0,3497 s** (171,6 BPM); da croma: 0,3544 s; barra ~**1,803 s** (nova) / 1,815 s (croma) — coerente com 5 batidas de ~0,36 s. Janelas de 12 s mostram pulso de **~157–182 BPM** e barra **~1,7–1,9 s** (não há um período fixo que atravesse 403 s sem derivar); `refinar_grade` global só procura ±1%.
- **Troca de meio tempo do A.4 dispara.** No grid base `p0=0,3497`: cobertura de ataque 0,139 e melhor combo `4/2 = 0,060` contra `5/4 = 0,037`; no coarser `0,7018`: cobertura 0,280 e melhor `5/2 = 0,070` contra `4/0 = 0,051` — mas `5×0,7018 = 3,51 s` é **dois compassos reais** e a guarda de `MARGEM_MINIMA` (margem 0,019) descarta o 5; sobra o 4/4 frágil.
- **Harmonia/anchor:** o croma mostra periodicidade de 0,35 s e ~1,81 s, mas o `perfil_harmonico` do 5/4 no grid base é negativo/instável (a harmonia do solo não troca de forma limpa a cada 5 batidas).

**Instrumento novo (`medir_por_janela`):** em `crates/mir_engine/src/compasso.rs`, mede período/fase/compasso por janela em busca larga **−15% a +18%** em torno do `estimate_tempo` global, maximizando a **média** dos acentos da grade (a soma puxava para o período mais curto — 197–202 BPM falsos), com **cobertura de ataque ≥ 0,5** (sem ela um grid esparso vencia por `acento_rel ~1` num 4/4 sintético) e a mesma guarda do 5/4; devolve `LeituraJanela { inicio_s, fim_s, bpm, periodo_s, batidas_por_compasso, margem, escore }`. **Não altera `analisar`** (A.1–A.4 intactos). CLI: `mir <audio> --compasso-janela <s> [--passo <s>] [--json]`. Teste sintético 4/4 e 5/4 a 120 BPM (janela curta rejeita).

**Medição local no Take Five real:** 16 s/8 s → **5/4 em 19/45** (2/4 4 · 3/4 10 · 4/4 12); 24 s/12 s → **5/4 em 11/26** (2/4 2 · 3/4 7 · 4/4 6); 32 s/16 s → **4/4 em 10/20** (5/4 5). O 5/4 é **pluralidade** em janelas curtas, mas janelas longas invertem para 4/4: **não há consenso robusto** — o medidor é diagnóstico, não publica grade nem partitura. O medidor local ainda não distingue “tempo variável” de “mudança de fórmula” e não substitui um beat tracker com continuidade.

**Limites e próximo passo:** o *Take Five* real **não fecha** o caso; o 5/4 sintético a 120 BPM não transfere para o solo ao vivo. Próximo passo técnico: **grade piecewise / tempo curve** (beats rastreados com continuidade) + evidência de acento/harmonia para solo, e só então a notação por seção; a **transcrição polifônica** depende do rastreador de pitch/peso ONNX (pauta própria no PENDING). O arquivo real fica em `tmp/takefive/` (ignorado), não no git.

## 21. Take Five real, 2º sinal: a banda grave separa o pulso/barra (2026-12-16)

**Por que a banda grave:** no *Take Five* real o fluxo de banda larga se perde na figuração aguda da mão direita — o pico de pulso oscila (0,28–0,38 s) e a barra cai em harmônicos de 4/4/6. O fluxo espectral **log da banda 30–200 Hz** (acompanhamento/baixo) é estável: pulso ~0,36 s, barra ~1,80 s, razão ~4,9–5,0.

**No código (`compasso.rs`):** novos helpers privados `fluxo_espectral_banda_log`, `suavizar_envelope([0,25,0,5,0,25])`, `pico_autocorrelacao` e `evidencia_razao_grave` (pulso em ±25–35% do `p0` global; barra entre 1,8 e 6,5 pulsos; pisos 0,08/0,05; razão dentro de 0,30 de inteiro 2..5). `LeituraJanela` passa a carregar `batidas_por_razao: Option<u8>`, `razao_banda`, `pulso_banda_s` e `barra_banda_s`; o CLI imprime o placar `combos` × `razão grave` e, por janela, `razão 5/4 (r=4.80)`. **Não altera `batidas_por_compasso` nem `analisar`** (A.1–A.4 intactos).

**Medição no real:** 32 s/16 s → **5/4 17/19 válidas** (3/4 1, 4/4 1); 24 s/12 s → **5/4 18/24** (3/4 5, 4/4 1); 16 s/8 s → **5/4 29/40** (3/4 9, 4/4 2). Os combos de acento/harmonia, no mesmo arquivo, davam 5/4 11/26 (24 s) e 4/4 10/20 (32 s): a divergência mostra que a razão enxerga o ciclo 5, mas ainda falta o **grid contínuo**.

**Limite declarado:** a mesma razão, em teste exploratório Python nos **26 do Harmonix**, acertou só **16/26** global (12/20 nas frágeis): em 4/4 o pico de barra pode cair em 2×/3×/6× o pulso. É **evidência diagnóstica**, não classificador; nenhum limiar foi apertado para forçar 5/4. **Próximo:** combinar razão grave + acento/harmonia com **continuidade de fase/tempo** (beat tracker / grade piecewise) e só então notação por seção; a transcrição polifônica depende do rastreador de pitch/ONNX. O caso segue aberto; o teste sintético cobre os campos novos; `mir_engine` 238 unidade + integração, clippy/fmt limpos.

## 22. Take Five real, 3º sinal: a grade contínua (beat tracker) sustenta 5/4 (2026-12-16)

**A pergunta que ficou do §21:** a razão da banda grave confirma 5/4, mas o medidor por janelas ainda media cada janela numa grade **fixa**; o tempo do solo varia (~157–182 BPM) e uma grade única morre antes do fim. Faltava **seguir as batidas** com continuidade de fase/tempo.

**O que entrou (`crates/mir_engine/src/compasso.rs`):** `rastrear_grade(&Audio) -> Option<GradeContinua>` (diagnóstico; **não altera `analisar`**), com CLI `mir <audio> --grade-continua [--json]`:

1. **Espectro próprio 2048/512** (≈86 quadros/s, ~11,6 ms) para resolver o pulso sem multiplicar memória; fluxo espectral log da banda **30–200 Hz** com média móvel de 5 e normalização (média 0, desvio 1, corte em 0).
2. **Período de referência** pelo pico de autocorrelação da própria banda grave em ±25–35% do `p0 = 60/estimate_tempo.bpm` (no Take Five dá ~0,36 s, não os 0,3497 s da novidade de banda larga).
3. **Pulsos por programação dinâmica estilo Ellis (2007):** `score[i] = env[i] + max_tau (score[tau] − 100·ln((i−tau)/p)²)` para `tau` entre 0,5p e 2p; backtrace do máximo na última janela. O tempo pode **variar** localmente; a grade não é fixa.
4. **Acento por batida** (fluxo grave médio em [i−2, i+4) quadros), normalizado; para cada `k = 2..=7`, escolhe a fase de maior acento médio; escolhe o vencedor entre `COMPASSOS` [2,3,4,5] com a **guarda 5/4** (se o 5 lidera com margem < `MARGEM_MINIMA`, sai da disputa e a margem é remedida entre os restantes); `votos_dos_blocos` repete a escolha local em blocos de 50 pulsos.

**Medição no Take Five real (`tmp/takefive/WmGFM0j-fus.wav`, 403,2 s):** **1.123 pulsos**, BPM mediano **166,7**, período mediano **0,360 s**, faixa **0,313–0,406 s** (tempo variável de verdade), **5/4** fase 3, escore **0,226**, margem **0,157**; escores 2..7 = **0,018 · 0,069 · 0,032 · 0,226 · 0,072 · 0,087** (o 5/4 bate o 7/4 em 0,139); ~**224 compassos completos**; votos por bloco de 50 pulsos: **5/4 17**, 7/4 4, 4/4 1, 6/4 1 (23 blocos); primeira batida 0,093 s, última 402,495 s. Ou seja: **a continuidade de pulso resolve o que a janela fixa não resolvia** — o 5/4 passa a ter evidência forte e estável no real, não só pluralidade.

**Teste e exploração:** `a_grade_continua_rastreia_pulsos_e_le_4_4_e_5_4` (sintético 4/4 e 5/4 a 120 BPM com acento de barra; BPM ±4, vencedor, margem ≥ `MARGEM_MINIMA`, maioria dos blocos). Rodando o CLI `--grade-continua --json` nas 26 faixas cortadas do Harmonix (exploratório, não gate; comparação com o numerador do `metadata.csv`): **4/4 em 20/21** (só `0868_puton` lê 3 batidas, margem 0,008), **3/4 2/2**, **6/8 lido 3 1/1**, **6/4 lido 4/3 0/2** (os mesmos `0091`/`0276` em aberto). O acerto é bom onde o grave tem periodicidade; os casos de 6/4 seguem a pauta conhecida.

**Provas e limite:** `mir_engine` 247 na biblioteca + integrações (300 no total, 2 ignorados); clippy `-D warnings`, fmt e `cargo check -p kentron_ffi` limpos. `GradeContinua` ainda é **diagnóstico**: não posiciona compassos/notas em segundos nem alimenta o `Partitura`/MusicXML/GPIF; falta a **grade piecewise/tempo curve** (mapear `batidas_s` + fase para compassos) e o alinhamento por seção, incluindo os 4/23 blocos que não votam 5/4.

## 23. Basic Pitch ONNX: o rastreador polifônico como spike declarado (2026-12-16)

**O pedido:** o dono pediu um **rastreador de pitch polifônico e/ou peso ONNX** para a partitura completa (o corte B/C só entrega cifra com grade + linha do baixo monofônica) e o *Take Five* real é **piano solo**. O `ort` já era dependência do motor; faltava modelo com licença compatível, peso declarado e decodificador.

**Escolha e como foi medido antes de integrar:** **Basic Pitch** (`nmp.onnx` de `spotify/basic-pitch`, ICASSP 2022) — **Apache-2.0** (código e pesos), **230.444 bytes**, sha256 `2c3c1d144bfa61ad236e92e169c13535c880469a12a047d4e73451f2c059a0ec`, URL oficial pinada no commit `dfb20ef559dff1792e11e022f3f0c7008c1dee6d`. O grafo recebe áudio cru mono 22.050 Hz em janelas de 43.844 amostras (sobreposição de 30 quadros de 256) e devolve `note`/`onset` `[1, 172, 88]` por janela (86 quadros/s, MIDI 21..=108) e `contour` `[1,172,264]`. Conferido no grafo ONNX: `StatefulPartitionedCall:1` (`conv2d_3`) é `note`, `:2` (`conv2d_5`) é `onset`; `:0` é contorno (ignorado). O decodificador em Rust é porta de `basic_pitch/note_creation.py`: `get_infered_onsets` (máximo entre onset previsto e diferença de quadros em 1–2 passos), picos locais ≥ 0,5, recorte da nota até 11 quadros abaixo de 0,3, vizinhos ±1 semitom zerados, amostra mínima de 11 quadros, `melodia_trick` (nota sustentada sem ataque explícito, com máximo por coluna para não varrer 3M valores a cada nota) e tempos `model_frames_to_time` com o offset de janela (`+0,0018 s` incluso). Limiares oficiais: onset 0,5; frame 0,3; mínimo 11 quadros; `energy_tol` 11.

**O que entrou:** `models/MANIFEST.toml` ganhou `basic_pitch_nmp_onnx` (Apache-2.0, bytes, sha256, URL, `distribuicao = download-da-origem-oficial`, `notices = THIRD_PARTY_NOTICES.md`); `THIRD_PARTY_NOTICES.md` ganhou a seção 2 com autor, licença e citação; `scripts/baixar-peso-basic-pitch.sh` baixa para `models/weights/basic_pitch/nmp.onnx` via `.part`, confere sha256+tamanho e só promove depois; `crates/mir_engine/src/pitch_polifonico.rs` expõe `inferir`, `decodificar` (puro) e `transcrever_polifonico`; o CLI ganhou `--notas-polifonicas [--modelo <caminho>] [--json]`; **ADR-0041** (`docs/adr/0041-transcricao-polifonica-basic-pitch-onnx.md`) foi proposta e **aceita pelo dono em 2026-12-16: "ADR-0041 aceita"** — o spike está aprovado como direção; a integração no app e na notação segue condicionada ao gabarito próprio (precisão/recordação) e ao gate de abstenção/confiança.

**Medições:** tríade de Dó maior sintética (C4-E4-G4, 2 s) → notas 60/64/67 reconhecidas; silêncio → 0 notas; nota de 8 quadros (< 11) descartada; duas notas seguidas da mesma altura separam no ataque; no ***Take Five* real** (403,2 s) → **3.584 eventos**, MIDI **27–99** (D#1–D#7), **~11,9 s** de inferência + decodificação (CPU release, 2 threads, inclui reamostragem de 44,1→22,05 kHz; ~2% do tempo real). O módulo tem **8** testes (o do modelo só roda quando o peso existe; os outros usam ativações sintéticas) e o teste do MANIFEST confere sha256/URL/bytes. `mir_engine` 247 na biblioteca (300 no total, 2 ignorados), `clippy -D warnings`, fmt e `cargo check -p kentron_ffi` limpos; `shellcheck` no script novo limpo.

**Limite declarado e o que fica para depois:** (a) **não há gabarito** próprio de notas simultâneas/ataques — precisão/recordação não foram medidas e os 3.584 eventos podem ter oitavas/ecos; (b) nada foi integrado em `analisar`, `notacao::transcrever`, MusicXML/GPIF, ponte FFI ou `ScorePage` — a DECISÃO é do dono na ADR-0041; (c) o modelo ocupa ~24 MB de ativações para 7 min e o decodificador ainda tem margem de otimização; (d) onde o peso mora no app (bundle × download) e o gate de abstenção/confiança ficam abertos. A alternativa DSP (HPSS + picos) não foi construída/medida; fica como linha de comparação.

## 24. Basic Pitch: o gabarito próprio e o perfil medido (2026-12-16)

**Depois do aceite da ADR-0041** ("ADR-0041 aceita"), o spike foi medido contra um gabarito construído com **amostras reais de piano** do dono (o WAV cromático A-1..C7 do SampleTank em `~/Music/kentron-amostras/piano_capturas/`, fora do repo). O script `tools/bench/polifonia.py` recorta notas isoladas reais dessas amostras, remonta quatro peças com **partitura conhecida** — **A** 5/4 a 120 BPM (28 notas), **B** 4/4 a 90 BPM (40), **C** 20 notas isoladas e **D** 5/4 a 100 BPM com acordes largos + ruído leve (51) — e grava WAV + JSON (`{start,end,midi}`) em `/tmp` (sem áudio no repositório). O avaliador é o exemplo Rust `medir_polifonia`, com o critério de transcrição do `mir_eval`: mesma altura e ataque a ≤ 50 ms, casamento guloso pelo ataque mais próximo; `--varre` varre ataque × quadro × `melodia_trick`.

**O que a varredura mostrou:** o perfil oficial do Basic Pitch (`ataque 0,5`, `quadro 0,3`, `melodia_trick` ligado) tem **F1 0,750 / 0,667 / 0,826 / 0,647** nos gabaritos A/B/C/D (média **0,722**; precisão 0,49–0,73; revocação 0,86–0,98). O perfil **medido** (`Limiares::medido`: ataque **0,7**, quadro **0,3**, **sem** `melodia_trick`) tem **F1 0,871 / 0,817 / 0,818 / 0,804** (média **0,828**; precisão 0,72–0,79; revocação 0,84–0,96). O ganho é principalmente **precisão**: podar ataques fracos e oitavas falsas — na peça A, 8 dos 17 falsos positivos do oficial eram oitava (o oficial chegou a 44 eventos para 28 notas; o medido, 34). Na C (notas isoladas) o oficial ainda empata/ganha em F1 (0,826 × 0,818), então o perfil medido não é dominante em todo regime.

**O que entrou no código:** `Limiares::oficial()` preserva os defaults do Basic Pitch; `Limiares::medido()` é o **default** de `decodificar`; `decodificar_com` aceita limiares explícitos; o CLI ganhou `--perfil medido|oficial` (default medido); o exemplo `medir_polifonia` ficou como instrumento reprodutível do gabarito. No *Take Five* real o perfil medido deu **2.450 eventos** (contra 3.584 do oficial), faixa **MIDI 38–99** (contra 27–99: o oficial pegava notas graves espúrias no trecho quieto inicial), ~11,2 s de inferência+decodificação. O teste sintético da senoide pura (C4-E4-G4) só passa com o perfil oficial: a ativação de ataque ali fica abaixo de 0,7 — o teste do modelo foi mantido no oficial de propósito.

**Limites e próximo:** o gabarito é de **amostras reais encadeadas**, não performance humana nem mix; são 4 peças pequenas, todas da mesma biblioteca de timbre; `melodia_trick=false` foi testado só em notas que têm ataque explícito; e **ainda não existe gate de abstenção/confiança** (o que impede dizer "não transcrevo" quando o áudio não é adequado). Nada foi integrado em `analisar`, `notacao::transcrever`, MusicXML/GPIF, FFI ou `ScorePage`. Próximo: mais material real (se possível uma gravação do dono), desenhar o gate de abstenção e então integrar as notas à notação — junto com a grade piecewise do Take Five (§22).

## 25. Take Five real: da grade contínua à primeira partitura polifônica em MusicXML (2026-12-16)

**A junção das duas frentes:** o §22 deu pulsos contínuos e 5/4 no Take Five real (`GradeContinua`); o §23–24 deu o rastreador polifônico com perfil medido. Faltava transformar `batidas_s` + notas detectadas em **Partitura**. Entrou:

1. **`GradeContinua::confiavel()`** (`compasso.rs`): compasso decidido em 2..=6, margem ≥ `MARGEM_MINIMA` e **maioria dos blocos de 50 pulsos** votando no vencedor. No Take Five: margem 0,157, 17/23 blocos → confiável; em `0868_puton` (margem 0,008) ou votação dividida → abstém.
2. **Notação polifônica** (`notacao.rs`): `portao_polifonico` (grade confiável + ≥ 1 nota + densidade ≤ **10 notas/s**; medido como guarda de sanidade: silêncio/ruído branco/rosa dão 0 notas, misturas reais 1,4–2,3 notas/s, Take Five 6,1 notas/s) e `montar_partitura_polifonica`: cada pulso = semínima = 4 ticks (`TICKS_POR_SEMININA`), então 5/4 = 20 ticks por compasso; a posição em batidas é fracionária entre batidas rastreadas (tempo interpolado linearmente, com uma batida final extrapolada para fechar o último compasso); a nota que cruza a barra é **cortada e contada**; notas no mesmo `(barra, tick, duração)` viram um `EventoNotado` com várias `NotaNotada` (sem tablatura); BPM mediano da grade; `Partitura::validar()` e MusicXML também relido pelo parser. As linhas antes da primeira barra completa ou depois da última ficam fora e são contadas.
3. **Pipeline + CLI:** `notacao::transcrever_polifonico(audio, titulo, modelo, limiares)` e `mir <audio> --musicxml-polifonico [--modelo <caminho>] [--perfil medido|oficial]`, exclusivo com `--musicxml`/`--atex`; **não toca** `analisar`, `notacao::transcrever` (cifra+baixo), `--musicxml`, `--notas-polifonicas` nem FFI/`ScorePage`.

**Medição no Take Five real (403,2 s, perfil medido):** **224 compassos de 5/4**, BPM mediano **166,7**, **2.450 notas** notadas de 2.450 detectadas (oficial: 3.584), **0 fora da grade**, **271 cortadas** no compasso, **704 baixa confiança** (amplitude < 0,5, contadas e não filtradas), margem 0,157, 17/23 blocos. O XML gerado tem 224 `<measure>`, `<time>5/4</time>`, `<divisions>4</divisions>`, 2.450 `<note>` e 375 `<chord/>`; as 4 primeiras barras estão vazias (o áudio fica em silêncio/ruído até ~9,8 s; a barra 0 começa em ~1,2 s e o primeiro evento anotado é o compasso 5). Abstenção medida: `branco.wav`/`rosa.wav` saem com exit 1 ("grade contínua sem confiança ... 0/1 bloco(s)"); silêncio/ruído também caem no portão de notas vazias; testes cobrem margem/minoria/sem-notas/densidade.

**Provas:** `notacao::tests::transcricao_polifonica_mapeia_notas_na_grade_continua_5_4` (acorde no tempo 0, melodia deslocada, nota atravessando a barra cortada em 2 ticks, nota fora antes/depois, baixa confiança, round-trip MusicXML), `transcricao_polifonica_abstem_quando_grade_ou_notas_falham` e `compasso::tests::grade_continua_abstem_sem_margem_ou_sem_maioria_de_blocos`. `mir_engine` **304** no total (2 ignorados); clippy/fmt/FFI check limpos.

**Limites declarados:** a acurácia das notas **no áudio real** não tem gabarito (só nos 4 gabaritos de amostras, F1 médio 0,83 no perfil medido); o **tempo variável** não é escrito no MusicXML (vai o BPM mediano; a grade piecewise só existe no mapeamento de tempo para ticks); notas cortadas **não** ganham ligaduras; 704/2.450 notas são baixa confiança; o portão de densidade é guarda de sanidade, não classificação de adequação; o peso ainda não mora no app; nada foi levado à ponte FFI/`ScorePage`/renderer. Próximo: confrontar a partitura com o ouvido/referência do dono, calibrar confiança por nota e só então decidir a integração na tela.
