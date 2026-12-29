# Fatia (a) da ADR-0072 — segunda via ONNX passa: Masterx int8 + timestamps exportados (2026-12-26)

**Resposta à** [primeira tentativa](2026-12-26-cohere-nano-onnx-fatia-a.md), que
reprovou a conversão `whisperian` (encoder 4-bit) por um loop de ~46 palavras em
*Depois da Guerra*. Aqui a segunda via ONNX não oficial passou a paridade de
texto e de timestamps, ainda em CPU, na branch `opencode/adocao-cohere-asr`.

## O que foi feito

1. **Texto:** usei a conversão `Masterx/cohere-transcribe-2.0-nano-ONNX`
   (Apache-2.0; encoder **int8** por tensor ~498 MB e decoder **int8** por canal
   ~143 MB; fp16 do encoder ~735 MB como alternativa) — o mesmo decoder que a
   conversão anterior usava. Runtime ONNX Runtime 1.32, CPU, 4 threads.
2. **Timestamps:** o export do Masterx não traz a cabeça de alinhamento. Exportei
   do modelo oficial `CohereLabs/cohere-transcribe-2.0-nano` (rev. `d99838e2`,
   Apache-2.0) o **encoder com as duas camadas que a cabeça lê** (camadas 8 e 18
   no Nano — `hidden_states[9]` e `[19]`) e a **cabeça de alinhamento** (53,8 MB
   fp32) num grafo ONNX separado, com o mesmo frontend e o mesmo `WordAligner`
   da conversão anterior (10 ms de refinamento, labels CTC de 80 ms). Verifiquei
   o patch de `MaskedGroupNorm` contra o `torch.masked` original: diferença
   máxima 0,0 em fp32.
3. **Medição:** mesmos 5 WAVs, mesma verdade, `language=pt`, `mode=verbatim`,
   `--threads 4`; o texto foi decodificado com o tokenizer oficial e os
   timestamps comparados com a **referência do próprio PyTorch**
   (`generate(return_alignment_logits=True)` + `processor.align_word_timestamps`,
   0 palavras não alinhadas e 0 erros nas 5 faixas). Artefatos e scripts seguem
   fora do repo, em `~/.cache/asr-exp/nano-ts-onnx/` e `~/.cache/asr-exp/scripts/`.

**Tamanho do conjunto escolhido (int8):** encoder 498,2 MB + decoder 143,2 MB
+ cabeça de alinhamento 53,8 MB = **695,3 MB** em disco (contra 912 MB do Nano
bf16 e 4,29 GB do 2B). Hashes sha256 dos artefatos gerados/baixados:
`encoder_model_int8.onnx` `c0fb56ea…` + `_data` `058aae3e…` (496.539.648 B);
`decoder_model_merged_int8.onnx` `82203c04…` + `_data` `55036fc2…` (142.659.584 B);
`alignment_head.onnx` `2bea280a…` (53.836.550 B). O `frontend.f32` usado no
recorte Python é da conversão `whisperian` (só para o teste; o frontend será
implementado em Rust no motor e não vai no repositório como peso).

## Resultado — texto (cobertura · precisão · WER)

| Faixa | PyTorch Nano (bf16 MPS) | ONNX **int8** + timestamps | ONNX **fp16** + timestamps |
|---|---|---|---|
| A Ele | 0,929 · 0,814 · 0,248 | 0,922 · 0,812 · 0,255 | 0,929 · 0,814 · 0,248 |
| Continuar | 0,943 · 0,959 · 0,063 | 0,943 · 0,959 · 0,063 | 0,943 · 0,959 · 0,063 |
| Depois da Guerra | 0,827 · 0,897 · 0,190 | 0,827 · 0,908 · 0,184 | 0,827 · 0,897 · 0,190 |
| Eu Sou | 0,947 · 0,700 · 0,433 | 0,940 · 0,691 · 0,447 | 0,940 · 0,695 · 0,440 |
| Tua Mão | 0,920 · 0,925 · 0,080 | 0,920 · 0,925 · 0,080 | 0,920 · 0,925 · 0,080 |
| **Média (n=5)** | **0,913 · 0,859 · 0,203** | **0,910 · 0,859 · 0,206** | **0,912 · 0,858 · 0,204** |

- **Sem loop:** *Depois da Guerra* saiu com 163 palavras (int8) e 165 (fp16),
  contra 165 do PyTorch Nano — a cauda de 211 palavras da conversão 4-bit
  desapareceu.
- As médias ficam a 0,001–0,003 do PyTorch Nano; fp16 reproduz os números do
  PyTorch em 4 de 5 faixas (a diferença de *Eu Sou* é uma palavra) e é a
  referência de qualidade mais fiel. O int8 é o candidato por custo (CPU e
  memória), com perda desprezível no texto.

## Resultado — timestamps por palavra

Saída bem formada em todas as faixas: 160 / 171 / 163 / 204 / 161 palavras no
int8 (161 / 171 / 165 / 203 / 161 no fp16), `start`/`end` não nulos, ordem
monotônica, `end >= start`, nenhum aviso do alinhador. Comparação com a
referência PyTorch por palavra casada (LCS de palavras normalizadas):

| Faixa | Casadas (int8 / fp16) | \|Δ início\| med/p90/máx (int8) | \|Δ início\| máx (fp16) |
|---|---|---|---|
| A Ele | 159 / 159 | 0,000 / 0,000 / 0,120 s | 0,030 s |
| Continuar | 171 / 171 | 0,000 / 0,000 / 1,470 s | 0,010 s |
| Depois da Guerra | 157 / 165 | 0,000 / 0,000 / 0,310 s | 0,310 s |
| Eu Sou | 202 / 202 | 0,000 / 0,000 / 9,050 s | 0,010 s |
| Tua Mão | 161 / 161 | 0,000 / 0,000 / 0,090 s | 0,010 s |
| **Global** | **850 / 858** | **med 0,000 · p90 0,000 · máx 9,050 s** | **med 0,000 · p90 0,000 · máx 0,310 s** |

O p90 de 0,000 s nas duas vias e os máximos pequenos do fp16 mostram que o
grafo exportado (encoder + cabeça) reproduz o alinhamento do PyTorch; o int8
tem um punhado de palavras com desvio grande (um máximo de 9 s em *Eu Sou* e de
23 s no fim em *A Ele*), provavelmente em refrões repetidos/bordas — fica como
item a conferir no gabarito. **Isto é paridade com o PyTorch, não acerto contra
verdade anotada à mão:** o aceite (a) da F0 do E-008 (timestamps em voz cantada
real com erro mediano/p90 contra gabarito) continua aberto.

## Custo medido (Python + ONNX Runtime CPU, 4 threads, por faixa)

| | Tempo interno (s/faixa) | Pico RSS | Observação |
|---|---|---|---|
| Masterx int8 sem timestamps | 3,38–4,22 | 1,28–1,52 GB | processo inclui carga das sessões |
| **int8 + timestamps** | 3,44–5,79 (média ~4,5) | 1,51–1,75 GB | **candidato** — 695 MB em disco |
| fp16 + timestamps | 5,94–7,05 | 2,36–2,57 GB | mais lento/pesado em CPU; maior fidelidade |
| PyTorch bf16 (MPS) | 1,12 (só texto, outra GPU) | — | referência de qualidade |

Nada disso é `ort` Rust ainda: é a validação de modelo/formato em Python, com o
frontend log-mel em PyTorch. A próxima fatia é o runtime nativo no `mir_engine`
(`ort`) com frontend/tokenizer/decoder/alinhamento em Rust e a comparação de
tempo/memória contra estes números.

## Veredito da fatia (a)

**Gate de paridade fechado na via Masterx int8 e fp16**, com o encoder próprio
para timestamps: texto a uma palavra do PyTorch, sem loop, timestamps alinhados
ao PyTorch (p90 0,000 s) e custo modesto (695 MB int8). **Escolha proposta para
a fatia (b):** **int8** como padrão (menor memória/tempo; perda de texto
desprezível) e **fp16 do encoder** como opção de qualidade se o teste em
aparelho mostrar folga; decoder int8 e cabeça fp32.

**Segue aberto:** acurácia de timestamp contra gabarito anotado (E-008), gate
vocal/instrumental, paridade/desempenho no `ort` Rust em macOS/Windows/Linux e
Android/iOS, memória simultânea com o separador e testes na amostra maior/ao
vivo. Nada de app/`MANIFEST`/main foi alterado nesta fatia.

## Limites

- n=5, só estúdio/mix, uma execução por faixa; conversão Masterx é comunitária
  (não oficial da Cohere) e fixada na revisão `631c0c4e`; o encoder com
  timestamps é export próprio validado contra o PyTorch, ainda sem revisão de
  terceiros; a comparação de timestamps é contra o PyTorch (não verdade anotada).
- A referência PyTorch usou o chunking automático do processor; o runner ONNX
  usa o mesmo chunking da conversão `whisperian` (35 s, busca de silêncio) — as
  diferenças de 1 palavra em três faixas vêm daí/da quantização, não de um
  teste controlado de igualdade de tokens.

## Fatia (b) — runtime Rust (`ort`) com texto e timestamps (2026-12-26)

**O que entrou na branch** (`crates/mir_engine/src/cohere.rs` + `pub mod cohere`
em `lib.rs`): runtime nativo do Cohere Nano em Rust, sem Python:
- frontend log-mel em Rust (Hann simétrica de 400, filtros mel Slaney 128×257
  por fórmula, pré-ênfase 0,97, guarda de log 2⁻²⁴, normalização por faixa;
  **sem o dither determinístico de 1e-5**);
- chunking de 35 s com corte no ponto de menor energia dos últimos 5 s;
- encoder/decoder **com timestamps** ONNX int8 via `ort` (CPU, 4 threads, sem
  arena/memory pattern): encoder com `timestamp_hidden`/`boundary_hidden`,
  decoder guloso com cache KV, prompt `pt/en/es` verbatim, decodificação
  BPE+byte-fallback do `tokenizer.json` e **cabeça de alinhamento** separada;
- alinhador por palavra próprio: `AlinhadorBpe` lê `alignment_tokenizer/tokenizer.json`
  (vocabulário + merges, semântica SentencePiece) e o `WordAligner` foi portado
  (`label_spans` CTC + DP `_place_word_boundaries`); `unicode-normalization` + 
  `unicode-general-category` (Apache-2.0/MIT) fazem NFKC/categorias. A crate
  `tokenizers` foi testada e **rejeitada** pelo `cargo deny` (trazia
  `xxhash-rust` BSL-1.0, fora do `allow`); o `cargo deny check licenses` com as
  duas crates novas passa. `casefold` é aproximado por minúsculas + ß/ς
  (cobre pt/en/es do app);
- API `CohereNano::carregar(dir)` + `transcrever(&Audio, Idioma)` →
  `TranscricaoCohere { texto, palavras: Vec<PalavraAsr>, avisos }`;
  `transcrever_texto` ficou como atalho textual.
- 3 testes unitários (janela/filtros, blocos de 35 s, decodificador BPE/byte)
  verdes, `cargo clippy` sem achados; teste manual de inferência fica
  `#[ignore]` e exige pesos/áudio fora do repo por variável de ambiente.

**Prova nas 5 faixas** (build `--release`, pesos `nano-ts-onnx` em cache fora do
repo, mesma verdade e métrica; tempo por faixa medido dentro do teste, com o
modelo já carregado):

| Faixa | Cobertura · precisão · WER | Palavras | Tempo |
|---|---|---|---|
| A Ele | 0,936 · 0,815 · 0,241 | 162 | 4,99 s |
| Continuar | 0,943 · 0,959 · 0,063 | 171 | 4,08 s |
| Depois da Guerra | 0,832 · 0,903 · 0,184 | 165 | 4,08 s |
| Eu Sou | 0,940 · 0,691 · 0,447 | 204 | 4,94 s |
| Tua Mão | 0,920 · 0,925 · 0,080 | 161 | 3,87 s |
| **Média** | **0,914 · 0,859 · 0,203** | | ~4,4 s |

Comparado ao PyTorch Nano (0,913 · 0,859 · 0,203) e ao runner Python ONNX
Masterx int8 (0,910 · 0,859 · 0,206): 3 das 5 faixas idênticas ao Python,
*A Ele* ganhou 2 palavras (`aquele que`) e *Depois da Guerra* trocou 1 palavra
(`veio` → `vê mais um`); **nenhum loop**. O texto já nasce com a média do
PyTorch Nano.

**Timestamps** (todas as palavras com `start`/`end` monotônicos, `end >= start`,
sem avisos; contagem de palavras = contagem do texto em todas as faixas):
- contra o PyTorch (`processor.align_word_timestamps`, 855/863 palavras
  casadas por LCS): **mediana 0,000 s · p90 0,000 s** em início e fim; máximos
  isolados de 9,05 s (início em *Eu Sou*) e 23,11 s (fim em *A Ele*), prováveis
  trocas de fronteira em refrões repetidos;
- contra o runner Python ONNX int8 (858/863 casadas): mediana 0,000 s, p90
  0,000 s, máximos 1,45 s (início) e 1,26 s (fim).
- **Custo:** processo de teste em release com as 5 faixas: 22,1 s no total e
  **pico de RSS 2,06 GB** (inclui carga das sessões e dos tokenizadores);
  tempos por faixa acima (3,8–5,1 s). Peso em disco ~695 MB (int8) + 51 MB da
  cabeça de alinhamento; Whisper turbo (CPU) era 574 MB / 7,6 s-por-faixa /
  0,95 GB de RSS, mas com números piores.

**FFI (feito depois que a `e016/fase-5-acabamento` liberou os paths):**
`crates/kentron_ffi/src/bridge.rs` expõe `cohere_nano_pronto`,
`cohere_nano_faltando` e `transcrever_cohere(raiz, audio, idioma)` →
`TranscricaoCohere { texto, palavras: Vec<PalavraTempo>, avisos }`, lendo de
`<raiz>/cohere/nano` (sete arquivos obrigatórios; erro lista o que falta);
bindings FRB regenerados e `apps/kentron_app/lib/src/stage/transcricao_cohere.dart`
embrulha `transcreverComCohere` (pt/en/es). Dois testes novos na ponte (idioma
fora de pt/en/es; pasta vazia + áudio inexistente), 331 testes da ponte verdes
e clippy/fmt limpos.

**Hospedagem, download e UI (2026-12-26, decisão do dono):** os artefatos
derivados próprios foram publicados em
`https://huggingface.co/jefersonlop3s/kentron-cohere-transcribe-2.0-nano-onnx`
(revisão `1a81453dff35b4caac3d609d4dfaccada5b70dd9`, pública, Apache-2.0, 17
arquivos = 699 MB, com `provenance.json`, `SHA256SUMS`, `LICENSE`,
`NOTICE` e README; encoder+alignment exportados por nós e decoder int8 do
Masterx). O `models/MANIFEST.toml` ganhou as **7 entradas** do conjunto
(698.711.101 bytes no total), com URL na revisão pinada, sha256 e tamanho.

- **Ponte:** `arquivos_cohere_nano` (catálogo com estado conferido por sha256),
  `instalar_arquivo_cohere_nano` (confere o hash e promove) e
  `remover_modelo_cohere_nano` (só dentro de `<raiz>/cohere/nano`, apaga
  parciais `.part`); `idioma_cohere` aceita `pt`/`en`/`es`/`auto` (token 21,
  `<|unklang|>` do config oficial; sanidade em *A Ele* manteve o texto em
  português). Dois testes novos no bridge: catálogo/URLs pinadas/remoção sem
  sair da pasta e recusa de nome desconhecido/hash errado.
- **Downloader Dart (`stage/modelo_do_cohere.dart`):** um arquivo por vez com
  `Range`, recomeço quando a origem ignora o `Range` (200), instalação de
  `.part` já completo sem rebaixar, falha alta preservando o parcial e descarte
  **só** quando o instalador recusa sha256; 6 testes herméticos contra
  `HttpServer` local (sem FFI, em diretório temporário).
- **Tela (`stage/audio_import_page.dart`):** seção do Cohere no desktop (baixar
  com progresso em MB, remover com confirmação, erro com detalhe); quando os 7
  arquivos estão instalados o Cohere é o transcritor e o Whisper fica como
  reserva (o seletor do Whisper deixa de dizer "em uso" e a dica explica a
  reserva); aviso de alinhamento no ARB (`modeloCohereAvisoAlinhamento`);
  textos novos em pt/en/es. 4 testes novos de tela (download/uso sem
  `whisper-cli`, prioridade + aviso, remoção, falha).
- **Validação:** `cargo test -p mir_engine -p kentron_ffi --lib` = **633
  passados, 4 ignorados**; clippy sem achados; `flutter analyze` limpo; testes
  Flutter afetados **212 passados, 6 pulados** (golden de retrato sem
  plataforma); `medicoes/ux` verde e foto
  `importar-audio-mac-3-modelo` (1440×900) sem estouro/contraste abaixo de
  4,5.

**Ainda fora:** mobile/Android/iOS (memória/tempo), prova do gate
vocal/instrumental com o Cohere em material real, **acurácia de timestamp
contra gabarito anotado**, dither determinístico, 2B opcional desktop e o
fechamento dos portões do épico. Whisper segue como reserva; nada integrado à
`main`.

## Dither determinístico, timestamp em gabarito, gate real e mobile (2026-12-26)

**Dither determinístico (paridade de frontend):** o frontend Rust passou a
reproduzir o `features()` do bundle de referência: MT19937 do PyTorch com
semente = quantidade de amostras do bloco, `uniform_real<float>` de 24 bits e
Box-Muller em blocos de 16 (`normal_fill<float>`, especialização escalar do
macOS arm64), amplitude `1e-5`, somado antes da pré-ênfase. Um teste unitário
fixa a saída de `torch.randn(32, generator=manual_seed(32))` (21 primeiros
valores, tolerância 1e-6). Nas 5 faixas de estúdio a transcrição continua no
mesmo patamar: **cobertura 0,912 · precisão 0,857 · WER 0,205** (A Ele
0,936/0,815/0,241 · Continuar 0,937/0,942/0,080 · Depois da Guerra
0,827/0,908/0,184 · Eu Sou 0,940/0,695/0,440 · Tua Mão 0,920/0,925/0,080;
4,07–5,37 s/faixa). Contra o PyTorch, 851 palavras casadas: início mediana
0 ms, p90 0,01 ms (cauda de trocas de fronteira em refrão, máx. 9,05 s);
fim mediana 0 ms, p90 0,01 ms. A tabela pré-dither (0,914 · 0,859 · 0,203)
fica registrada como medida daquela fatia; a diferença é ruído de 1–2
palavras na cauda, não regressão de qualidade.

**Timestamp contra gabarito anotado (`scripts/medir-timestamp-cohere.py`):**
palavras isoladas sintetizadas por `say` + `ffmpeg` com 1000 ms de lead e 600
ms de gap, verdade de início/fim conferida por energia independente (o mesmo
instrumento do `medir-timestamp-asr.py`), transcritas pelo binário real
`transcrever_cohere` com pesos int8 e `auto`. Em 3 línguas × 2 vozes × 12
palavras = 72 sintéticas, **60 casaram por texto normalizado** (12 erros de
reconhecimento em palavra isolada, não de tempo): erro de **início mediana
29,1 ms · p90 45,9 ms · máx 77,8 ms · viés −29,1 ms · 60/60 ≤100 ms**; fim
mediana 47,1 ms · p90 108,4 ms · máx 174,9 ms. Por língua, mediana do início:
pt 34–38 ms, en 27–28 ms, es 16–24 ms. Prova negativa: deslocar a verdade em
+500 ms leva a mediana de erro a 534,4 ms (p90 546,9), como esperado.
**Limite:** fala sintética isolada, não voz cantada nem mix — é um gabarito
anotado de precisão de palavra, não de performance musical.

**Gate vocal/instrumental em material real (`medicoes/gate_cohere_real_test.dart`):**
stems do HTDemucs do acervo local, 2 faixas (Essência da Adoração e Tudo é
Teu), passando pela função de produção `vocalPresente`:

| Faixa | full mix (voz) | instrumental real (sem stem de voz) |
|---|---|---|
| Essência da Adoração | presente=true, fração **0,5812** | presente=false, fração **0,0000** |
| Tudo é Teu | presente=true, fração **0,6615** | presente=false, fração **0,0000** |

O instrumental foi construído somando os stems reais sem voz (drums+bass+
other+guitar+piano), recortado em 45 s e **passado pelo separador do app**
(`separar_lote` com `htdemucs_6s.onnx`) para obter o `vocals.wav` de vazamento;
o mixdown é a soma dos 6 stems separados. O Cohere Nano, chamado direto nesses
dois WAVs instrumentais, devolveu texto vazio e 0 palavras (sem alucinação
neste par), e o gate de produção bloqueia antes mesmo da chamada (teste de tela
`gate instrumental impede o Cohere de transcrever`). Limites: 2 faixas, 45 s,
instrumental derivado de stems reais do mesmo separador, sem ouvir.

**Mobile (emulador Android, simulador iOS e Android físico, build debug):** a
tela passou a oferecer o Cohere também no aparelho (o Whisper segue só
desktop); o `integration_test/cohere_mobile_test.dart` carrega os 7 arquivos de
`<documentos>/.kentron/cohere/nano` e transcreve o trecho de 14 s de *A Ele*
(46–60 s):

| Alvo | Tempo | Saída | Memória |
|---|---|---|---|
| emulador Android `kentron` (arm64, API 36) | **2,384 s** | 16 palavras, texto igual ao desktop | pico VmHWM **1.019.240 kB (~1,0 GB)**; VmRSS final 376.344 kB |
| **Motorola edge 50 neo físico** (Android 16, API 36, arm64) | **6,679 s** | 16 palavras, texto igual ao desktop | pico VmHWM **1.123.040 kB (~1,07 GiB)**; VmRSS final **472.732 kB (~462 MiB)** |
| simulador iPhone 18 Pro (iOS 27.2) | **4,72 s** (1ª execução; 12,5 s sob amostragem `ps`) | 16 palavras, texto igual ao desktop | pico RSS do processo ~**548.736 kB (~536 MB)** |

O tempo e a memória são do runtime real `ort` com os pesos int8; o Android lê
`/proc/self/status` (VmHWM/VmRSS) dentro do teste; o iOS foi amostrado no host
(`Runner.app/Runner`). No físico, o APK debug foi instalado com
`--no-uninstall`, os pesos foram copiados por `adb push` + `run-as`, e depois a
prova removeu `cohere`/`cohere-teste.wav`, reinstalou o APK regular
(`firstInstallTime` 2026-12-22 23:23:44 preservado) e deixou o app na Biblioteca.
Limites: um trecho de 14 s, build debug, sem exercitar o download de 699 MB no
aparelho; a transcrição pela tela no aparelho é coberta pelos testes de widget
da mesma lógica, não pelo integration test.

## Cohere 2.0 (2B) — opção desktop (2026-12-26)

**Artefato publicado:** `https://huggingface.co/jefersonlop3s/kentron-cohere-transcribe-2.0-onnx`
(revisão `983209444f55a4858eb7e6fd99b48a92219ba639`, Apache-2.0, 7 arquivos de
runtime = **3.000.031.330 bytes**). O encoder int8 e o decoder int8 vêm da
conversão Apache-2.0 `Masterx/cohere-transcribe-2.0-ONNX` (rev.
`4d89833a0f0bfa171c4157319b4121f9a092d3e8`); no encoder foram acrescentadas
**duas saídas `Identity`** sobre tensores intermediários já existentes
(`timestamp_hidden` = saída da camada 8, `boundary_hidden` = saída da camada
24), sem mudar pesos; a cabeça de alinhamento foi exportada por nós do modelo
oficial `CohereLabs/cohere-transcribe-2.0` (rev.
`e7a14c47621a0b2f905fe22e42f601ac0e218201`) em fp32. Tokenizadores, configs e
prompt são os oficiais (idênticos aos do Nano). O `models/MANIFEST.toml` tem as
7 entradas da variante; no app o 2B é baixado/removido só no desktop e, quando
instalado, tem prioridade sobre o Nano e o Whisper (o Nano continua padrão
sem ele).

**Medição nas 5 faixas de estúdio (runtime Rust/`ort`, pesos int8, `idioma=auto`):**

| Faixa | Cobertura · precisão · WER | Palavras | Tempo (motor) | Pico RSS |
|---|---|---|---|---|
| A Ele | 0,950 · 0,817 · 0,241 | 164 | 15,77 s | 4,05 GB |
| Continuar | 0,994 · 1,000 · 0,006 | 173 | 14,41 s | 4,07 GB |
| Depois da Guerra | 0,855 · 0,950 · 0,145 | 161 | 17,73 s | 3,89 GB |
| Eu Sou | 0,953 · 0,698 · 0,447 | 205 | 29,96 s | 3,86 GB |
| Tua Mão | 0,994 · 0,994 · 0,006 | 162 | 48,06 s | 3,82 GB |
| **Média** | **0,949 · 0,892 · WER 0,169** | | ~25 s (sob carga) | ~3,9–4,1 GB |

Comparado ao Nano no mesmo runtime (0,912 · 0,857 · WER 0,205; 4,1–5,4 s/faixa;
pico RSS 2,06 GB), o 2B melhora WER/cobertura (~3,6 pp de WER) ao custo de
~4 GB de RSS e ~3× o tempo/faixa; a referência PyTorch MPS do experimento
anterior era 0,947 · 0,888 · WER 0,172, então o ONNX int8 está no mesmo
patamar. Os tempos de Eu Sou/Tua Mão foram medidos enquanto o upload de 3 GB
rodava em paralelo (carga de CPU/IO), não são um baseline limpo; memória e
ordem de grandeza valem, o ranking de tempo por faixa não. Um trecho de 14 s
transcreveu em 4,28 s de motor (12,76 s de parede incluindo ~8,5 s de carga).

**Limites:** 5 faixas de um gênero, `auto`, um Mac arm64 16 GB; o 2B não foi
rodado no mobile (é opção desktop) nem teve timestamps contra o gabarito
sintético desta rodada (o teste de 14 s confirmou 16 palavras com tempos
plausíveis; a cabeça exportada é a oficial); a medida de tempo por faixa sob
carga precisa ser repetida limpa antes de virar promessa de desempenho.

### Música longa do acervo do aparelho: física × emulador e pressão de memória (2026-12-26)

**Pedido:** testar o Cohere com outra música do acervo em
`/storage/emulated/0/Music/Kentron/MP3` do Motorola físico e analisar a pressão
de memória; responder se o físico gasta menos RAM.

**Material:** `Nada Mais - David Quinlan-(131k).mp3` (15.288.178 bytes,
456,25 s = 7 min 36 s), convertido para WAV 16 kHz mono (o mesmo formato do
teste de 14 s) e copiado para o aparelho; a transcrição foi feita no Motorola
edge 50 neo físico (Android 16/API 36, arm64, 8 GB) e no emulador Android
`kentron` (arm64/API 36, ~2,5 GB de RAM) com o mesmo teste e o mesmo WAV.

| Alvo | Tempo (motor) | Palavras / texto | VmHWM pico | VmRSS final | PSS pico | RAM total | MemAvailable mín. durante | SwapFree |
|---|---|---|---|---|---|---|---|---|
| **Motorola edge 50 neo físico** | **47,57 s** | 380 / idêntico | **1.393.588 kB (~1,33 GiB)** | 479.324 kB | **1.195.749 kB (~1,14 GiB)** | 7,60 GB | **2.204.816 kB (~2,10 GiB)** | estável (2,45–2,76 GB livres) |
| emulador `kentron` | 44,33 s | 380 / idêntico | 1.291.708 kB (~1,23 GiB) | 332.156 kB | 1.053.827 kB (~1,00 GiB) | 2,53 GB | **584.332 kB (~571 MiB)** | caiu (~600–800 MB usados) |

**Resposta:** não — o Cohere **não gasta menos RAM no aparelho físico**; o
pico por processo é ~100 MB *maior* no físico (VmHWM +101.880 kB; PSS +141.922
kB), provavelmente por bibliotecas/allocator do Android real. O que o físico
tem de melhor é **pressão de sistema**: sobrava ~2,1 GiB de MemAvailable e o
swap não cresceu, enquanto no emulador (~2,5 GB de RAM) a disponibilidade caiu
a 571 MiB e o swap foi consumido; em nenhum dos dois houve LMK/oom (o processo
do teste foi encerrado pelo próprio runner). O texto saiu idêntico ao do
emulador nas 380 palavras.

**Efeito da duração:** contra o trecho de 14 s do mesmo aparelho (VmHWM
1.123.040 kB / ~1,07 GiB; emulador 1.019.240 kB), a faixa de 7,6 min subiu o
pico para 1.393.588 kB / 1.291.708 kB (~+270 MB nos dois), coerente com o
número maior de chunks/allocations do ORT; o RSS do processo permaneceu
~1,16 GB depois da transcrição até o processo terminar (o allocator retém
memória no processo), então o pico de uma chamada longa é o número a guardar.
O teste no físico foi limpo (dados removidos, APK regular reinstalado com
`firstInstallTime` preservado, app na Biblioteca); o emulador foi desligado.

## Validação do dono (2026-12-28)

O dono confirmou que já fez e que "funcionou muito bem" o download de 699 MB
pelo botão no aparelho, o timestamp em voz cantada e o gate vocal/instrumental
em repertório maior. Registro qualitativo de uso real, sem números novos de
tempo/erro anexados a esta nota; o gabarito anotado e os portões F0–F3 do E-008
seguem abertos.
