---
name: separador-onnx-em-rust
description: Como portar um separador de áudio (BS-RoFormer/MIMO, Demucs) para ONNX e rodar no Rust/ORT sem perder a saída — o STFT complexo que o exporter não aceita, o STFT mascarado + iSTFT no Rust (rustfft), o chunk 4 s/50%, o chunk final N−2,3 s, as 2 iterações com consistência, o small2 × large3 e o custo (3,7 GiB/22,7 s × 155 s/9,4 GiB). Cobre também o estéreo 48 kHz que tem de passar pela mesma reamostragem do mono (stems 8,84% mais lentas) e a revisão do pipeline no cache de stems e de mixdown. Carregar ao exportar modelo de áudio para ONNX/ORT, quando o exporter falhar no STFT/ISTFT, ao lidar com a borda do chunk e ao investigar stems fora de tempo ou cache antigo.
---

# Separador de áudio em ONNX + Rust

Caso de origem (2026-12-08): o **MIMO BS-RoFormer** (Sony, MIT) era PyTorch
CUDA-only e o TorchScript exporter **não tem `istft`/`view_as_complex`**. O
caminho que funcionou entregou a qualidade de BS (WER **0,114**) e o custo ficou
claro: **small2 = 22,7 s/30 s e 3,7 GiB**; **large3 = 155 s/30 s e 9,4 GiB**.

## O export que não funciona

- `torch.onnx.export` (TorchScript) do `BSRoformer.forward` falha em
  `STFT does not currently support complex types` e depois em
  `view_as_complex`.
- `dynamo=True` falha na decomposição do grafo (hyper_connections/rotary).
- O PyTorch oficial exige CUDA (`assert torch.cuda.is_available()`); no Mac,
  patchear **só no clone de teste** (remover o assert) e rodar em MPS/CPU.

## O export que funciona

1. `torch.stft(..., return_complex=False)` (o exporter tem `STFT` para real,
   não para complexo).
2. Multiplicar a máscara em **real/imag** (sem `view_as_complex`):
   `re = a_re*m_re − a_im*m_im`, `im = a_re*m_im + a_im*m_re`.
3. `return_spec=True` no forward: devolver o **STFT mascarado**
   `(b, n_src, n_ch, f, t, 2)` em vez de fazer o iSTFT.
4. **iSTFT no Rust** (`rustfft`): Hann 2048/512, `center=True`, janela
   periódica, overlap-add, dividir pela soma dos quadrados da janela.
5. `flash_attn=False` na config (atenção por `einsum`, exportável).
6. Exportar só o **backbone**; o wrapper MIMO (normalização, iterações,
   consistência) fica no host.

## O wrapper (domínio da onda)

- Normalizar cada chunk por `1/max|chunk|`; entrada `(1, 2, 2, L)` =
  `(mix/2)` repetido nas 2 fontes.
- Por iteração: `y = backbone(x, t)`; consistência
  `x = y + (sum(x) − sum(y))/2`; `t = 0` e `0,5` (2 iterações).
- Re-escalar por `1/scale`; fonte 0 = vocais.

## Chunking e a borda

- Janela **4 s**, **50%** de overlap; grade oficial
  `ceil(max(N−overlap,0)/shift)+1`.
- **A borda:** o último chunk começa em **N − 2,3 s** (27,7 s em 30 s), com
  padding até 4 s — não no chunk padding da grade (28 s). As palavras finais
  ficam no **meio** da janela. Cross-fade **bartlett** oficial.
- **27,7 é ponto, não regra**: 27,8/27,9 falham; 27,5 conserta a 13 e quebra a
  12. A cauda pode ser **ad-lib** (canto real) — não cortar sem a letra.
- O `make_audio_batch` oficial cria **15 chunks** (o último em 28 s, com
  padding); omitir o último chunk deixa a última palavra errada.

## O layout do tensor de entrada (custou uma sessão inteira)

- O `mix` do htdemucs 6s é `[1, 2, N]` **planar**: canal 0 inteiro e depois
  canal 1 inteiro. O buffer do *overlap-add* é **intercalado** por amostra
  (`L,R,L,R…`); copiar esse buffer direto para o tensor manda **metade de L e
  metade de R** para cada canal.
- **Sintoma:** funciona, não estoura e devolve 6 stems com amplitude plausível
  — mas com **correlação 0** contra a referência e um stem quase silencioso
  (o `piano` em 0,0007). Parece "modelo ruim"; é layout.
- **Como isolar em 10 minutos:** despeje a **entrada** e a **saída** cruas
  (`examples/stems_dump.rs`), rode o numpy no mesmo buffer e compare. Se a
  entrada bate 0,0 de diferença e a saída bate 1,0000, o modelo e a extração
  estão certos e o erro é a montagem.
- **Teste de regressão:** monte com `chunk[i] = canal0[i]`,
  `chunk[N + i] = canal1[i]` e prove que o canal 0 não transborda para o canal 1
  (um segmento curto não pode escrever em `N`).
- **Não confunda com o mono:** mono duplicado custa o `piano` (0,0005 × 0,0365
  na referência), mas não zera a correlação; são dois defeitos distintos.

## O estéreo de 48 kHz e a taxa do modelo (custou outra sessão, 2026-12-21)

O `htdemucs_6s` exige 44,1 kHz e o acervo real é 48 kHz. `preparar_audio`
reamostrava o **mono**, mas quando havia `estereo` entregava os canais **crus**
ao modelo como se já fossem 44,1 kHz: tudo tocava **8,84 % mais lento**
(48 000 / 44 100) e o final sumia. O modelo e o `overlap-add` estavam certos.

- **Regra:** se há estéreo, extraia L/R com o comprimento **original** das
  amostras (não o já reamostrado) e passe cada canal pela **mesma**
  `reamostrar(..., audio.taxa, TAXA_MODELO)` do mono; comprimentos divergentes
  são erro explícito. O mono continua sendo o fallback quando não há estéreo.
- **Como medir sem ouvido:** trecho real de 9 s — soma dos stems × mix deve
  correlacionar perto de 1 no **tempo real** (pós-fix 0,997–0,998); no bug
  batia com o índice de 48 kHz (0,998) e ficava ~0 no tempo real. Teste
  unitário: bursts em 0,30 s (L) e 0,70 s (R) saíam em 0,3265 s / 0,7619 s
  (48/44,1) e passam a cair no lugar (centroide de energia ±0,01 s). Gravação
  inteira: envelope RMS 50 ms × mix com **melhor defasagem 0 ms** em vários
  pontos e **quadros idênticos à duração da análise**.
- **Revisão do pipeline:** mudar a entrada muda a saída sem mudar o hash do
  modelo. `REVISAO_PIPELINE` sobe (2→3); `manifest.json`, `lerStemsDoCache` e
  `importar_stems` exigem a revisão atual. A chave do **mixdown** derivado dos
  stems também inclui `REVISAO_PIPELINE` — senão um WAV antigo é servido para
  stems novos. Refazer precisa limpar o diretório do cache (inclusive
  `teclado.wav`, `cordas.wav`, `*_presenca.wav` derivados), ou o agrupamento
  reutiliza derivados antigos. Excluir/re-separar é ação da tela, com
  confirmação; no Estudo, voltar à mix antes de apagar se o foco estava ativo.
- **Não comemorar o teste sintético curto:** a gravação inteira pega troca de
  taxa/quadro e cache velho que um burst de 2 s não vê.

## Desempenho e validação do reamostrador (2026-12-23)

O gargalo de preparação em 48 kHz não era o decode (dezenas de ms), e sim
calcular `sinc` + janela de Blackman em `f64` **por tap e por amostra de
saída** (129 taps × 11,8 M amostras). A tabela polifásica de pesos por fase
racional em `f32` (147 fases em 48→44,1 kHz; limite 4096) e o estéreo em
paralelo levaram a preparação no Motorola edge 50 neo de **39,3 s para 11,6 s**
(reamostragem em si ~**0,21 s**) e o total de 20 s/4 chunks de **70,8 s para
53,1 s**.

- **Valide em áudio real, não só em senoide:** `examples/validar_resampler.rs`
  compara o novo contra a referência antiga em `f64` usando `decode::abrir_estereo`
  e mede tempo da faixa inteira. Em duas músicas estéreo 48 kHz reais:
  erro máximo ≤ 9,54e-7, SNR ≈ 130,9 dB, correlação 1,000000000 e PSD integrada
  por banda ≤ 5,2e-6 (`f32` puro). O teste unitário sintético continua como
  guarda rápida; o A/B real é a prova de que o ganho não mudou o sinal.
- **`with_intra_threads(2)` é fixo no separador.** O host (Mac release) mediu
  4 chunks: ~6,25 s com 2 threads, ~5,43 s com 6 e ~5,61 s com 8 (ganho de
  ~10–15%, ruidoso; `examples/medir_threads_ort.rs`). **Host não decide
  celular:** os núcleos do Motorola são heterogêneos e há térmica; meça
  carga/sessão, ms/chunk, total e PSS no aparelho antes de mudar o padrão.
- **Validação no aparelho não pode competir com o uso do dono:** enquanto o
  dono testa uma separação longa, não instale APK nem rode inferência paralela
  (LMK/CPU); e nunca altere `screen_off_timeout` por conta própria.

## Custo medido (30 s)

| variante | WER (9) | tempo | memória | peso |
|---|---|---|---|---|
| **small2** | **0,114** | **22,7 s** (ORT CPU) | **3,7 GiB** | 68 MB |
| large3 | 0,116 | 155 s (ORT CPU) | 9,4 GiB | 290 MB |
| **SCNet** (comparação) | 0,138 | **4,2 s** | 2,5 GiB | 12,9 MB |
| Demucs 6-stem (já no app) | — | ~0,8× | ~4,1 GiB | 136 MB |

- **CoreML EP travou >30 min** para 30 s — inviável no grafo.
- **int8** (20,4 MB) ficou **mais lento** (27 s); **25% overlap** sem ganho.
- O small2 é o compromisso; o large não se paga. **Mobile**: 3,7 GiB no Mac
  torna o small2 desktop-only na prática.

## Regras

1. **O exporter não faz iSTFT**: devolver o STFT mascarado e fazer o iSTFT no
   Rust é o caminho; não tente `view_as_complex`.
2. **A janela maior reduz a sensibilidade da borda** (o large3 é robusto onde o
   small2 oscila), mas custa 7× — meça antes.
3. **O chunk final é um parâmetro**, não uma constante mágica: meça offsets e
   valide em holdout; a cauda pode ser canto.
4. **Memória é gate**: 3,7 GiB no Mac; no aparelho, a guarda da ADR-0028 decide.
5. **Licença dos pesos** antes do port: o viperx não tem; o MIMO/Mel/SCNet têm
   (MIT). Sem licença, fica no laboratório.
6. **Estéreo não é "dois canais crus"**: passa pela mesma reamostragem do mono e
   usa o comprimento original; valide timing contra a mix no tempo real.
7. **Cache de stems/mixdown carrega a revisão do pipeline** e o refazer limpa os
   derivados do diretório — o hash do modelo sozinho não detecta correção de
   código.
8. **Progresso e interrupção no app:** o progresso vem do Rust por etapa real e
   chunk (`EventoProgresso`), não de cronômetro na tela; para o Android LMK,
   grave um marcador persistente antes de separar e remova só depois do
   manifesto, avisando uma vez na próxima abertura.
