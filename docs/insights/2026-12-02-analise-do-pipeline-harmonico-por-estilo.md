# Análise do pipeline harmônico por estilo (proposta externa) — o que adotar, o que recusar e por quê

**Data:** 2026-12-02
**Origem:** proposta recebida pelo dono (pipeline MP3 → stems → MIDI → acordes por **preset de estilo** + relatório de incertezas) para resolver a precisão da cifra
**Natureza:** análise técnica — **não** é decisão de arquitetura nem autorização de execução

---

## 1. O que a proposta acerta

1. **A pergunta certa:** hoje o erro não está na tela, está na decisão harmônica. O texto separa
   evidência (chroma, baixo, MIDI) de prior (tom, estilo) e propõe medir o efeito de cada um —
   é exatamente o que faltava no nosso motor, que escolhe por argmax por trecho.
2. **Sincronizar no pulso antes de decidir** (chroma por batida) — o mesmo princípio que acabamos de
   aplicar na cifra (`acordes_na_grade`): a decisão é por batida, não por quadro.
3. **Suavização por Viterbi com `self_loop`** e **posteriores (forward-backward)** — dá a
   **margem** por batida, que é o que permite dizer "aqui é incerto" em vez de publicar um acorde
   com a mesma cara de um certo.
4. **O baixo como desambiguador de raiz** (C6 × Am7, inversões) — o motor já extrai o baixo; é uma
   evidência pronta que o detector de acordes não usa.
5. **Relatório de incertezas com códigos (R01–R11)** — é a diferença entre "a cifra está errada" e
   "a cifra sabe onde está errada". A pontuação proposta (margem, entropia, concordância,
   áudio×MIDI) é razoável **desde que** a concordância não seja inventada quando não há ensemble.
6. **Validação com `mir_eval` + anotação manual** — o único caminho honesto; o texto reconhece que
   não há base pública para samba/MPB/forró/sertanejo/celta/folclórica.

## 2. O que a proposta não entrega (ou entrega com risco)

| ponto | problema |
|---|---|
| **Python/librosa/Demucs como produto** | o projeto é Rust + Flutter, sem Python no runtime (ADR-0016, sem `ffmpeg`). A proposta serve como **bancada de calibração**, não como caminho do app. Adotá-la como dependência seria reabrir a arquitetura. |
| **22 presets com números não treinados** | `off_key`, `self_loop`, `bass_w` são heurísticas (o texto admite). Multiplicar por 22 estilos **multiplica superfície não validada** — o mesmo erro que já pagamos com o "chute com aparência de melhoria". |
| **"functional" não é funcional** | o `prior_vector` só restringe o **conjunto** de acordes (dominantes secundárias permitidas); a matriz de transição só tem `self_loop`. Não há ii–V–I, nem custo de troca — o nome promete o que o código não faz. |
| **detecção de tom por escala** | somar energia da escala + peso na tônica/quinta confunde relativas (C×Am) e não usa o **ciclo de 5ª** que o dono pediu. O K-S sobre 24 perfis do nosso motor é comparável; o ganho prometido não está demonstrado. |
| **MIDI como cruzamento** | exige transcrição (Basic Pitch) — fora da nossa stack. O cruzamento útil, com o que temos, é **áudio × stems** (chroma do mix × soma dos stems harmônicos). |
| **"concordância entre métodos"** | sem ensemble real, `agree = 1` — o texto avisa, mas a pontuação fica **otimista por construção**; precisa de um fator de confiança declarado menor. |
| **erros de API/robustez** | `librosa.sequence.viterbi_discrete` não existe (é `librosa.sequence.viterbi`); `np.exp(10*obs)` estoura em obs alto sem normalizar; `posteriors` divide por zero em coluna nula; `detect_mode` ignora modo relativo com a mesma escala. |
| **custo** | beat-sync + Viterbi + posteriores em Rust é viável; **ensemble de 3–4 detectores** não é entrega de uma fase. |

## 3. O que já temos e o que falta (mapa)

| peça da proposta | no motor hoje | falta |
|---|---|---|
| chroma | croma por perfil (Krumhansl) e templates | chroma **por batida** normalizado |
| decisão | argmax por trecho | **HMM/Viterbi** com `self_loop` e posteriores |
| raiz | template + melodia | **prior do baixo** (temos `baixo` por trecho) |
| tom | K-S 24 candidatos + margem | ordenar no **ciclo de 5ª** e preferir o maior em empate |
| incerteza | margem global de tom | margem/entropia **por batida** + códigos |
| estilo | — | presets (começar por **3**, não 22) |
| validação | fixtures sintéticas | **conjunto rotulado do dono** + métrica root/majmin |

## 4. Veredito

**Adotar por partes, nesta ordem, com o conjunto de validação antes de qualquer preset:**

1. **Conjunto de validação** (2–3 músicas por estilo prioritário — gospel, samba, pop, rock — 16–32
   compassos anotados em JSON: tempo, acorde por batida). Sem isso, nada abaixo é mensurável.
2. **Chromа por batida + Viterbi + posteriores** no `mir_engine` (Rust), usando a grade do
   `Compasso` (ou a indicada pelo usuário). Métrica antes/depois: **root** e **majmin**.
3. **Prior do baixo** com o que já extraímos.
4. **Relatório de incertezas** com um subconjunto honesto: R01 (prior mudou), R02 (margem), R05
   (baixo contradiz), R09 (terça ambígua) por batida; R07/R08/R10 globais. A tela mostra os
   trechos de confiança baixa — não publica acorde incerto como certo.
5. **Presets**: `genérico`, `popular` (pop/rock/country) e `jazz` — os únicos com base pública
   (Isophonics/Billboard/JAAH). Os brasileiros entram **quando houver anotação nossa**; antes disso,
   são rótulo sem lastro.
6. **Ciclo de 5ª no tom** (pedido do dono): candidatos ordenados no ciclo, empate → maior; validar
   com o mesmo conjunto.

**Recusar por ora:** o pipeline Python como produto; os 22 presets; a pontuação de confiança com
concordância sintética; o "functional" sem transições.

## 5. Consequência para a cifra

A cifra que o dono vê hoje é a **melhor que o motor consegue**: acorde por batida quando a grade é
confiável, mas a **escolha** do acorde ainda é argmax. Esta proposta não muda a tela — muda o
**detector**. Enquanto (1) não existir, qualquer preset é opinião; depois dele, cada mudança é
medida contra a anotação.

**Limite declarado:** nada disso transcreve **intenção de arranjo**. Em gospel, jazz, MPB e
quarteto, mais de uma cifra é defensável para o mesmo trecho — e o relatório deve marcar a
ambiguidade, não resolvê-la.


## 6. A bancada rodou (2026-12-02)

O script foi executado no *Agnus Dei* (`--estilo gospel --sem-demucs`, mix, sem
Demucs/PyTorch): **C maior, 4/4, 136 BPM, confiança global 0,92**, primeiras
barras `F | F G G Am | Am`; com `generic`, os **mesmos acordes** (o prior mudou
0% das batidas). Ou seja: nesta gravação o **prior de estilo não decide** — a
evidência manda. Números do nosso motor para a mesma faixa: C (concorda), 143,9
BPM (≈6% acima) e, com 4/4 forçado, `[Fsus2]Santo, Santo` / `[Fsus2]É o Senhor…`
— mesma vizinhança harmônica.

**Achado que trava a validação:** o `avaliar` espera uma planilha `.xlsx` com
cabeçalho na linha 4 (`Batida*`, `Corrigido*`, `Confian*`), e o `analisar` escreve
**CSV** (`batida1..m`, `confianca_min`). Os dois **não se conversam** — o ciclo de
avaliação exige montar a planilha à mão, que é o que inviabiliza anotar 15 músicas.
O elo certo é gerar a planilha a partir do **nosso** motor (`mir --json` → xlsx)
para a anotação medir o produto. A bancada está em [`tools/bench/`](../../tools/bench/README.md).


## 7. O gabarito do dono mostrou a raiz do erro: arranjo × harmonia (2026-12-02)

No gabarito de *Tudo é Teu* (Numbers, fora do repo), o dono anotou o que o motor
chamou de `Gmaj7`, `Bm7`, `Gsus2` e `Bsus4`:

- `F#` agudo da guitarra sobre G → o motor escreveu **Gmaj7**; a banda toca **G**.
- `B` no baixo com `F#` agudo → **Bm7**; a banda toca **G/B** (correção do dono,
  2026-12-03: a notação é a inversão, não `G` — ver a emenda da ADR-0030).
- melodia `A–G` sobre G → **Gsus2**; é tensão melódica, o acorde é **G**.
- `B–E–F#` → **Bsus4**; em G maior o músico lê **Em9/B**/**Esus2/B**; em Si maior,
  **Bsus4**. O nome depende do tom.

**Três conclusões para o motor:** (1) a raiz vem do **baixo**, não da nota aguda;
(2) terça/sétima/nona que só aparecem no arranjo/melodia são **tensão**, não
qualidade; (3) a **nomenclatura é função da tonalidade** — o tom tem de vir antes.
A decisão está na [ADR-0030](../adr/0030-nomenclatura-de-acorde-por-tonalidade.md)
(proposta). **Limite:** *Em9/B* completo (E G B D F#) e *Bsus4* (B E F#) só
coincidem **na voicing** em que G e D são omitidos; o princípio do dono — o tom
decide a taxonomia — vale de qualquer forma.

## 8. O croma não decide o nome — as quatro vozes de `C9` (2026-12-02)

O dono encerrou com o exemplo que fecha a discussão de arquitetura: `C D E G`,
`G C D E`, `E G C D` e `D E G C` são **o mesmo conjunto de classes de altura** —
o croma é idêntico — e o músico lê `C9`, `C9/G`, `C9/E` e `C9/D`.

**Consequências diretas para o motor:**

1. **Croma não pode escolher o nome.** Qualquer detector que só veja classes de
   altura é obrigado a devolver o mesmo símbolo para as quatro vozes. O baixo
   tem de entrar como **entrada separada** e selecionar a inversão.
2. **O baixo não é a raiz.** Baixo na nona (`C9/D`) não é acorde de D: é C com
   a nona no baixo. Regra: baixo ∈ acorde → inversão; baixo = extensão →
   inversão do acorde estendido; baixo que **gera outro acorde** com o mesmo
   conjunto → a **função no tom** decide.
3. **A convenção precisa ser fixada antes do vocabulário.** Com `9` = nona com
   sétima (jazz), `D9sus4` = D G A C E e `D E G C` teria duas leituras; com
   `9` = nona sem sétima (decisão do dono), `D9sus4` = D E G A e `D E G C` é
   `C9/D`, sem alternativa. **A "ambiguidade" era artefato de régua.**
4. **O modo simplificado não é redução por lista.** `C9` mantém a nona;
   `Gmaj7` cai para `G`. O discriminador é **evidência** (o tom está no baixo?
   sustenta com a tríade?), não o tipo de extensão. E `sus4`, `dim` e `5` não
   se simplificam — reduzir inventaria uma terça que não existe.

**Limite honesto:** o item 4 exige separar **camada harmônica** de **melódica**
(sustentação × pico), o que o croma não faz. Sem essa separação, "extensão
sobrevive por evidência" é heurística — e heurística não medida não entra como
ganho.
