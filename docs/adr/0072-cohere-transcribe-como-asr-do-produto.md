# ADR-0072: Cohere Transcribe como ASR do produto (Nano 450M padrão; 2B opcional no desktop)

**Status**: **ACEITA** pelo dono em 2026-12-26 (*"ADR aceita. Tudo deve ser realizado em branch apartada."*). Implementação em andamento na branch `opencode/adocao-cohere-asr` (branch apartada, por fatias; nada integrado à `main` sem pedido). Escopo: Nano 450M padrão; 2B opcional no desktop; ONNX int8 em `ort`; contrato `PalavraTempo`; Whisper como fallback até os portões.
**Data**: 2026-12-26
**Repositório(s) afetado(s)**: kentron-music
**Épico**: [E-008 — Transcrição de letra cantada (ASR)](../epics/E-008-transcricao-de-letra-cantada-asr.md)
**Relaciona-se com**: [ADR-0001](0001-licenca-apache-2-0.md) (licença), [ADR-0012](0012-letra-fonte-alinhamento-e-limites.md) (letra e alinhamento), [ADR-0027](0027-distribuicao-dos-pesos-do-separador.md) (download de pesos com sha256), [ADR-0032](0032-alinhador-de-silaba-cantada.md) (alinhador de sílaba), [ADR-0071](0071-servidor-proprio-da-banda-opcional-para-stems-e-transcricao.md) (servidor pós-V1)

## Contexto

A transcrição do app é experimental, só de desktop e chama o `whisper-cli` externo; o modelo padrão é o `small-q5_1` (190 MB). O contrato `transcreverComWhisper` devolve texto **e** `List<PalavraTempo>` (início/fim), porque a cifra alinha a letra à linha do tempo — timestamp de palavra é obrigatório. O app não embute motor de ASR, e os pesos ficam fora do repo, na pasta de dados, com licença/hash no `models/MANIFEST.toml`.

O experimento de 2026-12-26 (detalhe, tabelas por faixa e custo em [qwen3-asr-e-cohere-transcribe-2b-contra-whisper](../insights/2026-12-26-qwen3-asr-e-cohere-transcribe-2b-contra-whisper.md)) mediu 5 faixas de estúdio no mix, com a mesma verdade e a mesma métrica de cobertura · precisão · WER:

| Modelo (licença) | Peso | Média (n=5) | Tempo/faixa (MPS) |
|---|---|---|---|
| **Cohere Transcribe 2.0 (2B, Apache-2.0)** | 4,29 GB bf16 | **0,947 · 0,888 · WER 0,172** | 3,24 s |
| **Cohere Transcribe 2.0 Nano (450M, Apache-2.0)** | **912 MB bf16** | **0,913 · 0,859 · WER 0,203** | **1,12 s** |
| Qwen3-ASR 1.7B (Apache-2.0) | 3,89 GB bf16 | 0,879 · 0,863 · WER 0,221 | 14,20 s |
| Whisper large-v3-turbo q5_0 (MIT, baseline documentado) | 574 MB | 0,901 · 0,772 · WER 0,323 | 7,57 s (CLI, inclui carga) |

Os dois Cohere superam o Whisper nas três médias; o Nano faz isso com menos de metade do tamanho do 2B e ~2,9× mais rápido, e é o único que cabe no caminho móvel (o 2B consumiu 6,2–6,9 GB de driver MPS no experimento). O **timestamp por palavra ainda não foi medido em nenhum dos dois**, nem há runtime nativo validado — o experimento rodou só via Python/transformers em MPS.

**Limite de calibração do esforço:** o planejamento antigo falava em 24 semanas até a V1; o projeto está com ~6 semanas e próximo da V1 (~4× mais rápido). As fatias desta ADR são curtas e não repetem estimativas longas (30–50 dias); a proposta é entregar em cortes verticais de 1–2 dias a 1–2 semanas, medindo cada portão antes de avançar.

**Alternativas consideradas:** manter o Whisper como padrão (números piores e runtime externo; fica como fallback até os portões); adotar só o 2B (melhor texto, mas 4,29 GB e inviável no aparelho); adotar o Qwen3-ASR 1.7B (cobertura 0,879 menor que o Whisper documentado e WER 0,221 pior que o Nano); levar para servidor (ADR-0071, pós-V1, não atende o local-first agora).

## Decisão

1. **Modelo padrão:** adotar o **Cohere Transcribe 2.0 Nano (450M, Apache-2.0)** como ASR do produto, substituindo o Whisper como padrão da transcrição experimental, no desktop e — depois de passar os portões — no mobile.
2. **2B fora do padrão:** o **Cohere Transcribe 2.0 (2B, Apache-2.0)** fica como **opção desktop experimental** apenas, atrás do mesmo contrato e do mesmo download; não bloqueia a V1 nem o caminho móvel e não entra no aparelho.
3. **Runtime local nativo:** inferência no `mir_engine` por **ONNX quantizado (int8) com `ort`**, que já é dependência do núcleo (separador e Basic Pitch), sem Python/transformers no aparelho. A primeira fatia valida exportação/quantização e timestamps; se não fechar paridade de texto e timestamp, a alternativa declarada é runtime local C/C++/Rust (llama.cpp GGUF ou `cohere_transcribe_rs`), sem mudar o modelo — o achado é registrado antes da troca, sem novo ADR para o runtime.
4. **Contrato preservado e fallback:** a transcrição segue **experimental com conferência humana**; o contrato continua texto + `List<PalavraTempo>` (início/fim). O Whisper permanece no catálogo como fallback até o Cohere Nano passar os portões de qualidade, timestamp e memória; depois sai do padrão.
5. **Distribuição e licença:** pesos nunca vão para o git. Download da origem oficial (`CohereLabs/cohere-transcribe-2.0-nano`, rev. `d99838e2` do arquivo inicial; revisão/sha256/tamanho no `MANIFEST`), Apache-2.0 (pesos) e termos do runtime. Conversões comunitárias (ONNX/GGUF/CoreML) só entram com origem, revisão, sha256 e licença declarada no `MANIFEST`, paridade provada com o PyTorch nas 5 faixas e aviso de procedência; `THIRD_PARTY_NOTICES` e auditoria de segurança da entrega (mesmo padrão do separador).
6. **Fatias de entrega (correção de esforço):** (a) **1–2 dias:** ONNX int8 do Nano + paridade nas 5 faixas + timestamps por palavra (cabeça de alinhamento, 10 ms/80 ms) + gate vocal/instrumental; (b) **desktop:** `ort` no `mir_engine`/FFI, `MANIFEST` + download com sha256, seletor/aviso experimental, e troca do padrão após (a); (c) **mobile:** `ort` em Android/iOS com Nano int8, medidas de memória/tempo no emulador/simulador e em aparelho; (d) **2B desktop** opcional depois do desktop do Nano, se o dono quiser. Nenhuma fatia segura a V1: se (a) falhar, o Whisper fica como está.

**Pressupostos declarados:** transcrição **local-first** no aparelho; **smartphone** é alvo de primeira classe para o ASR; a transcrição continua **experimental** e exige conferência humana; o modelo é **trocável** pelo contrato de transcritor do E-008 (o produto não amarra a fornecedor nem a runtime).

## Consequências

**Ganhos:** melhoria medida sobre o Whisper nas três médias (Nano 0,913 · 0,859 · WER 0,203 contra 0,901 · 0,772 · WER 0,323 do baseline documentado), 912 MB em bf16 (2B de 4,29 GB fora do aparelho), ~1,12 s/faixa em MPS, Apache-2.0 nos pesos, timestamps por palavra e alinhamento forçado na mesma passada do encoder, 14 idiomas incluindo `pt`, e caminho móvel plausível.

**Custos e riscos:** o peso de 912 MB ainda é ~4,8× o `small-q5_1` (190 MB) e precisa de quantização/medição em Android/iOS; timestamps em pt-BR cantado **não foram medidos** (o model card só avaliou timing em inglês, francês e holandês); conversões comunitárias são recentes (modelo de 2026-12-07), não oficiais e precisam de paridade e pinagem; memória simultânea com o separador no aparelho não foi medida; o runtime `ort` com encoder-decoder autoregressivo e cabeça de alinhamento é integração nova; o modelo não tem streaming nativo.

**Reversibilidade:** alta — o Whisper e o catálogo atual ficam até o fim dos portões; a troca é por baixo do contrato `PalavraTempo` e do `MANIFEST`.

**Validação necessária (portões):**
- **(a) paridade e texto:** ONNX int8 do Nano reproduz o texto do PyTorch nas 5 faixas e mantém cobertura/precisão/WER melhores que o Whisper documentado (médias e sem regressão relevante por faixa);
- **(b) timestamp:** `PalavraTempo` por palavra/ 10 ms (ou 80 ms declarado) medido contra marcação de referência em voz cantada real — requisito do aceite (a) da F0 do E-008 — com abstenção quando não houver voz; gate vocal/instrumental rejeita instrumental sem inventar letra;
- **(c) memória e tempo:** medidos em Android/iOS (emulador/simulador e aparelho, conforme regra de E2E) e em Windows/Linux/macOS; sem OOM com o separador no aparelho de referência;
- **(d) distribuição:** `MANIFEST` (licença/fonte/hash/tamanho), download da origem com sha256, `THIRD_PARTY_NOTICES`, auditoria de segurança e testes da ponte.

## Referências e evolução

- [E-008 — Transcrição de letra cantada (ASR)](../epics/E-008-transcricao-de-letra-cantada-asr.md) · [ADR-0012](0012-letra-fonte-alinhamento-e-limites.md) · [ADR-0032](0032-alinhador-de-silaba-cantada.md) · [ADR-0071](0071-servidor-proprio-da-banda-opcional-para-stems-e-transcricao.md) · [insight das medições](../insights/2026-12-26-qwen3-asr-e-cohere-transcribe-2b-contra-whisper.md) · `models/MANIFEST.toml`.
- **Execução (branch `opencode/adocao-cohere-asr`):** fatia (a) de 2026-12-26 — a primeira conversão testada ([ONNX int8 comunitário `whisperian`](../insights/2026-12-26-cohere-nano-onnx-fatia-a.md), encoder 4-bit) falhou a paridade em *Depois da Guerra* (loop); a **segunda via passou** ([Masterx int8 + cabeça de alinhamento exportada do oficial](../insights/2026-12-26-cohere-nano-onnx-masterx-timestamps.md)): texto 0,910 · 0,859 · WER 0,206 contra PyTorch Nano 0,913 · 0,859 · 0,203, sem loop; timestamps por palavra com p90 0,000 s de diferença contra o PyTorch (paridade de export, não acerto contra gabarito anotado); conjunto int8 ~695 MB. **Fatia (b):** runtime Rust `ort` em `crates/mir_engine/src/cohere.rs` transcreve texto **e timestamps** nas 5 faixas (0,914 · 0,859 · 0,203; p90 0,000 s contra o PyTorch; 3,8–5,1 s/faixa, pico de RSS 2,06 GB, 695 MB + 51 MB de alinhamento); BPE/normalizador de alinhamento próprio (cargo deny ok com `unicode-normalization`/`unicode-general-category`). **Falta:** UI que escolha o modelo e origem de download dos artefatos derivados (decisão do dono), `MANIFEST`, mobile, gate vocal/instrumental e gabarito anotado. **FFI exposta** (`transcrever_cohere`/`cohere_nano_pronto`/`cohere_nano_faltando` → `TranscricaoCohere` com `PalavraTempo`; cópia Dart `transcreverComCohere` em `stage/transcricao_cohere.dart`), com binds FRB regenerados e 331 testes da ponte verdes. Whisper segue como fallback até os portões.
- **Aceite:** registrado pelo dono em 2026-12-26 (*"ADR aceita. Tudo deve ser realizado em branch apartada."*); ajustes de escopo, se houver, são emendas nesta ADR antes de executar.
