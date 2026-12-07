# Transcrição musical: o que a pesquisa propõe × o que medimos (2026-12-07)

**Origem:** pesquisa do dono sobre modelos abertos de letra cantada e o pedido de
avaliar o pipeline (separar vocal → ASR → alinhamento). O que já existe no app e
o que foi medido localmente.

## O que já está no app

- **`whisper.cpp` + catálogo de modelos** (`small-q5_1`, `medium-q5_0`,
  `large-v3-turbo-q5_0`, `large-v3-turbo` FP16) com download retomável e sha256.
  O dono está baixando o **large-v3-turbo FP16 (1,6 GB)** para avaliar.
- **Timestamps de palavra** (2026-12-06): `-ojf` + parser de subtokens; a cifra
  alinha a linha ao segundo da palavra (sem `-nt`, que zerava os offsets).
- **Separação local** (Demucs `htdemucs_6s`, 136 MB) com os seis stems e o
  `vocals.wav` — hoje usada para o Estudo/baixo, **não** para a transcrição.

## O que medimos hoje (material local)

- **`-nt` zera os offsets** no JSON do whisper: com ele, todos os tokens ficam no
  início do trecho. Sem ele, os tempos avançam (30,7 s → 31,9 s → …). O app
  passou a rodar sem `-nt` e a tirar o texto do JSON.
- **O `small-q5_1` transcreve o trecho cantado**, mas erra palavras (“Nenuma”,
  “Levacia”, “morre seguido”) e inventa o final (“Música Música”). A aderência
  cai para **36%** — o número está medindo o erro do ASR, não o alinhamento.
- **`large-v3-turbo` FP16 (1,55 GB), mesmo trecho:** 30 s em **2,6 s** (Metal) e
  a letra **quase perfeita** — “De todo lugar, pedidos virão / Em uma só voz,
  livres vamos cantar / Levas-te à cruz, morres e vivo estás / …”. Restam
  “pedidos” (Perdidos) e “morres” (morreste).
- **Vocal do Demucs 6s, medido:** RMS **−25,5 dB** contra **−11,1 dB** do mix
  (normalizado +14 dB, sem melhora). Com o small: “O que é isso?”; com o
  **large**: “A CIDADE NO BRASIL”. O stem de vocal do `htdemucs_6s` **não serve
  para ASR** — o gargalo é o separador, não o modelo.
- O binário do whisper **existe**; a mensagem “whisper-cli não encontrado” era
  mostrada quando o **modelo** ainda estava baixando (277/1625 MB). Corrigida:
  sem binário × sem modelo são mensagens diferentes.

## Plano medido (o que falta)

1. **Testar o large-v3-turbo FP16** (download em curso) no mesmo trecho, com a
   mesma letra, e comparar cobertura/erro de palavra contra o q5.
2. **Testar o vocal separado**: rodar o separador no host, transcrever
   `vocals.wav` × mix com o **mesmo** modelo e comparar. A decisão anterior
   (“separar não paga”, 2026-11-25) foi com outra medição; a pesquisa do dono e
   o GAP dos stems pedem a re-medição, não a reversão no chute.
3. **Modelos especialistas** (Whisper-Lyrics/fine-tunes, Canary, Qwen2-Audio,
   SenseVoice, BS-RoFormer) exigem **runtime novo** (além de `whisper.cpp`):
   candidatos a spike/ADR, com licença, tamanho e custo de memória medidos antes.
4. **Alinhamento de palavra**: o `-ojf` já dá o tempo; WhisperX/stable-ts
   (alinhamento forçado) é o próximo nível se o token timestamp não bastar.

**Limite atual:** a transcrição é **desktop** (o `whisper-cli` é binário do host).
No Android, texto colado segue no alinhamento por energia.

## Comparativo medido dos separadores (2026-12-07, CPU do Mac)

| pipeline | peso | inferência 30 s | texto (ASR large FP16) |
|---|---|---|---|
| mix | — | — | “pedidos”, “morres” |
| Demucs 6s | 136 MB | — | “O que é isso?” / “A CIDADE NO BRASIL” |
| Mel-Band (Kim, MIT) | 712 MB | 71,4 s | igual ao mix |
| BS-RoFormer uint8 | 158 MB | 163,5 s | “perdidos”, “morreste” (corrige) |
| **Demucs htdemucs_ft (2 stems)** | ~330 MB | 93,4 s | “pedidos”, “morre e se vivo” |
| BS fp32 | 615 MB | (port: 687 s CPU/196 s) | SDR 12,9 |

**O BS ganha no texto, mas não tem licença e é 5,5× tempo real; o Mel-Band
(MIT) empata com o mix neste trecho.** O mix + large continua o caminho do
produto; separar só se justifica em mixagem densa e com um modelo que vença o
portão. Modelos baixados apenas para teste local, fora do app.

## SenseVoice (FunAudioLLM) — avaliado: não é candidato para o repertório

- **Línguas do checkpoint liberado:** mandarim, cantonês, **inglês**, japonês e
  coreano. Os “50+ idiomas” são resultado de **pesquisa** do paper; a release
  v1.0.0 diz explicitamente que isso **não** é a lista do SenseVoiceSmall
  publicado. **Português não está** — logo não transcreve o repertório.
- **Licença:** o **código** é MIT; os **pesos** seguem o **FunASR Model Open
  Source License** (não Apache 2.0), e a redistribuição do ONNX int8 tem
  **questão de licença aberta** (issue #3715: o `LICENSE` do artefato aponta para
  uma seção de README, sem versão imutável). Não passaria no portão de licença
  como o BS.
- **Runtime:** ONNX via `sherpa-onnx`, com binding **Dart/Flutter** e suporte a
  Android/macOS; int8 **228 MB**, não-autoregressivo (o paper alega ~70 ms/10 s
  e 5–15× o Whisper).
- **Timestamps:** o CTC entrega **timestamp por token** no JSON do sherpa-onnx —
  bom para alinhamento, mas em fala de 16 kHz mono, com limite de ~30 s por
  chamada.
- **Música:** detecta **evento** (`<|BGM|>`, palmas, risada) e emoção; é modelo de
  **fala**, não de letra cantada. Não há evidência de transcrição de canto.

**Conclusão:** não substitui o Whisper no produto (sem pt-BR e licença dos pesos
não resolvida). Fica como candidato a **detector de idioma/evento** — ou para
letras em inglês — se a licença do artefato for esclarecida.
