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
