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
