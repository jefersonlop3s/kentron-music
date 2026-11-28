# Insight — Segunda leva: 4 projetos (dublagem, formato de letra, OMR, visualizador)

**Data:** 2026-11-28 · **Autoria:** sessão de engenharia · **Escopo:** leitura de código e README de 4 repositórios, clonados **rasos** em `/tmp/estudo` — **nada instalado, nada executado** · **Questão:** o que esses projetos ensinam, e o que **não** se pode copiar.

## Evidências (o que cada um é)

**1 · `heyncth/youtube-auto-dub`** — **dublagem automática** de vídeo do YouTube: `URL → download (yt-dlp) → transcrição (Whisper, **com VAD e fallback de temperatura**) → chunking (≤10 s, ≤84 caracteres, **cortando em silêncios**) → tradução → **TTS (Edge TTS ou Qwen3-TTS)** → mixagem com TTS **alinhado ao tempo** → render (FFmpeg)`. Python, MIT.

**2 · `gusper/SongTxt-vscode`** — extensão de VS Code (MIT) que dá **realce de sintaxe a transcrições musicais em texto puro** (`.txt`/`.tab`): **acordes, seções da música e tablatura de guitarra** — e declara seguir **a rubrica de formatação do Ultimate Guitar**. Tem `syntaxes/songtxt.tmLanguage.json`, `snippets/` e **testes de gramática por regex** (`src/test/suite/grammar.test.ts`).

**3 · `thedivergentai/PDF2Muse`** — **PDF de partitura → MusicXML** (e `.mscx` do MuseScore, opcional) usando **OMR de código aberto**. Arquitetura declarada: engine em Python com **backends plugáveis** (`oemer-stock` padrão, `oemer-custom`, **`homr` como extra AGPL**, `legato-experimental`), junção com **music21**, **API sidecar em FastAPI local** (`POST /jobs`, WebSocket de progresso) e **shell desktop em Tauri 2 + React + OSMD**. Os próprios autores dizem: *"early revived project… not yet quality-proven… every generated score should be reviewed"* e **"the next phase is about measurement first"**, com `evaluation/` em **tiers** (fixtures → **OpenScore** → MuseScore.com → full-score ground truth).

**4 · `TheAwaken1/PulseForge`** — **editor de visualizador de áudio** local (roda no navegador via Pinokio): fundo + logo + música → vídeo com camadas **reativas ao áudio** (espectros, partículas, shaders, texto, **letra**, espectrograma) e **export MP4 determinístico** por análise offline. Para nós, o que importa é a parte de letra: importa **`.lrc` com tempo**, aceita **etiquetas por palavra** e **carimbos repetidos na mesma linha**, e tem **"Sync Lyrics to Audio"** que alinha a letra fornecida ao áudio **com Whisper** — implementado em `app/src/utils/lyricsAlignment.ts` (420 linhas) e `lrc.ts`.

## O achado técnico principal: o alinhamento do PulseForge

O comentário do próprio código explica o desenho e o problema — e é **o nosso problema**:

> *"Whisper dá um fluxo de palavras ruidoso com tempos. O usuário dá a letra real, em ordem, mas sem tempos confiáveis. Alinhamos os dois com **alinhamento global de sequência (Needleman-Wunsch com pontas semi-globais) sobre similaridade difusa de palavras**: um erro de transcrição custa **só aquela palavra**; palavras derrubadas, ad-libs, palavras alucinadas e palavras partidas/coladas viram **gaps e casamentos 1:2 / 2:1** em vez de descarrilar tudo; e como é globalmente ótimo, **um casamento errado no início não empurra todas as linhas seguintes** — o modo de falha do **cursor guloso** que usávamos antes."*

E ainda entregam **métricas honestas no resultado**: `matchedLines` (linhas cujas palavras foram majoritariamente encontradas) e `confidence` (fração de **todas** as palavras da letra que apareceram no áudio).

**Por que isto vale para nós, medido hoje mesmo:** o nosso modo de falha dominante é **omissão** (11 palavras derrubadas na *Incondicional*, contra 4 do Musely) e o ADR-0012 resolve alinhamento por **DTW sílaba a sílaba**. O algoritmo deles é **de palavra**, mais leve, e foi desenhado **exatamente** para tolerar o que nos falta. E a nota do "cursor guloso" aponta uma **classe de bug a conferir no nosso**: um casamento errado cedo **descarrila** as linhas seguintes.

## Licenças (o que separa estudo de cópia)

| repositório | licença | consequência |
|---|---|---|
| youtube-auto-dub | **MIT** | estudo |
| SongTxt-vscode | **MIT** | estudo (e formato de intercâmbio) |
| PDF2Muse | **selo MIT no README, mas `sem LICENSE` no repo** ⚠️ | ambíguo → **não copiar**; e `homr` é **extra AGPL** |
| PulseForge | **sem licença** | conteúdo do autor → **só estudo** |

## O que vale aprender (e medir)

| ideia | de quem | o que muda aqui |
|---|---|---|
| **Alinhamento por palavra, NW semi-global, com gaps e 1:2/2:1** | PulseForge | complemento/alternativa ao nosso DTW: ataca **omissão** e advertências de "cursor guloso" |
| **`.lrc` como intercâmbio**, com **carimbos repetidos na mesma linha** e **etiqueta por palavra** | PulseForge | formato que **expressa repetição** — o nosso GAP declarado (`{canta X}`, `(Nx)`) — e leva tempo de linha/palavra para fora |
| **VAD + chunking cortando em silêncios** (≤10 s) | youtube-auto-dub | **nunca testamos VAD**; os nossos laços nascem justamente em trechos instrumentais |
| **Fallback de temperatura explícito** | youtube-auto-dub | confirma o que medimos: é o padrão do `whisper-cli`, e desligá-lo custa |
| **Rubrica do Ultimate Guitar como formato de texto** | SongTxt-vscode | cifra em texto que **o meio já usa**: candidato a importar/exportar |
| **Realce de sintaxe como UX de conferência** | SongTxt-vscode | a "revisão humana" que o desenho exige pode ser **no texto**, não numa tela nova |
| **Testes de gramática por regex** | SongTxt-vscode | mesma disciplina da nossa validação de diretiva ("reprova com linha e motivo") |
| **Backends de OMR plugáveis + cascata** | PDF2Muse | desenho de plug-in que já praticamos noutras fronteiras |
| **Avaliação por tiers com verdade pública (OpenScore)** | PDF2Muse | **corpus de verdade para notação** — área onde quase não temos gabarito |
| **"Medição primeiro" declarado como fase** | PDF2Muse | é a nossa disciplina, escrita por outro autor na cara do repositório |

**Crítica e limites:** leitura de código/README, **sem executar nada**; nenhum deles **transcreve letra** (PulseForge **alinha** letra dada, não transcreve; youtube-auto-dub transcreve **fala**, não canto); e **PDF2Muse/PulseForge não têm licença clara** — estudo, nunca código.

## Encaminhamento

Cinco candidatas a **medição** (nenhuma autoriza implementação): **(a) VAD/corte em silêncios** contra os laços; **(b) alinhamento por palavra (NW)** como complemento ao DTW, medido no modo de falha de omissão; **(c) `.lrc` com repetição e etiqueta por palavra** como intercâmbio; **(d) OpenScore** como gabarito de notação; **(e) rubrica do UG** como formato de importação. Vinculado à [primeira leva](2026-11-28-estudo-5-projetos-de-transcricao.md), ao [PENDING](../PENDING.md) e à [nota técnica](../runbooks/transcricao-de-letra-experimental.md).

