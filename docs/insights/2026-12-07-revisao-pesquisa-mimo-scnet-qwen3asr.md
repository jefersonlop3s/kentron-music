# Revisão da pesquisa “Alternativas permissivas” (2026-12-07)

**Objeto:** `~/Documents/Modelos Permissivos para Transcrição Musical.md`.
**Método:** confrontar cada claim que muda decisão com a fonte primária (HF,
GitHub, paper) e com o que **medimos** no projeto (ADR-0031, 15 faixas em curso).
**Veredito curto:** a pesquisa está **certa nos achados que importam** (MIMO,
SCNet, Qwen3-ASR) e **certa na higiene de licença**; está **otimista** onde
transforma métrica reportada (SDR/WER de benchmark) em “supera” sem teste
end-to-end em **português cantado**. Ela **derruba duas conclusões nossas** e
muda a fila de testes.

## Claims que decidem, verificados

| claim | veredito | evidência |
|---|---|---|
| **MIMO (Sony) é MIT, código e pesos no repo oficial** | **VERIFICADO** | `SonyResearch/mimo-audio-separation`, MIT; release v1.0.0 com checkpoints; paper arXiv **2609.07226** (07/09/2026). SDRs são os **reportados** pelo repo/paper, não reproduzidos aqui. |
| **MIMO BS-RoFormer Large 11,62 dB vocal / 19,04 acompanhamento** | **REPORTADO** (não reproduzido) | Números do repo/paper; o paper (Tabela 1) traz a variante pequena (10,38→11,05) e a grande 11,92→**12,29** com remoção de ruído; a doc mistura protocolos. A hierarquia (MIMO > base) é consistente. |
| **SCNet: pesos MIT, confirmado por escrito** | **VERIFICADO** | `starrytong/SCNet` MIT; autor em **issue #35 (17/07/2026)** confirma MIT dos pesos, redistribuição e **export ONNX** com atribuição. |
| **SCNet int8 ONNX 12,9 MB (base) / 45,1 MB (large)** | **VERIFICADO** | `audiojs/scnet` / `audiojs/scnet-large` (MIT): 12.900.277 B; entrada STFT 4096/1024 sem janela, `[1,4,2049,476]`, 11 s, 25% overlap; 4 stems. Base 10,1 M params. |
| **SCNet base ~10,25 dB vocal (MVSEP) / 48% do tempo do HTDemucs** | **REPORTADO** | Tabela MVSEP/citação da doc; não medimos ainda. A pegada (12,9 MB) é fato. |
| **Qwen3-ASR 1.7B/0.6B são Apache 2.0, com pesos** | **VERIFICADO** | `Qwen/Qwen3-ASR-1.7B` e `-0.6B`, licença **apache-2.0**; paper arXiv **2601.21337**; 30 idiomas + 22 dialetos, **inclui português**. |
| **Qwen3-ASR transcreve canto e música com BGM** | **VERIFICADO** | Model cards/report: `Audio Types: Speech, **Singing Voice, Songs with BGM**`; 20 min por chamada; offline/streaming. |
| **Qwen3-ForcedAligner-0.6B cobre português** | **VERIFICADO** | 11 idiomas, **Português** incluso; timestamps por palavra/caractere, até 5 min; NAR. |
| **Qwen3-ASR 6,14% WER (1.7B) / 6,99% (0.6B), Popcs 8,52% × Whisper 13,77%** | **REPORTADO** | Números de leaderboard/report/autores; **não** reproduzidos aqui, e **não há** número de canto em português. |
| **Granite 5.0, Cohere Transcribe, Moonshine v2, Voxtral** | **NÃO VERIFICADO nesta revisão** | Ficam como pistas; a doc já admite “não discriminado” para português em Cohere/Moonshine/Voxtral; Voxtral 24B (~55 GB) não é local-first. |
| **NVIDIA Parakeet CC BY 4.0 / Canary CC BY-SA 4.0; BandIt pesos CC BY-SA; SAM License; variantes NC** | **CORRETO no princípio** | A distinção código × pesos é a mesma que nos fez rejeitar o viperx; a doc acerta em excluí-los do perímetro. |

## Onde a pesquisa **nos confronta** (e vence)

1. **“Não existe BS-RoFormer com licença limpa” — nossa frase estava errada.**
   Rejeitamos o **viperx** (pesos sem licença) e generalizamos. O **MIMO BS da
   Sony é MIT, com pesos no repo oficial**. A ADR-0031 deve nomear o **MIMO BS**
   como candidato licenciado; a rejeição continua válida **só para o viperx**.
2. **“Mix + large prevalece” — verdade só entre os testados.** Testamos Whisper
   + Demucs/BS(viperx)/Mel; **não** testamos SCNet (12,9 MB!) nem Qwen3-ASR
   (Apache, pt, canto). A conclusão é **provisória**, não universal.
3. **“Separar não paga” — testamos separadores pesados/fracos.** O SCNet é
   **12,9 MB int8 ONNX** (4 stems, STFT 4096/1024), uma ordem de grandeza menor
   que Mel (712 MB) e BS (615 MB); é o teste que faltava para separar no
   aparelho. A doc está certa em cobrar esse teste.

## Onde a pesquisa **exagera ou não prova**

- **Métrica reportada ≠ letra melhor.** SDR de separação e WER de fala em inglês
  não medem **letra cantada em pt-BR com BGM**. O próprio texto admite que não há
  benchmark independente de ALT para o Qwen3-ASR (Jam-ALT/MUSDB-ALT).
- **Protocolos misturados:** 11,62 (MIMO, repo) × 12,9 (viperx, StemSplit) ×
  9,19 (mediana StemSplit do ft) não são a mesma régua; a doc avisa, mas a tabela
  convida à comparação direta.
- **Custo de runtime subestimado:** Qwen3-ASR 0.6B+Aligner (~1,2+0,6 GB) e
  Granite 2B são PyTorch/vLLM/Transformers — **não** `whisper.cpp`/`ort`; o app é
  local-first e o desktop empacota C++/Dart. MIMO é PyTorch; o SCNet é o único
  dos três que já tem ONNX pequeno.
- **Licença dos dados de treino:** MUSDB18-HQ é “educational use”; o MIT dos
  pesos (SCNet/Mel/MIMO) não resolve, sozinho, a cadeia dos dados. A doc cita
  isso para BandIt/SAM, mas não para os MIT.
- **Números exatos** (leaderboards de nov/2026, “StemSplit 9,19”, “SCNet 48%”)
  não foram reproduzidos; são reportados.

## Impacto no projeto (fila revista)

1. **SCNet int8 ONNX (12,9 MB, MIT)** — testar já nas 15 faixas: separação ×
   tempo × ASR × continuidade. Se empatar/vencer o mix com 12,9 MB, é o
   separador do produto e da feature “só voz”; se não, fecha a questão com
   número.
2. **Qwen3-ASR-0.6B + ForcedAligner (Apache, pt, canto)** — spike separado:
   comparar com Whisper large em **pt-BR cantado** e nos timestamps; exige
   runtime novo (Transformers/MLX/vLLM), ~1,8 GB, e teste de memória/velocidade.
   Se vencer, muda a ADR do timestamp (hoje `whisper.cpp`).
3. **MIMO BS (Sony, MIT)** — candidato licenciado de separação; PyTorch, export
   ONNX necessário; testar depois do SCNet (custo maior).
4. **ADR-0031** — emendar: o candidato licenciado é **MIMO BS (Sony)**, não o
   viperx; e o **SCNet** entra como candidato de borda (12,9 MB) na frente do
   Mel-Band.
5. Manter o lote de 15 (Mel/ft/BS) como **baseline**; ele não invalida os novos
   candidatos, só mede os antigos.

**Veredito:** a pesquisa é **útil e majoritariamente correta** nos fatos que
importam; não é uma prova de qualidade de letra. Ela **corrige** nossa
generalização sobre BS e **amplia** a fila com SCNet e Qwen3-ASR. O produto não
muda por leitura: muda **depois** dos testes medidos.
