# Guia de Padrões e Sintaxe para Cifras Avançadas e Mapas de Arranjo

## 1. Existe um padrão universal?

**Não existe um padrão único e universal em formato de texto simples (ASCII/Markdown)** que contemple simultaneamente harmonia, divisão silábica, rítmica detalhada, riffs, viradas de bateria, dinâmica e orquestração (entrada e saída de instrumentos).

Na indústria musical, o que mais se aproxima de um padrão universal para esse nível de detalhamento é a **partitura tradicional** (ou formatos digitais estruturados como **MusicXML** e **Guitar Pro**). Para leitura rápida em palco e estúdio, o mercado divide essas necessidades entre formatos especializados:

| Sistema / Formato | O que cobre bem | Limitações |
| :--- | :--- | :--- |
| **ChordPro (`.cho` / `.chopro`)** | Letra, alinhamento silábico exato (`[Am]Pa-la-vra`), metadados (`{tempo: 120}`, `{time: 4/4}`), seções (`{start_of_chorus}`). | Não representa divisão rítmica interna do compasso, viradas de bateria, dinâmica detalhada ou entrada/saída de instrumentos. |
| **Nashville Number System (NNS)** | Graus harmônicos (`1`, `4`, `5m`), grade de compassos, antecipações/ataques (`^` ou `<`), paradas (*diamond* `<>`, *push*), dinâmica geral. | Não possui letra nem divisão silábica; exige conhecimento prévio da melodia ou guia de áudio. |
| **Lead Sheet / Real Book** | Melodia exata, ritmo, acordes, forma (`A`, `B`, `Coda`), andamento, dinâmicas (`mf`, `cresc.`), convenções rítmicas (*kicks*). | Não comporta letras longas com múltiplos versos nem detalhamento de timbres/arranjo de banda completa. |
| **iReal Pro / Band-in-a-Box** | Grade de compassos, acordes, repetições, estilo rítmico, BPM e dinâmica por seção. | Sem letra, sem riffs nota a nota e sem marcação silábica. |
| **Partitura + Tablatura (MusicXML / Guitar Pro)** | Cobre 100% dos requisitos: BPM, fórmulas de compasso, riffs, solos, viradas de bateria, dinâmicas e faixas por instrumento. | Inviável para leitura rápida de palco em texto puro; exige renderizador gráfico dedicado. |

---

## 2. Legenda de Convenções (Padrão Híbrido de Estúdio)

Para unificar **harmonia, ritmo, arranjo e letra** em um único documento legível, utilizam-se convenções consolidadas de *charts* de estúdio e ensaio:

### A. Metadados e Andamento
* **Andamento:** `BPM: 120` ou `♩ = 120`
* **Fórmula de Compasso:** `4/4`, `6/8`, `7/8`, etc.
* **Subdivisão / Feel:** `16th-note feel` (semicolcheia), `8th-note groove` (colcheia), `Swing 8ths` (tercinado/swing).
* **Alterações de Tempo:** `>>> RITARDANDO -> NOVO BPM: 96 <<<` ou `>>> ACCELERANDO -> BPM: 132 <<<`.

### B. Estrutura e Energia Musical (Dinâmica)
* Cabeçalhos de seção entre colchetes indicando função, escala numérica de energia (`1/5` a `5/5`), dinâmica tradicional (`pp`, `p`, `mp`, `mf`, `f`, `ff`) e textura instrumental:
  * Exemplo: `[REFRÃO - Energia: 5/5 (ff) | Full Band - Pratos abertos]`

### C. Compasso, Divisão Rítmica e Ataques
* `|` : Barra de compasso.
* `/` : Marcação de pulso (tempo) dentro do compasso (ex: `| Am / / / |` = 4 tempos no acorde de Am).
* `^` ou `<` : **Ataque antecipado (*Push*)** — o acorde entra uma colcheia ou semicolcheia antes da cabeça do tempo/compasso seguinte.
* `>` : **Acento / Convenção (*Kick*)** — ataque enfatizado pela banda inteira.
* `X` ou `//` : **Pausa seca (*Stop-time* / *Break*)** — corte imediato do som.
* `<>` : **Sustentação (*Diamond* / *Let ring*)** — deixa o acorde soar livremente pelo tempo indicado.

### D. Instrumentação, Viradas, Riffs e Solos
* **Entrada/Saída de Instrumentos:** `(Tacet Bateria)`, `(Entra Baixo)`, `(Apenas Voz e Piano)`.
* **Viradas de Bateria (*Fills*):** `(Fill Bat. 2 tempos: Caixa/Surdo)` posicionado no compasso de transição.
* **Riffs e Solos:** Tablatura *inline* em fonte monoespaçada ou notação de altura + figura rítmica entre parênteses: `Riff: (E4 - G4 - A4 - Bb4)`.

---

## 3. Exemplo 1: Cifra Completa Unificada (Formato Texto / Palco)

Este modelo combina **grade rítmica**, **alinhamento silábico estilo ChordPro** e **mapa de arranjo**:

```text
TÍTULO: Horizonte de Concreto (Exemplo de Arranjo)
TONALIDADE: Am | BPM: 112 | COMPASSO: 4/4 | FEEL: Semicolcheia (16th-note groove)
DINÂMICA GLOBAL: Crescente gradual até o Refrão 2, queda brusca na Ponte

================================================================================
[INTRO - Energia: 2/5 (mp) | Guitarra Clean (Delay) + Pad Sintetizador]
(Bateria e Baixo: TACET)

| Am7       /   /   /   | Fmaj7     /   /   /   | C         /   /   /   | G6        /   /   /   |
  Riff Gtr: e|--5-7-8-7-5---------|--5-7-8-10-8-7-------|---------------------|---------------------|
            B|------------8-5-----|---------------8-----|---------------------|---------------------|

[VERSO 1 - Energia: 3/5 (mf) | Entra Baixo (notas longas) + Chimbal fechado]
(Caixa da bateria entra apenas no 4º compasso)

| Am7               | Fmaj7             | C                 | G6          ^Em7  |
  Quan-do o [Am7]som co-me-ça a [Fmaj7]su-bir na [C]sa-la, o [G6]tem-po a-^ce-le-ra [Em7]

| Am7               | Fmaj7             | C                 | G                 |
  Ca-da [Am7]no-ta en-con-tra o [Fmaj7]seu lu-[C]gar   (Fill Bat. 2 tempos: Caixa/Surdo)

[PRÉ-REFRÃO - Energia: 4/5 (f) | Entra Bateria completa + Guitarra Drive leve]
(Mudança de subdivisão: Bumbo marcando semínimas - Four-on-the-floor)

| Dm7       /   /   /   | Em7       /   /   /   | Fmaj7     /   >G   >G  |
  [Dm7]Pre-pa-ra o a-[Em7]ta-que an-tes [Fmaj7]do re-[>G]frão [>G]vir!
                                                  (Convenção Banda: 2 ataques secos nos tempos 3 e 4)

[REFRÃO - Energia: 5/5 (ff) | Full Band - Pratos abertos + Guitarra Distorção]

| Am7       /   /   /   | Fmaj7     /   /   /   | C         /   ^G/B  /   | Am7       /   /   /   |
  [Am7]Es-se é o [Fmaj7]pon-to al-to [C]da can-[^G/B]ção, on-de [Am7]tu-do ex-plo-de

[PONTE / SOLO - Energia: 4/5 (f) -> 2/5 (p) | Mudança de Andamento e Compasso]
>>> RITARDANDO no último compasso do refrão -> NOVO BPM: 96 | COMPASSO: 6/8 <<<
(Guitarra Base: TACET | Baixo: Pedal em Lá | Guitarra Solo: Entra com Overdrive)

| Am        /   /   /   /   /   | D9        /   /   /   /   /   |
  Solo Gtr (Frase 1): A4(semínima) - C5(colcheia) - D5 - E5 - G5(mínima pontuada)

| Fmaj7     /   /   E7(#9)  /   /   | Am9 <> (Let ring - 6 tempos) |
  (Bateria e Baixo SAEM na cabeça do Am9 - Decrescendo até o silêncio)
```

---

## 4. Exemplo 2: Formato ChordPro Estendido (Compatível com Apps de Palco)

Softwares como **OnSong**, **MobileSheets** e **Planning Center** utilizam diretivas entre chaves `{}` para processar metadados e comentários de arranjo sem quebrar a leitura automática:

```chordpro
{title: Horizonte de Concreto}
{key: Am}
{tempo: 112}
{time: 4/4}
{comment: Feel: 16th-note groove}

{start_of_verse: Verso 1 - Energia 3/5 (mf)}
{comment: Entra Baixo + Chimbal fechado | Caixa entra no comp. 4}
Quan-do o [Am7]som co-me-ça a [Fmaj7]su-bir na [C]sa-la, o [G6]tem-po a-[^Em7]ce-le-ra
Ca-da [Am7]no-ta en-con-tra o [Fmaj7]seu lu-[C]gar [G]{comment: Fill Bateria (2 tempos)}
{end_of_verse}

{start_of_chorus: Refrão - Energia 5/5 (ff) - Full Band}
[Am7]Es-se é o [Fmaj7]pon-to al-to [C]da can-[^G/B]ção, on-de [Am7]tu-do ex-plo-de
{end_of_chorus}

{tempo: 96}
{time: 6/8}
{start_of_bridge: Ponte / Solo - Energia 2/5 (p)}
{comment: Guitarra Base TACET | Baixo Pedal em A}
[Am] [D9] [Fmaj7] [E7#9] [Am9<>]
{end_of_bridge}
```

---

## 5. Exemplo 3: Modelo Estruturado para Software (JSON Indexado por Tempo)

Para sistemas que precisam **sincronizar cifras com áudio**, gerar gráficos de energia ou renderizar partituras/cifras responsivas sem problemas de alinhamento de fonte, o padrão ideal separa a **linha do tempo (compassos e tempos decimais)** das **camadas de eventos**:

```json
{
  "metadata": {
    "title": "Horizonte de Concreto",
    "initialBpm": 112,
    "initialTimeSignature": "4/4",
    "subdivision": "16th",
    "key": "Am"
  },
  "sections": [
    {
      "id": "verse_1",
      "name": "Verso 1",
      "startMeasure": 5,
      "energyLevel": 3,
      "dynamic": "mf",
      "instrumentation": {
        "active": ["vocals", "electric_guitar_clean", "bass", "hihat"],
        "tacet": ["snare", "kick"]
      }
    },
    {
      "id": "bridge_solo",
      "name": "Ponte / Solo",
      "startMeasure": 21,
      "bpmChange": 96,
      "timeSignatureChange": "6/8",
      "energyLevel": 2,
      "dynamic": "p"
    }
  ],
  "timelineEvents": [
    {
      "measure": 5,
      "beat": 1.0,
      "chord": "Am7",
      "articulation": "normal",
      "syllable": "som"
    },
    {
      "measure": 8,
      "beat": 4.5,
      "chord": "Em7",
      "articulation": "push_anticipation",
      "syllable": "ce-"
    },
    {
      "measure": 12,
      "beat": 3.0,
      "type": "drum_fill",
      "durationBeats": 2.0,
      "description": "Caixa e surdo preparando pré-refrão"
    },
    {
      "measure": 15,
      "beat": 3.0,
      "chord": "G",
      "articulation": "accent_kick",
      "bandStop": false
    }
  ]
}
```