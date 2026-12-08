# ADR-0031 · Separador de vocal para a transcrição: BS-RoFormer

- **Status:** **Aceito pelo dono em 2026-12-07** — o portão medido da decisão é a régua; o spike do candidato começa por ele.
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

## Spike 2026-12-07 — o portão de licença mudou o candidato

**BS-RoFormer (viperx) — ONNX disponível, licença não.** Existe
`xycld/BS-RoFormer-ONNX` (MIT **na conversão**), com fp32 ~615 MB e uint8
~158 MB; o checkpoint é o `model_bs_roformer_ep_317_sdr_12.9755` (viperx),
distribuído via `TRvlvr/model_repo`, que **não tem arquivo de licença**. O
`port-bs-roformer-onnx` (projeto que exporta RoFormer para ONNX) **recusa
redistribuir** esses pesos e diz por quê: “no one has granted redistribution
rights for those weights”. O MIT do repositório ONNX não é uma concessão do
autor dos pesos. **Reprovado no portão de licença.**

**Mel-Band RoFormer (Kim) — o candidato limpo.** `musetric/vocal-separation-roformer-onnx`
(e o re-upload `silverdaw/mel-band-roformer-vocals-onnx`), **MIT** declarado
pelos autores dos pesos (KimberleyJensen/SYH99999), SDR de vocal **10,98 dB** no
multisong, ONNX com grafo de ~5 MB + pesos fp16 ~707 MB, STFT no host
(`n_fft=2048`, hop 441, janela Hann periódica, centro reflect, quadro de 1101
frames ≈ 11 s, overlap-add de 8 s). Mesma família RoFormer, licença verificável.

**Proposta de emenda (aguardando o dono):** trocar o candidato de BS-RoFormer
para **Mel-Band RoFormer (Kim)**. O resto da ADR não muda — o portão continua
(3 gravações, erro menor que o mix, ≥10% relativo, ONNX, memória, download com
hash). Se o dono exigir o BS, é preciso aceitar por escrito a ambiguidade da
licença dos pesos, o que este projeto não faz por padrão.

## Medição local de 2026-12-07 (BS × Mel-Band × Demucs × mix)

Mesmo trecho de 30 s da mesma faixa; ASR `large-v3-turbo` FP16; inferência na
CPU do Mac (sem GPU para os separadores). Modelos baixados **só para teste
local** (não entram no app/APK).

| pipeline | peso | inferência (30 s) | texto do ASR |
|---|---|---|---|
| mix (sem separador) | — | — | “**pedidos**”, “**morres**” (2 erros) |
| Demucs 6s | 136 MB | — | “O que é isso?” (small) / “A CIDADE NO BRASIL” (large) |
| **Mel-Band (Kim, MIT)** | 712 MB | **71,4 s** (2,4× tempo real) | igual ao mix (“pedidos”, “morres”) |
| **BS-RoFormer uint8** | 158 MB | **163,5 s** (5,5×) | **“perdidos”, “morreste”** — corrige os 2 erros |
| **Demucs `htdemucs_ft` (2 stems)** | ~330 MB (4 modelos fine-tuned) | **93,4 s** (3,1×) | “pedidos”, “morre e se vivo” — não melhora |
| BS fp32 | 615 MB | (port: 85–91 s GPU; 687 s CPU em 196 s) | SDR 12,9 (não rodado aqui) |

**Veredito do portão nesta gravação:**
- **BS**: melhor texto, mas **sem licença** → local-only, **reprovado no produto**;
  o tempo (5,5×) também pesa no aparelho.
- **Mel-Band**: licença limpa, mas **empata** com o mix (não é “erro menor”) →
  **não passa** neste ponto; só se vencer em mixes densos (as 3 gravações).
- **Demucs 6s**: reprovado (vocal inutilizável para ASR).
- **Demucs `htdemucs_ft` (2 stems, MIT)**: o modo 2-stems não salva — texto
  pior que o mix no mesmo ponto; 93,4 s/30 s. Licença limpa, mas **sem ganho**.
- **Mix + large**: melhor custo/benefício e o caminho do produto.

**Consequência prática:** para mixagens limpas, separar não paga; o teto do BS
existe, mas custa licença e tempo. A decisão do app continua **mix + large**;
o BS fica como instrumento de medição local.

> **Correção de medição (2026-12-08) — o "Demucs 6s reprovado" estava errado.**
> A linha "Demucs 6s: reprovado (vocal inutilizável para ASR)" saiu do **caminho
> quebrado** do app: o `stems_onnx` montava o segmento **intercalado** num tensor
> `[1,2,N]` planar, e a saída tinha **correlação 0** com a referência. Corrigido
> (paridade **1,0000**, SDR 58–77 dB), o vocal do 6-stem transcreve **texto
> utilizável** e empata ou corrige o mix em re-checagem qualitativa (4 clipes).
> O "A CIDADE NO BRASIL" vinha das janelas **sem letra** (ASR sobre silêncio), que
> o gate vocal rejeita.
>
> **A escuta decidiu (2026-12-08).** Em 6 trechos de 30 s, A/B com **nível
> equalizado** e rótulos sorteados 3/3 (mapa só no servidor), o dono escolheu o
> **vocal isolado do 6s em 6 de 6** — e aceitou os dois defeitos que apontou
> (ruído no início de *Meus Passos*; público em *Tudo é Teu*), por ser *"o mais
> barato perto dos demais"*. Para o **texto**, a auditoria por palavra empata com
> o mix — e o WER foi refeito (2026-12-08, instrumento explícito e validado):
> **voz 0,166 × mix 0,162**, voz melhor em 2, mix em 1, 6 empates.
> **Consequência de produto:** o "só voz" do R1 **não precisa de modelo novo** —
> os 136 MB já no app bastam, e são o candidato mais barato (Mel 712 MB/105 s;
> MIMO 68 MB, 3,7 GiB, desktop; SCNet julgado pior na escuta). No aparelho a
> ADR-0028 continua mandando (4,15 GiB de PSS, guarda de 4 GiB). Nada muda no
> veredito do **BS** (licença) nem no custo do mix + large.

## Revisão 2026-12-07 — candidatos licenciados que a pesquisa trouxe

A rejeição acima vale para o **viperx** (pesos sem licença). A revisão da
pesquisa do dono achou dois candidatos licenciados que mudam a fila:

1. **MIMO BS-RoFormer (Sony, MIT)** — `SonyResearch/mimo-audio-separation`,
   MIT com checkpoints no release oficial (arXiv 2609.07226, 07/09/2026).
   SDR reportado 11,62/19,04 (Large) e 12,29 com remoção de ruído no paper;
   **não reproduzido aqui**. É PyTorch; exige export ONNX para o app. É o
   **BS-RoFormer licenciado** que faltava — o viperx continua reprovado.
2. **SCNet (MIT, confirmado por escrito)** — `starrytong/SCNet` issue #35
   (17/07/2026) confirma MIT dos pesos, redistribuição e ONNX. `audiojs/scnet`
   oferece **int8 12,9 MB** (base) / 45,1 MB (large), 4 stems, STFT 4096/1024
   sem janela, 11 s, 25% overlap. É o menor candidato de todos e o único com
   ONNX pronto — **testar primeiro**, inclusive para a feature “só voz”.

**Qwen3-ASR (Apache 2.0, 30 idiomas com português, canto/BGM e ForcedAligner
com português)** é candidato de **ASR**, não desta ADR; entra em spike próprio
(comparar com o Whisper large em pt-BR cantado e timestamps).

**Fila de teste revista:** SCNet int8 (12,9 MB) → MIMO BS (export ONNX) →
Mel-Band → Demucs ft. O portão (3 gravações, erro de palavra menor que o mix,
licença, memória, download com hash) **não muda**.

## WER com a verdade das letras (2026-12-07, 9 faixas)

Com as **11 letras em PDF** do dono como verdade (`~/Music/Letras`), o trecho de
30 s foi alinhado e o WER medido contra a letra — não contra o mix:

| pipeline | WER médio (9) | perde em |
|---|---|---|
| **BS (viperx)** | **0,113** | **nenhuma** |
| **Mel-Band (MIT)** | 0,117 | 08, 15 |
| mix + large | 0,134 | — (régua) |
| htdemucs_ft | 0,145 | 05, 08, 11, 13, 15 |
| **SCNet (MIT, 12,9 MB)** | 0,138 | 08, 11, 15 (mas é o único que não falha na 14) |
| **MIMO BS Large (Sony, MIT, 71,4M)** | **0,116** | 08 (empata na 10) |

**O BS passaria no portão de qualidade** (ganha em 11/12/15, não perde em
nenhuma), **mas é o viperx sem licença**. O Mel-Band (MIT) chega perto, mas
**perde em 2** — não cumpre “sem perder em nenhuma”. O ft é o pior.

**Consequência:** o **MIMO BS Large (Sony, MIT)** foi medido nas 11 faixas:
**0,116**, praticamente o Mel (0,117) e a **0,003 do BS** — **com licença**.
Em palavras, é **1 erro a mais em 254** (29 × 28): ganha 2 na 11, perde 2 na 08
e 1 na 15. O portão “sem perder em nenhuma” reprova por **uma frase** na 08.
Ganha do mix em 11/12/15, perde só em 08 e empata na 10; na 14 falha como
Mel/BS. Custo: **50 s/30 s em MPS** (1140 s em CPU; o código oficial é
CUDA-only, mas roda em MPS com `ACCELERATE_USE_MPS_DEVICE=1`, vocal com
correlação 0,9996 contra o CPU). É **o candidato ao texto com licença**.

O **SCNet (MIT, 12,9 MB)** foi medido: **4,7 s/30 s** (15 faixas em 70 s),
não melhora o WER (0,138 × 0,134 do mix), mas é **o único que não falha na 14**
(0,222 × 1,0 dos demais) — candidato da **feature “só voz”**, não do texto.

**ASR:** o **Qwen3-ASR-1.7B** (Apache, 3,4 GB) deu **0,250** na 15 e o **0.6B**
deu **0,393**, contra **0,107 do Whisper large** no mix. Nenhum substitui o
Whisper em português cantado; o runtime também é outro (Transformers). O mix+large deixa
de ser o teto: separar **pode** melhorar a letra, e agora há número.

**Limites:** 9 faixas; 01 é medley com verdade incompleta; 14 é falha do
separador; 4 janelas instrumentais não têm letra (Whisper alucinou — precisa de
gate de presença vocal).

## Decisão: SCNet é o separador da feature “só voz” (2026-12-07)

O dono aprovou o **SCNet base int8** (MIT, 12,9 MB, ONNX, 4 stems) como o
separador da **feature “só voz”** — escuta e estudo, **não transcrição**.

**Por quê:**
- **4,7 s/30 s** e **12,9 MB**, contra **136 MB** do `htdemucs_6s` que o app
  baixa hoje; é 10× menor e o único separador testado que **não falha na 14**
  (0,222 × 1,0 dos demais).
- **Não entra no texto:** WER 0,138 × 0,134 do mix. A transcrição continua no
  **mix + Whisper large**, porque nenhum separador licenciado passou no portão
  (o MIMO perde na 08; o BS não tem licença).

**Escopo:** o SCNet **não substitui** o Demucs 6-stem — guitarra e piano
continuam vindo do `htdemucs_6s`. O SCNet é o caminho leve para “só voz”.

**Requisitos de integração (os mesmos das ADR-0027/0028):** peso baixado à
parte com URL e sha256 no `models/MANIFEST.toml`, execução via `ort` (o motor já
usa em `stems_onnx`), fallback explícito se o peso faltar, e teste nos dois
sentidos (com e sem o arquivo). O STFT do SCNet é 4096/1024, 11 s, 25% de
overlap — o mesmo contrato do ONNX medido.

## Decisão: MIMO como opção, condicionado ao desempenho (2026-12-08)

O dono decidiu **adicionar o MIMO como opção** do produto, com uma condição
explícita: **só se o desempenho fechar**. O BS continua fora — **sem licença,
não entra**.

### Qual MIMO

O **MIMO BS-RoFormer small** (Sony, MIT, 16,3 M, janela de 4 s) com **2
iterações** — não o large (71,4 M, 8 s). A curva nas 9 faixas válidas:

| variante | WER (9) | erros/254 | tempo/30 s (MPS) |
|---|---|---|---|
| **small, 2 iter** | **0,114** | **29** | **~9 s** |
| large, 3 iter | 0,116 | 29 | 41 s |
| large, 1 iter | 0,132 | 33 | 14 s |
| small, 1 iter | 0,156 | 40 | ~5 s |
| small, 3 iter | 0,122 | 31 | ~14 s |
| mix + large | 0,134 | 34 | — |
| BS (viperx, sem licença) | 0,112 | 28 | 400–577 s |

O **small com 2 iterações empata com o large 3** (29 erros em 254) e custa
**1/4,5** do tempo. O large não se paga. O perfil de erro do small2 é o mesmo
do MIMO: **perde só na 08** (0,111 × 0,056 do mix; “Restless” → “Rest of”);
ganha em 10, 11, 12 e 15; empata no resto.

### O runtime do produto (ONNX), não o PyTorch

O ONNX foi exportado do backbone (STFT mascarado; o iSTFT fica no Rust, que já
tem `rustfft`). No **ONNX Runtime CPU** (o runtime do app):

- **22,7 s para 30 s** (0,76× tempo real), 2 iterações, 68 MB fp32;
- **paridade com o PyTorch**: correlação **0,99977** e **WER 0,071** na 15;
- 25% de overlap **não ganhou tempo**; **int8** (20,4 MB) ficou **mais lento**
  (27 s);
- **CoreML EP travou >30 min** para 30 s — inviável neste grafo;
- memória: a medir (guarda da ADR-0028).

### Portão de desempenho (o que decide)

- **Desktop:** ≤ **1×** a duração (30 s de áudio em ≤ 30 s) e memória dentro da
  ADR-0028. O small2 **passa** (22,7 s).
- **Mobile:** ainda **não medido** (celular offline). Se ficar acima de **3×** a
  duração ou estourar a memória, **o MIMO não entra no mobile** — fica o SCNet
  (4,7 s/30 s, 12,9 MB) como “só voz”.
- **Large:** fora do produto (41 s/30 s e 285 MB não se justificam).

### Forma do produto (se o portão fechar)

1. **SCNet** continua o separador **padrão** de “só voz” (rápido, 12,9 MB).
2. **MIMO small2** é a opção **“qualidade”**, **desktop primeiro**, com o custo
   e a licença MIT declarados na UI.
3. **Transcrição continua no mix** — nenhum separador licenciado passou no
   portão “sem perder em nenhuma”; o MIMO perde na 08.
4. Peso **ONNX exportado por nós** (MIT), baixado à parte com URL/sha256 no
   `models/MANIFEST.toml`; sem o peso, a opção não aparece (fallback explícito).

### O que falta antes de codar

- Medir **mobile** (NNAPI/CPU) quando o aparelho reconectar; sem isso, MIMO é
  desktop-only.
- Definir **quem hospeda** o ONNX exportado (release do projeto ou CDN) e o
  hash — a ADR-0027 exige origem e sha256.
- Implementar o iSTFT/wrapper em Rust com teste nos dois sentidos (com e sem o
  peso) e provar o WER do caminho Rust contra o PyTorch.

### Resultado do portão (2026-12-08): não fecha para o R1

Medido no **ONNX Runtime CPU**, o mesmo runtime do app, nas 9 faixas:

| caminho | WER (9) | tempo/30 s | RSS pico (mesmo harness) | peso |
|---|---|---|---|---|
| **MIMO small2 (ONNX)** | 0,136 (13 fora da borda) | **22,7 s** | **3,7 GiB** | 68 MB |
| MIMO small2 (PyTorch) | 0,114 | ~9 s (MPS) | — | 68 MB |
| large3 (PyTorch) | 0,116 | 41 s (MPS) | — | 285 MB |
| **SCNet (ONNX)** | 0,138 | **4,2 s** | **2,5 GiB** | 12,9 MB |
| Demucs 6-stem (já no app) | — | ~0,8× | ~4,1 GiB | 136 MB |

- **Qualidade:** o small2 é BS-level (0,114 PyTorch; 0,136 no ONNX por **uma faixa**, a 13, onde a borda final repete a primeira linha). Fora a 13, o ONNX fica em 0,114.
- **Custo:** 5,4× o SCNet e +1,2 GiB. Não é um caminho leve; é da mesma classe do Demucs que o app já roda (0,8× e ~4,1 GiB), mas com **2 stems** em vez de 6.
- **CoreML EP:** travou >30 min para 30 s — inviável. **int8** (20,4 MB) ficou mais lento (27 s). **25% overlap** não ganhou tempo.
- **Borda final:** o último chunk é instável — na 13 o padding dá 0,267 e o chunk alinhado ao fim dá 0,067; na 15 é o contrário. Precisa de estratégia (ex.: fundir os dois últimos chunks ou tratar a borda), e isso ainda não está resolvido.
- **Mobile:** não medido (aparelho offline). Com 3,7 GiB no Mac e o piso de 4 GiB da ADR-0028, o risco é alto; a guarda recusaria a maioria dos aparelhos de 6 GB.

**Veredito:** o **R1 é Android/iOS/Web** e o portão **não fecha** para ele. O MIMO small2 fica como **candidato pós-R1/desktop** (ADR-0015), atrás de (a) medição no celular, (b) correção da borda e (c) hospedagem do ONNX. O R1 mantém **SCNet para “só voz”** e **mix para transcrição** — o MIMO não entra no R1. A decisão de tê-lo como opção continua registrada; ela não foi revertida, apenas **não cumpre o portão atual**.

### Decisão do dono (2026-12-08): desktop-only, com a borda corrigida

O dono decidiu: **MIMO não vai para mobile; vai para o desktop**. O R1
(Android/iOS/Web) segue com **SCNet** em “só voz” e **mix** na transcrição; a
hospedagem do ONNX fica para **depois da R1**.

**Correção da borda (feita e medida):** o último chunk começa em **N − 2,3 s**
(27,7 s num clipe de 30 s), com padding até 4 s, em vez do chunk padding da
grade oficial (28 s); o cross-fade é o **bartlett oficial**. Nas 9 faixas o
resultado é **0,114 (29 erros em 254)** — idêntico ao PyTorch small2, **sem
regressão**: a 13 sai de 0,267 (repetia a primeira linha) para **0,067**; a 12
mantém “Jesus!” (0,152); a 15 mantém “Mandaste Jesus” (0,071). Offsets 27,8/27,9
falham; 27,5 conserta a 13 e quebra a 12. Receita e evidência no
[insight](../insights/2026-12-08-mimo-desktop-e-borda.md).

**Candidato desktop:** small2 (16,3 M), **22,7 s/30 s** e **3,7 GiB** no ONNX
CPU, 68 MB. O large3 é fallback de qualidade (0,116), mas **155 s/30 s** e
**9,4 GiB** — não é padrão. CoreML EP e int8 seguem inviáveis (travou >30 min;
int8 27 s).

**Pós-R1:** implementar o iSTFT/wrapper/chunking em Rust (`rustfft`), com o
**0,114** como régua, e decidir a hospedagem (ADR-0027) do ONNX exportado.

### Limite estatístico e a verdade das caudas (2026-12-08)

O dono levantou o furo: o **27,7 s varia por música** e a média não representa o
catálogo. Confirmado pelos dados:

- As 9 faixas são uma **amostra de conveniência** (as que têm PDF e vocal
  válido), não uma amostra do catálogo. WER 0,114, **sd 0,078, SEM 0,026,
  IC95 ≈ [0,054; 0,174]**. A diferença BS 0,112 × MIMO 0,116 × Mel 0,117 é
  **ruído**; a ordenação de 0,113 a 0,145 não é estatisticamente distinguível.
- O **27,7 s é um ponto medido**, não uma regra: 27,5/27,7/27,8/27,9 trocam
  palavras; o ótimo depende do conteúdo. A "palavra no meio da janela" é
  heurística, não lei.
- **A verdade das caudas:** a 12 termina em **“eu não quero ir”** — o “Jesus!”
  do chunk de 28 s e o “E aí” do 27,5 são **inserções**; a 13 termina em
  **“mim”** — o “Quanto” do 27,7 e o “Quando nada tem razão” do 28 s são
  **inserções**. Ou seja: o 27,7 reduz a alucinação da 13 de 4 para 1 palavra,
  mas **não recupera a letra**. A 15 (“Mandaste Jesus”) é a exceção em que a
  cauda é canto de verdade.
- **O fix real é o gate/trim de presença vocal:** cortar a cauda instrumental
  antes do ASR (ou descartar palavras depois da última frase vocal). É o item
  aberto do PENDING; a seleção por confiança (p_min) escolhe 27,8 na 13
  (0,748 × 0,221 do 28 s), mas ainda insere uma palavra — é fallback, não
  solução.
- **O que continua válido:** a decisão do BS (sem licença), o custo do MIMO
  desktop (22,7 s/30 s, 3,7 GiB contra SCNet 4,2 s/2,5 GiB) e o R1 com
  SCNet+mix. O **ganho de qualidade** do MIMO sobre o mix (0,116 × 0,134) está
  dentro do IC; não é ele que sustenta a decisão, é o custo/licença.

### Teste cego do “só voz” (2026-12-08): o SCNet não é o default de escuta

3 trechos × 5 candidatas licenciadas, nível equalizado, às cegas, com o dono:

| média | modelo |
|---|---|
| **1,33** | **Mel-Band (MIT, 712 MB)** |
| **1,67** | **MIMO small2 (MIT, 68 MB)** |
| 3,67 | htdemucs_ft (já no app) |
| 4,00 | mix (controle) |
| **4,33** | **SCNet (MIT, 12,9 MB)** |

O dono: *“em alguns casos, é preferível para mim o instrumental de fundo que um
ruído distorcido”*. O SCNet ficou em último em 2 de 3; o mix ganha dele onde o
isolado distorce. **O WER não previu a escuta** (SCNet 0,138 × Mel 0,117 × MIMO
0,116).

**Revisão confirmada pelo dono (2026-12-08):**
1. O **SCNet sai do default de “só voz”**; fica como **preview barato com aviso**
   e como **gate** (razão vocal/mix na 03).
2. **Mel** (1º) e **MIMO** (2º) são as opções de qualidade, **desktop**; o MIMO
   é o compromisso (68 MB, 22,7 s/30 s, 3,7 GiB); o Mel é 712 MB/105 s.
3. **R1 mobile:** sem modelo novo que ganhe; o R1 fica no **mix + htdemucs_ft**
   existente (3,67), e o “só voz” de qualidade é **pós-R1/desktop**.
4. A UI oferece **“original” (mix)** ao lado de “isolado”; onde o isolado
   distorce, o original é melhor.
