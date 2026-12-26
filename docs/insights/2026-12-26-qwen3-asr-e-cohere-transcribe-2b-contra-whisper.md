# Qwen3-ASR 1.7B, Cohere Transcribe 2.0 (2B e Nano) contra o Whisper em 5 faixas de estúdio (2026-12-26)

**Pedido do dono (2026-12-26):** testar **só** dois modelos — Qwen3-ASR e Cohere
Transcribe, com pesos abaixo de 4–5 B — em branch/worktree separados, sem mexer
no app, no modelo atual nem em `models/MANIFEST.toml`; medir com a mesma régua
do [acerto de transcrição em estúdio](2026-12-22-acerto-de-transcricao-em-estudio.md)
e registrar os números para o dono decidir. **Nenhuma decisão foi tomada aqui.**

**Ampliação (2026-12-26 13:12 UTC):** o dono pediu para baixar e testar também o
**Cohere Transcribe 2.0 Nano (450M)** — ver o
[adendo](#adendo--cohere-transcribe-20-nano-450m-medido-em-2026-12-26-1328-utc) —,
a rodar depois que o Claude Code liberasse os emuladores/simuladores Android/iOS.

## Modelos testados e créditos

| Papel | Modelo | Licença (pesos) | Peso em disco | Runtime usado |
|---|---|---|---|---|
| Candidato | `Qwen/Qwen3-ASR-1.7B-hf` (Alibaba/Qwen) | Apache-2.0 (API HF, rev. `bcd2b5b7`) | 3,89 GB (bf16) | Python 3.12 · torch 2.16.0 (MPS) · transformers 5.27.1 · `AutoModelForMultimodalLM` |
| Candidato | `CohereLabs/cohere-transcribe-2.0` (Cohere Labs) | Apache-2.0 (API HF, rev. `e7a14c47`) | 4,29 GB (bf16) | Python 3.12 · torch 2.16.0 (MPS) · transformers 5.27.1 · `AutoModelForSpeechSeq2Seq` |
| Candidato | `CohereLabs/cohere-transcribe-2.0-nano` (Cohere Labs) | Apache-2.0 (API HF, rev. `d99838e2`) | 912 MB / 870 MiB (bf16) | igual ao 2.0 (mesmo processor e `AutoModelForSpeechSeq2Seq`) |
| Baseline | `whisper-large-v3-turbo-q5_0` (OpenAI/ggerganov) | MIT | 574 MB (q5_0) | `whisper-cli -l pt -np -sns -mc 0` |

- Qwen: `apply_transcription_request(audio, language="Portuguese")`; decode
  `return_format="transcription_only"`.
- Cohere: `apply_transcription_request(audio, language="pt")` (modo `verbatim`,
  o padrão do processor); áudio acima de 35 s é fatiado e reunido pelo
  `audio_chunk_index`; `max_new_tokens=4096` (o `max_length=512` do
  `generation_config` fica sobrescrito).
- Os três candidatos rodaram em **bfloat16 no MPS** de um Mac arm64 (16 GB). Os
  scripts, áudios 16 kHz mono e textos de verdade ficaram fora do repositório,
  em `~/.cache/asr-exp`; nenhuma letra nem peso de terceiro entrou no repo.

## Método

- **Amostra:** as mesmas 5 faixas de estúdio de 2026-12-22 (*A Ele*, *Continuar*,
  *Depois da Guerra*, *Eu Sou*, *Tua Mão*), agora só no **mix** (sem stem), a
  partir dos MP3 de `~/Music/MP3` convertidos com `ffmpeg` para 16 kHz mono
  (duração total 1 450,3 s; ~4,8 min por faixa).
- **Verdade:** letras oficiais relidas em 2026-12-26 em `letras.mus.br` (4
  faixas) e no PDF de `~/Music/Letras` (*Tua Mão*; PDF = site depois de tirar
  título e créditos). Normalização: minúsculas, sem acento, pontuação virando
  espaço. Palavras por faixa: **141 · 174 · 179 · 150 · 162**.
- **Métrica (idêntica à de 2026-12-22):** **cobertura** = LCS / palavras da
  verdade; **precisão** = LCS / palavras da transcrição; **WER** = distância de
  edição / palavras da verdade.
- **Ressalva de comparabilidade:** os arquivos de hash da medição de 2026-12-22
  não sobreviveram; a verdade foi reextraída hoje e os totais diferem um pouco
  dos antigos (140 · 166 · 171 · 143 · ~171). Para não comparar réguas
  diferentes, o **Whisper foi rodado de novo hoje nos mesmos 5 WAVs e contra a
  mesma verdade**, e os números documentados de 2026-12-22 estão citados ao
  lado. Comandos e parâmetros do Whisper são os do app.

## Resultado — transcrição no mix

Cobertura · precisão · WER, por faixa:

| Faixa | Palavras | Whisper (hoje) | Whisper (2026-12-22) | Qwen3-ASR 1.7B | Cohere Transcribe 2.0 |
|---|---|---|---|---|---|
| A Ele | 141 | 0,901 · 0,738 · 0,404 | 0,964 · 0,754 · 0,329 | 0,922 · 0,818 · 0,255 | **0,950 · 0,817 · 0,241** |
| Continuar | 174 | 0,885 · 0,957 · 0,149 | 0,946 · 0,844 · 0,175 | 0,908 · 0,888 · 0,126 | **0,994 · 1,000 · 0,006** |
| Depois da Guerra | 179 | 0,860 · 0,486 · 0,927 | 0,825 · 0,695 · 0,380 | 0,682 · 0,897 · 0,318 | **0,855 · 0,944 · 0,145** |
| Eu Sou | 150 | 0,900 · 0,646 · 0,560 | 0,895 · 0,601 · 0,608 | 0,913 · 0,733 · 0,373 | **0,953 · 0,698 · 0,447** |
| Tua Mão | 162 | 0,938 · 0,962 · 0,068 | 0,877 · 0,968 · 0,123 | 0,969 · 0,981 · 0,031 | **0,981 · 0,981 · 0,019** |
| **Média (n=5)** | | **0,897 · 0,758 · 0,422** | **0,901 · 0,772 · 0,323** | **0,879 · 0,863 · 0,221** | **0,947 · 0,888 · 0,172** |

**Custo por faixa** (inclui só inferência; carga do modelo medida à parte):

| | Carga | Tempo/faixa (min–máx) | Média/faixa | Total 5 faixas | Memória observada | Peso |
|---|---|---|---|---|---|---|
| Whisper turbo (CLI) | (carga incluída em cada chamada) | 6,81–8,74 s | 7,57 s | 37,8 s | pico RSS **0,95 GB** | 0,57 GB |
| Qwen3-ASR 1.7B (MPS) | 5,25 s | 12,74–16,87 s | 14,20 s | 71,0 s | ~7,4–9,6 GB no driver MPS* | 3,89 GB |
| Cohere Transcribe 2.0 (MPS) | 3,84 s | 3,04–3,60 s | 3,24 s | 16,2 s | ~6,2–6,9 GB no driver MPS* | 4,29 GB |

\* `torch.mps.driver_allocated_memory()` logo após cada faixa, subindo ao longo
do processo; RSS do host (inclui overhead Python) ficou em 0,87 GB (Qwen) e
1,36 GB (Cohere). Não é a mesma régua do RSS do `whisper-cli`.

## Leitura

1. **Cohere Transcribe 2.0 ganha dos dois nesta amostra nas três médias** —
   cobre 94,7% (contra 90,1% do baseline Whisper e 87,9% do Qwen), com precisão
   de 88,8% (contra 77,2% e 86,3%) e WER médio de 0,172 (contra 0,323 e 0,221).
   Contra o Whisper documentado, vence em WER nas 5 faixas, em precisão nas 5 e
   em cobertura em 4 de 5 (perde por 1,4 ponto em *A Ele*); contra o Whisper de
   hoje, vence em WER nas 5, precisão nas 5 e cobertura em 4 de 5 (empata
   *Depois da Guerra*).
2. **Qwen3-ASR 1.7B fica no meio:** melhora a precisão do Whisper (86,3% ×
   77,2%) e o WER (0,221 × 0,323), mas **cobre menos** (87,9% × 90,1%). O
   defeito concentra-se em *Depois da Guerra* (cobertura 0,682): errou versos do
   meio e encurtou o fim cantado; também trocou a primeira linha de *A Ele* e
   repetiu o refrão final de *Eu Sou* além da letra.
3. **O Whisper de hoje alucinou no fim de *Depois da Guerra*** (repetiu uma
   frase longa fora da letra e inflou a transcrição para 317 palavras), o que
   sobe o WER fresco para 0,927 nessa faixa; por isso a média de WER fresca
   (0,422) é pior que a documentada (0,323). Mesmo com a média documentada, os
   dois candidatos ficam à frente. O Whisper também devolveu falsos inícios
   ("A CIDADE NO BRASIL", "E aí") que pesaram na precisão.
4. **Erro de repetição é o principal limite de precisão dos dois candidatos:**
   em *Eu Sou* ambos transcreveram o refrão repetido mais vezes do que a letra
   do site (Cohere 205 palavras contra 150 da verdade; Qwen 187), o que puxa a
   precisão para 0,698/0,733 sem necessariamente ser erro de escuta.
5. **Custo prático:** no MPS o Cohere é ~4,4× mais rápido que o Qwen1.7B e ~2,3×
   mais rápido que o Whisper CLI por faixa; mas os dois exigem
   **Python + torch + transformers** (não `whisper.cpp`) e ~4 GB de pesos bf16,
   contra 0,57 GB e 0,95 GB de RAM do Whisper. O Cohere ainda tem cabeça de
   alinhamento e modo verbatim/clean declarados no config; **timestamps por
   palavra não foram medidos aqui**.

## Limites

- n = 5, uma só artista (Oficina G3), só estúdio e só mix; sem stem, sem ouvir
  em teste cego, sem medir timestamps nem quantização/ONNX.
- A verdade de *Eu Sou* e *Continuar* tem menos repetições que a gravação; isso
  afeta precisão e WER dos três modelos, em graus diferentes.
- A verdade foi reextraída em 2026-12-26 e tem contagens de palavras diferentes
  das de 2026-12-22; o Whisper foi re-medido na mesma verdade e áudio, mas as
  duas colunas do Whisper não são idênticas em régua.
- Tempo/memória em um só Mac (arm64, MPS, 16 GB); números de Memória dos dois
  modelos Python não são diretamente comparáveis ao RSS do `whisper-cli`.
- Cohere em 35 s por chunk: o reagrupamento por `audio_chunk_index` não foi
  auditado contra a duração total; a transcrição termina no tamanho do áudio.

## Encaminhamento

- **Sem mudança no app, no modelo atual ou no `MANIFEST`.** Registro de
  números para o dono decidir; nada foi integrado.
- Se o dono quiser outro spike, o candidato indicado pelos números é o
  **Cohere Transcribe 2.0** — próximo passo só faria sentido medindo
  timestamps por palavra, memória/empacotamento fora do Python e um corpus
  maior (incluindo ao vivo), antes de qualquer ADR. O **Qwen3-ASR 1.7B** não
  mostra vantagem sobre o Cohere e ainda perde cobertura para o Whisper
  documentado.
- Scripts e dados brutos desta medição: `~/.cache/asr-exp/scripts/` e
  `~/.cache/asr-exp/results/medicao.json`, fora do repositório.

## Adendo — Cohere Transcribe 2.0 Nano (450M), medido em 2026-12-26 13:28 UTC

**Condição do pedido:** baixado do HF em 2026-12-26 (`CohereLabs/cohere-transcribe-2.0-nano`,
rev. `d99838e2`, `model.safetensors` 912 147 414 B = 912 MB / 870 MiB; licença
Apache-2.0 confirmada na API HF). A inferência nas 5 faixas só começou depois de
o emulador Android (`kentron`) e o simulador iOS ficarem livres por 90 s
(13:27:09–13:28:39 UTC); os aparelhos estavam desligados, e nada neles foi
tocado. Mesmos 5 WAVs, mesma verdade e mesma métrica da tabela principal, em
bfloat16 no MPS, `language=pt`, modo `verbatim`.

| Faixa | Palavras | Whisper (hoje) | Qwen3-ASR 1.7B | Cohere 2.0 (2B) | **Cohere Nano (450M)** |
|---|---|---|---|---|---|
| A Ele | 141 | 0,901 · 0,738 · 0,404 | 0,922 · 0,818 · 0,255 | 0,950 · 0,817 · 0,241 | 0,929 · 0,814 · 0,248 |
| Continuar | 174 | 0,885 · 0,957 · 0,149 | 0,908 · 0,888 · 0,126 | 0,994 · 1,000 · 0,006 | 0,943 · 0,959 · 0,063 |
| Depois da Guerra | 179 | 0,860 · 0,486 · 0,927 | 0,682 · 0,897 · 0,318 | 0,855 · 0,944 · 0,145 | 0,827 · 0,897 · 0,190 |
| Eu Sou | 150 | 0,900 · 0,646 · 0,560 | 0,913 · 0,733 · 0,373 | 0,953 · 0,698 · 0,447 | 0,947 · 0,700 · 0,433 |
| Tua Mão | 162 | 0,938 · 0,962 · 0,068 | 0,969 · 0,981 · 0,031 | 0,981 · 0,981 · 0,019 | 0,920 · 0,925 · 0,080 |
| **Média (n=5)** | | **0,897 · 0,758 · 0,422** | **0,879 · 0,863 · 0,221** | **0,947 · 0,888 · 0,172** | **0,913 · 0,859 · 0,203** |

Custo do Nano (mesma medição em MPS): carga 4,03 s; **0,92–1,66 s por faixa**
(média 1,12 s; total 5,60 s nas 5 faixas, contra 16,2 s do 2B); driver MPS
2,91–3,56 GB (contra 6,2–6,9 GB do 2B); RSS máximo do host 1,36 GB; peso
912 MB bf16 (contra 4,29 GB do 2B — 4,7× menor).

**Leitura:**
- O Nano fica **entre o 2B e o Qwen/Whisper**: média 0,913 de cobertura, 0,859
  de precisão e WER 0,203 — supera o Qwen 1.7B em cobertura e WER (0,879/0,221)
  e o Whisper documentado em todas as médias (0,901/0,772/0,323), mas perde do
  2B nas três (0,947/0,888/0,172).
- Comparado ao 2B, o Nano só empata ou ganha em *Eu Sou* (precisão 0,700 ×
  0,698, WER 0,433 × 0,447 — os dois repetem o refrão além da letra do site);
  perde em *Continuar* (0,943 × 0,994 de cobertura; WER 0,063 × 0,006) e em
  *Tua Mão* (0,920 × 0,981; WER 0,080 × 0,019), onde trocou uma palavra do
  refrão. Em *Depois da Guerra* ficou entre os dois (`0,827` de cobertura,
  WER 0,190) e errou versos do meio, como o 2B.
- **Custo muito menor:** ~2,9× mais rápido que o 2B na média e 4,7× menor em
  disco; para um modelo de 450M, bater o Whisper documentado e chegar perto do
  2B em 4 das 5 faixas torna o Nano **o candidato plausível ao caminho mobile**
  — mas ainda **sem** medição de timestamps, de quantização/ONNX/CoreML nem em
  aparelho.

**Limites do adendo:** n=5, só estúdio e mix, uma execução em MPS; timestamps
por palavra do Nano **não medidos**; memória MPS do PyTorch não é comparável ao
RSS de um runtime nativo; nada medido em Android/iOS nem em CPU.

**Encaminhamento atualizado:**
- **Desktop:** o **2B** continua o melhor texto; o **Nano** é alternativa leve
  se o custo importar.
- **Mobile:** o **Nano** passa a ser o primeiro candidato a testar — antes de
  qualquer ADR, medir timestamp por palavra (cabeça de alinhamento) nas mesmas
  faixas, medir/exportar em formato de produção (ONNX/GGUF/CoreML) e rodar no
  aparelho/emulador. O **2B** segue pesado demais para celular.
- Scripts e resultados fora do repo em `~/.cache/asr-exp/scripts/run_cohere_nano.py`
  e `~/.cache/asr-exp/results/cohere_transcribe_nano/`.
