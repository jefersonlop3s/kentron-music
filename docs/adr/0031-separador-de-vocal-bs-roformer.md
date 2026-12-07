# ADR-0031 · Separador de vocal para a transcrição: BS-RoFormer

- **Status:** **Proposto** (2026-12-07) — decisão do dono pendente.
- **Decisão do plano:** responde à pesquisa do dono sobre transcrição musical e
  ao achado medido de que o separador atual **estraga** o vocal. Não altera a
  [ADR-0017](0017-separacao-de-bateria-por-modelo.md) (a separação de bateria
  segue com o `htdemucs_6s`) nem a [ADR-0027](0027-distribuicao-dos-pesos-do-separador.md)
  (pesos baixados da origem oficial, com sha256); acrescenta uma entrada nova ao
  catálogo de modelos.

## Contexto

A transcrição de letra precisa do **vocal**. A pesquisa do dono (2026-12-07)
descreve o pipeline da indústria: **separar o vocal → ASR → alinhamento**
(BS-RoFormer/MDX/UVR para o vocal; Whisper para o texto; WhisperX/stable-ts para
o tempo). O app já tem as três peças, mas com uma diferença decisiva: o
separador é o `htdemucs_6s`.

**Medido no material local (2026-12-07), no mesmo trecho de 30 s da mesma
faixa:**

| pipeline | resultado |
|---|---|
| mix + `small-q5_1` | erra (“Nenuma”, “Levacia”, “morre seguido”) |
| **mix + `large-v3-turbo` FP16** | **quase perfeito** (“pedidos”/“Perdidos”, “morres”/“morreste”), **2,6 s** (Metal) |
| vocal `htdemucs_6s` (RMS **−25,5 dB** × −11,1 do mix) + small | “O que é isso?” |
| vocal `htdemucs_6s` normalizado (+14 dB) + **large** | “A CIDADE NO BRASIL” |

O vocal do separador atual **não serve para ASR**, nem com o modelo grande nem
normalizado. O caminho que hoje entrega letra é o **mix com o modelo grande** —
e é ele que fica como fallback. Depender do separador atual para transcrever é
pior que não separar.

## Decisão (proposta)

1. **A transcrição não usa o vocal do `htdemucs_6s`.** O `htdemucs_6s` continua
   servindo ao que ele serve hoje (stems do Estudo, linha do baixo), não à letra.
2. **Adotar um separador de vocal melhor** — família **BS-RoFormer** — **somente
   se passar o portão medido**:
   - em **≥3 gravações reais** do acervo, o vocal separado transcreve com **erro
     de palavra menor que o mix** (mesmo modelo, mesma letra de referência), com
     margem declarada (proposta: **≥10% relativo** e sem perder em nenhuma);
   - **ONNX** (o `ort` já viaja no app) ou runtime com licença, portabilidade e
     memória justificadas; PyTorch/Qwen2-Audio ficam fora sem spike;
   - **licença** permite uso local e a distribuição do download (MIT/Apache/
     CC-BY com atribuição), registrada no `models/MANIFEST.toml` e no
     `THIRD_PARTY_NOTICES.md`;
   - **memória** medida contra a guarda da [ADR-0028](0028-separacao-local-requisito-de-memoria.md)
     — se o pico não couber, a guarda é reavaliada, não contornada;
   - **download na primeira instalação**, com retomada e sha256 (ADR-0027),
     nunca no APK.
3. **Ordem de avaliação:** BS-RoFormer (ONNX) → MDX-Net/UVR (ONNX) →
   `htdemucs_ft`/4-stem; rejeitar o que exigir runtime novo pesado sem spike
   próprio.

## Alternativas consideradas

- **Manter o `htdemucs_6s` para a transcrição:** rejeitado pela medição — o vocal
  separado piora o texto. Não é preferência, é número.
- **Não separar (mix):** é o **fallback atual** e o melhor resultado medido; fica
  até um separador passar o portão.
- **Pilha multimodal (Qwen2-Audio etc.):** adiada; exige runtime novo (PyTorch),
  memória e licença — um spike separado, não esta ADR.

## Consequências

- **Positivo:** a letra deixa de depender de um stem que falha; o app ganha um
  caminho de vocal com critério de aceite explícito; reaproveita `ort` e o
  downloader já existentes.
- **Negativo:** novo peso a baixar e a manter; tempo/memória do separador; risco
  de o candidato também não passar — o portão existe para isso.
- **Fronteira:** sem candidato aprovado, a ADR é **rejeitada** e o app mantém o
  mix + large, com o limite declarado.

## Aceite

- [ ] Candidato (BS-RoFormer ONNX) com licença, tamanho e sha256 no MANIFEST.
- [ ] Medição nas **3 gravações** (mesmo modelo/letra): vocal < mix no erro de
      palavra, margem ≥10% relativa, sem perder em nenhuma.
- [ ] Pico de memória medido e guarda coerente (ADR-0028).
- [ ] Download/instalação com retomada e hash (ADR-0027) e tela que diga o custo.
- [ ] Transcrição com timestamps (ADR do timestamp, 2026-12-06) usando o vocal
      aprovado; fallback para o mix quando o separador não estiver instalado.
