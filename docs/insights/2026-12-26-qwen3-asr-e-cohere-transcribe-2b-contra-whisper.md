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

## Esforço estimado de implantação (análise de 2026-12-26 — não é medição)

**Isto é estimativa de engenharia, não número medido.** Premissas: 1 pessoa
familiarizada com o app, dias úteis, inclui testes e docs do escopo, não inclui
espera por aprovação do dono. O que vem de runtimes ou conversões da comunidade
foi **lido na fonte em 2026-12-26 e não medido aqui**.

**Correção de calibração pelo dono (2026-12-26):** o planejamento antigo
apontava **24 semanas até a V1**; o projeto está com **~6 semanas e próximo da
V1** (~4× mais rápido que o plano). As faixas abaixo foram **recalibradas por
essa velocidade real** e substituem a primeira versão (que dizia 3–5 / 10–15 /
20–40 / 30–50 dias); continuam estimativa, a confirmar em fatias curtas, e o
próprio experimento de adoção foi proposto em cortes de 1–2 dias a 2–3 semanas.

**O que a arquitetura atual dá e o que falta** (conferido em 2026-12-26):

- A transcrição é experimental, **só desktop** (`ehPlataformaDesktop` em
  `transcricao_experimental.dart`), chama o `whisper-cli` externo e baixa o
  `ggml-*.bin` para a pasta de dados (`whisper.rs` + `models/MANIFEST.toml`); o
  app **não embute motor de ASR**.
- O contrato não é só texto: `transcreverComWhisper` devolve `texto` +
  `List<PalavraTempo>` (início/fim) para o alinhamento de letra/cifra — ou seja,
  **timestamp por palavra é obrigatório**, não opcional.
- O `mir_engine` já depende de `ort` 2.0.0-rc.15 (ONNX Runtime), reutilizável
  se a via escolhida for ONNX.
- O app é Flutter para Android, iOS, web e desktop; pesos nunca vão no repo e
  cada modelo adotado exige entrada no `MANIFEST` com licença, fonte, sha256 e
  tamanho. A distribuição controlada pelo app baixa da origem oficial com hash.

**Caminhos possíveis (ordem de grandeza, 1 engenheiro):**

| Caminho | Escopo | Esforço (recalibrado pela velocidade real do projeto) |
|---|---|---|
| **A · Piloto desktop em 1 SO** | binário externo comunitário (ex.: `cohere_transcribe_rs`, llama.cpp) tratado como o `whisper-cli` de hoje; peso de 2B (4,29 GB) ou Nano (912 MB) em disco, parser de texto/timestamps, teste nas 5 faixas | **~1 dia** |
| **B · Desktop experimental multiplataforma** | catálogo + `MANIFEST` + download com sha256/progresso, seletor de modelo, texto/timestamps no `PalavraTempo`, falhas/loop, testes e docs de adoção, validação macOS/Windows/Linux; ainda depende de binário externo (ou Python) | **3–5 dias** |
| **C · Desktop nativo (sem binário externo)** | motor no `mir_engine`/FFI via ONNX/GGUF/llama.cpp, pré-processamento de áudio/mel, tokenizer, chunk de 35 s, laço do decoder, timestamps, download/cache, assinatura/notarização e provas | **1–2 semanas** (5–10 dias úteis) |
| **D · Mobile (Android/iOS)** | **2B não recomendado** (4,29 GB; 6,2–6,9 GB no driver MPS). Com **Nano 450M**: exportação/quantização (ONNX/CoreML/GGUF), integração por SO, e2e em emulador/simulador e aparelho, UI experimental | **2–3 semanas** (10–15 dias úteis) |

Fora desta conta: o servidor próprio da banda (ADR-0071, pós-V1) rodando
Python/transformers ou vLLM — ~1–2 semanas de serviço, decisão separada.

**Por que o custo é dominado por runtime, timestamps e empacotamento, não pelo
modelo:**

- **Runtime:** os pesos Cohere são Apache-2.0, mas o app hoje não tem PyTorch,
  transformers (o model card exige ≥ 5.27 e Python 3.11+) nem runtime de ASR
  nativo; os candidatos Python/Transformers medidos rodaram só via MPS.
- **Ecosistema comunitário já existe, mas é recente (modelo de 2026-12-07) e
  não foi medido por nós:** GGUF no llama.cpp (`ggml-org/cohere-transcribe-2.0-GGUF`
  e `-nano-GGUF`: `mmproj` Q8_0 de 2,10 GB / 383 MB + decoder de ~0,1 GB);
  sherpa-onnx int8 comunitário (~2,15 GB de disco e ~2,5 GB de pico em CPU,
  números do conversor); ONNX int8 de terceiros; CoreML FP16 da FluidInference
  (encoder 3,7 GB + decoder 289 MB + cabeça de alinhamento 81 MB, iOS 17/macOS 14);
  `second-state/cohere_transcribe_rs` (CLI e lib Rust sem Python: MLX em macOS
  Apple Silicon, libtorch CPU em Linux x86_64/aarch64, **sem Windows pronto**).
  Nenhuma dessas conversões tem selo da Cohere: antes de adotar, pinar
  revisão/sha256, conferir a licença declarada (pesos Cohere Apache-2.0) e provar
  paridade com o PyTorch nas 5 faixas e na plataforma alvo.
- **Timestamps:** o app precisa de `PalavraTempo`; o Cohere tem cabeça de
  alinhamento (10 ms/80 ms), mas o model card só avaliou timing em inglês,
  francês e holandês, e **não medimos timestamp nenhum** — nem do 2B nem do
  Nano — em pt-BR cantado.
- **Tamanho e memória:** mesmo o Nano bf16 tem 912 MB (4,8× o Whisper small
  q5_1 de 190 MB); o 2B tem 4,29 GB (22×). O Nano em MPS consumiu 2,91–3,56 GB
  no driver; um runtime nativo quantizado deve ser menor, mas isso **não foi
  medido** em Android, iOS, Windows nem Linux, e o app já disputa memória com o
  separador (pico de 2,7–4,1 GiB documentado).
- **Mobile:** o 2B está fora do orçamento de um telefone; o Nano é o único
  caminho móvel plausível, e mesmo ele exige exportação, inferência nativa e
  prova de memória/tempo no aparelho.
- **Governança e segurança:** modelo novo no produto pede ADR, entrada no
  MANIFEST, download com hash, `THIRD_PARTY_NOTICES` e auditoria de segurança da
  entrega.

**Antes de qualquer compromisso maior, o próximo gasto barato é 1–2 dias:**
medir timestamps por palavra do Cohere 2B e Nano nas mesmas 5 faixas, rodar o
gate vocal/instrumental (instrumental não pode virar letra) e testar tempo e
memória de uma conversão de produção (ONNX/GGUF/CoreML) em Android emulador e
em Windows/Linux. Só então as estimativas acima viram decisão de esforço.

## Governança: precisa de ADR?

**Antes da decisão do dono, não:** o que existia era um **insight** (medição +
análise de esforço), sem decisão de produto tomada e sem código. Pelo método do
projeto, ADR não é preventiva: ela registra uma decisão estrutural que o dono
aprovou e que a engenharia vai executar. O experimento não alterou app, ARBs,
modelo atual nem `models/MANIFEST.toml`.

**Decisão do dono em 2026-12-26:** o dono decidiu adotar — *"Vamos adotar .. os
números são melhores do que temos hoje"* — e abriu-se a
[ADR-0072](../adr/0072-cohere-transcribe-como-asr-do-produto.md) (**Proposto,
aguardando aceite do dono**): Cohere Transcribe 2.0 Nano (450M) como padrão do
produto, 2B como opção desktop, runtime ONNX/int8 em `ort` (alternativa
GGUF/llama.cpp ou `cohere_transcribe_rs` se a fatia de paridade/timestamp não
fechar), contrato de `PalavraTempo` preservado, Whisper mantido como fallback
até os portões e distribuição por download oficial com sha256 + `MANIFEST`.
Nenhum código foi iniciado; a implementação só começa com o aceite (ou emenda de
escopo: só 2B no desktop, adiar mobile etc.). Se o dono decidir manter o Whisper,
a ADR é rejeitada e o desfecho se registra em `CONCLUSION`, com este insight
como evidência e limite.
