//! Transcrição Cohere Transcribe 2.0 Nano (ONNX) — ADR-0072.
//!
//! **Experimental e em branch apartada (`opencode/adocao-cohere-asr`).** O
//! Whisper segue como padrão do produto até os portões fecharem; este módulo
//! é a primeira fatia do runtime nativo: frontend log-mel + encoder/decoder
//! ONNX int8 via `ort` + decodificação do tokenizador. Timestamps por palavra
//! (cabeça de alinhamento) entram na próxima fatia — por isso a API pública
//! aqui se chama [`CohereNano::transcrever_texto`] e ainda não devolve
//! palavras.
//!
//! Os pesos ONNX int8 (~695 MB) ficam fora do repositório, carregados de uma
//! pasta; nenhum Python no aparelho. A validação de referência está em
//! `docs/insights/2026-12-26-cohere-nano-onnx-masterx-timestamps.md` (5 faixas
//! de estúdio, métrica contra verdade oficial).

#[cfg(not(target_arch = "wasm32"))]
use crate::resample::reamostrar;
use crate::wav::Audio;
#[cfg(not(target_arch = "wasm32"))]
use ort::session::{Session, builder::AutoDevicePolicy};
#[cfg(not(target_arch = "wasm32"))]
use ort::value::TensorRef;
#[cfg(not(target_arch = "wasm32"))]
use rustfft::{FftPlanner, num_complex::Complex32};
use serde::Serialize;
use std::collections::HashSet;
use std::path::Path;
#[cfg(not(target_arch = "wasm32"))]
use std::sync::OnceLock;

/// Taxa de amostragem do modelo (16 kHz mono).
pub const TAXA_MODELO: u32 = 16_000;
/// Janela da FFT (amostras).
const N_FFT: usize = 512;
/// Comprimento da janela de Hann (amostras).
const WIN_LENGTH: usize = 400;
/// Salto entre quadros (10 ms).
const HOP_LENGTH: usize = 160;
/// Bins de frequência da FFT (0..=Nyquist).
const N_FREQ_BINS: usize = N_FFT / 2 + 1;
/// Filtros mel do modelo.
const N_MELS: usize = 128;
/// Deslocamento da janela de 400 dentro da FFT de 512 (centralizada).
const WIN_OFFSET: usize = (N_FFT - WIN_LENGTH) / 2;
/// Atenuação de pré-ênfase (`preemphasis = 0.97`).
const PREEMPHASIS: f32 = 0.97;
/// Piso do log do mel (`2 ** -24`).
const LOG_ZERO_GUARD: f32 = 5.960_464_5e-8;
/// Tamanho máximo de um bloco de áudio (35 s).
const MAX_CHUNK_SAMPLES: usize = 35 * TAXA_MODELO as usize;
/// Janela de busca do ponto silencioso na borda do bloco (5 s).
const BOUNDARY_SEARCH_SAMPLES: usize = 5 * TAXA_MODELO as usize;
/// Janela de energia na escolha da borda (100 ms).
const ENERGY_WINDOW_SAMPLES: usize = 1_600;
/// Vocabulário do decoder.
const VOCAB_SIZE: usize = 16_384;
/// Token de fim de geração (`<|endoftext|>`).
const EOS_TOKEN_ID: u32 = 3;
/// Comprimento máximo da geração (prompt + tokens gerados), como no config.
const MAX_LENGTH: usize = 512;
/// Camadas do decoder do Nano (4 GQA de 4 KV heads, head_dim 128).
const DECODER_LAYERS: usize = 4;
/// Heads do cache de cross-attention do encoder.
const CROSS_HEADS: i64 = 8;
/// Heads KV do self-attention do decoder.
const DECODER_KV_HEADS: i64 = 4;
/// Dimensão por head.
const HEAD_DIM: i64 = 128;
/// Prefixo do prompt `▁ <|startofcontext|> <|startoftranscript|> <|pnc|> <|verbatim|>`.
const PROMPT_PREFIX: [i64; 5] = [13_764, 7, 4, 5, 221];
/// Arquivos esperados na pasta do modelo (pesos fora do repo).
pub const ARQUIVO_ENCODER: &str = "encoder_model_int8.onnx";
pub const ARQUIVO_DECODER: &str = "decoder_model_merged_int8.onnx";
pub const ARQUIVO_TOKENIZER: &str = "tokenizer.json";

/// Idioma do prompt (o app usa pt/en/es).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Idioma {
    Pt,
    En,
    Es,
}

impl Idioma {
    fn token(self) -> i64 {
        match self {
            Self::Pt => 149,
            Self::En => 62,
            Self::Es => 169,
        }
    }
}

/// Resultado provisório da transcrição textual (sem palavras/tempo até a
/// próxima fatia da ADR-0072).
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct TextoCohere {
    pub texto: String,
}

/// Janela de Hann simétrica de 400 pontos (a mesma de
/// `torch.hann_window(400, periodic=False)`).
fn janela_hann() -> &'static [f32] {
    static JANELA: OnceLock<Vec<f32>> = OnceLock::new();
    JANELA.get_or_init(|| {
        (0..WIN_LENGTH)
            .map(|i| {
                let x = std::f64::consts::TAU * i as f64 / (WIN_LENGTH - 1) as f64;
                (0.5 * (1.0 - x.cos())) as f32
            })
            .collect()
    })
}

fn hertz_para_mel(hz: f64) -> f64 {
    const MIN_LOG_HZ: f64 = 1_000.0;
    const MIN_LOG_MEL: f64 = 15.0;
    let logstep = 27.0 / 6.4f64.ln();
    if hz >= MIN_LOG_HZ {
        MIN_LOG_MEL + (hz / MIN_LOG_HZ).ln() * logstep
    } else {
        3.0 * hz / 200.0
    }
}

fn mel_para_hertz(mel: f64) -> f64 {
    const MIN_LOG_HZ: f64 = 1_000.0;
    const MIN_LOG_MEL: f64 = 15.0;
    let logstep = 6.4f64.ln() / 27.0;
    if mel >= MIN_LOG_MEL {
        MIN_LOG_HZ * (logstep * (mel - MIN_LOG_MEL)).exp()
    } else {
        200.0 * mel / 3.0
    }
}

/// Banco de filtros mel Slaney (128 × 257), em ordem `mel × freq`, igual ao
/// `mel_filter_bank(norm="slaney", mel_scale="slaney")` do transformers.
fn filtros_mel() -> &'static [f32] {
    static FILTROS: OnceLock<Vec<f32>> = OnceLock::new();
    FILTROS.get_or_init(|| {
        let mel_min = hertz_para_mel(0.0);
        let mel_max = hertz_para_mel(TAXA_MODELO as f64 / 2.0);
        let mut filtros_freq = Vec::with_capacity(N_MELS + 2);
        for i in 0..N_MELS + 2 {
            let mel = mel_min + (mel_max - mel_min) * i as f64 / (N_MELS + 1) as f64;
            filtros_freq.push(mel_para_hertz(mel));
        }
        let fft_freqs: Vec<f64> = (0..N_FREQ_BINS)
            .map(|i| (TAXA_MODELO as f64 / 2.0) * i as f64 / (N_FREQ_BINS - 1) as f64)
            .collect();
        let mut out = vec![0.0f32; N_MELS * N_FREQ_BINS];
        for m in 0..N_MELS {
            let (esq, centro, dir) = (filtros_freq[m], filtros_freq[m + 1], filtros_freq[m + 2]);
            let enorm = 2.0 / (dir - esq);
            for (f, &hz) in fft_freqs.iter().enumerate() {
                let peso = if hz >= esq && hz <= centro {
                    (hz - esq) / (centro - esq)
                } else if hz > centro && hz <= dir {
                    (dir - hz) / (dir - centro)
                } else {
                    0.0
                };
                out[m * N_FREQ_BINS + f] = (peso * enorm) as f32;
            }
        }
        out
    })
}

/// Extrai o log-mel normalizado de um bloco mono 16 kHz no formato `[T, 128]`
/// (time-major, como o `input_features` do encoder). Devolve também os quadros
/// válidos (`N / hop`), que mascaram o último quadro da STFT centralizada.
///
/// O dither determinístico de 1e-5 do PyTorch fica desligado nesta fatia (a
/// paridade de texto nas 5 faixas é o portão; ver o insight da ADR-0072).
pub fn extrair_caracteristicas(amostras: &[f32]) -> Result<(Vec<f32>, usize), String> {
    if amostras.is_empty() {
        return Err("áudio vazio".to_owned());
    }
    let validos = amostras.len() / HOP_LENGTH;
    if validos < 2 {
        return Err("áudio curto demais (menos de 20 ms)".to_owned());
    }
    let n = amostras.len();
    let total_quadros = 1 + n / HOP_LENGTH;
    let mut pre = vec![0.0f32; n];
    pre[0] = amostras[0];
    for i in 1..n {
        pre[i] = amostras[i] - PREEMPHASIS * amostras[i - 1];
    }
    let janela = janela_hann();
    let mel = filtros_mel();
    let mut planner = FftPlanner::<f32>::new();
    let fft = planner.plan_fft_forward(N_FFT);
    let mut quadro = vec![Complex32::new(0.0, 0.0); N_FFT];
    let mut potencia = vec![0.0f32; N_FREQ_BINS];
    let mut feats = vec![0.0f32; total_quadros * N_MELS];
    for t in 0..total_quadros {
        let inicio = (t * HOP_LENGTH) as isize - (N_FFT / 2) as isize;
        for (k, slot) in quadro.iter_mut().enumerate() {
            let idx = inicio + k as isize;
            let v = if idx >= 0 && (idx as usize) < n {
                pre[idx as usize]
            } else {
                0.0
            };
            let w = if (WIN_OFFSET..WIN_OFFSET + WIN_LENGTH).contains(&k) {
                janela[k - WIN_OFFSET]
            } else {
                0.0
            };
            *slot = Complex32::new(v * w, 0.0);
        }
        fft.process(&mut quadro);
        for (b, slot) in potencia.iter_mut().enumerate() {
            *slot = quadro[b].norm_sqr();
        }
        let base = t * N_MELS;
        for m in 0..N_MELS {
            let linha = &mel[m * N_FREQ_BINS..(m + 1) * N_FREQ_BINS];
            let mut soma = 0.0f32;
            for b in 0..N_FREQ_BINS {
                soma += linha[b] * potencia[b];
            }
            feats[base + m] = (soma + LOG_ZERO_GUARD).ln();
        }
    }
    for m in 0..N_MELS {
        let mut soma = 0.0f32;
        for t in 0..validos {
            soma += feats[t * N_MELS + m];
        }
        let media = soma / validos as f32;
        let mut var = 0.0f32;
        for t in 0..validos {
            let d = feats[t * N_MELS + m] - media;
            var += d * d;
        }
        let desvio = (var / (validos - 1) as f32).sqrt() + 1e-5;
        for t in 0..total_quadros {
            let idx = t * N_MELS + m;
            feats[idx] = if t < validos {
                (feats[idx] - media) / desvio
            } else {
                0.0
            };
        }
    }
    Ok((feats, validos))
}

/// Divide o áudio em blocos de até 35 s, cortando no ponto de menor energia
/// nos últimos 5 s do bloco (mesma regra do `chunks()` da conversão de
/// referência). Devolve intervalos `[inicio, fim)` em amostras.
fn dividir_blocos(amostras: &[f32]) -> Vec<(usize, usize)> {
    let total = amostras.len();
    let mut blocos = Vec::new();
    let mut inicio = 0usize;
    while inicio < total {
        let mut fim = (inicio + MAX_CHUNK_SAMPLES).min(total);
        if fim < total {
            let busca_inicio = inicio.max(fim.saturating_sub(BOUNDARY_SEARCH_SAMPLES));
            let mut melhor: Option<usize> = None;
            let mut menor_energia = f64::INFINITY;
            let mut off = busca_inicio;
            while off + ENERGY_WINDOW_SAMPLES < fim {
                let mut e = 0.0f64;
                for &v in &amostras[off..off + ENERGY_WINDOW_SAMPLES] {
                    e += (v as f64) * (v as f64);
                }
                if e < menor_energia {
                    menor_energia = e;
                    melhor = Some(off);
                }
                off += ENERGY_WINDOW_SAMPLES;
            }
            fim = melhor.unwrap_or((busca_inicio + fim) / 2);
        }
        blocos.push((inicio, fim));
        inicio = fim;
    }
    blocos
}

/// Decodificador mínimo do `tokenizer.json` (vocabulário BPE + decoder
/// `Replace ▁→espaço`, `ByteFallback`, `Fuse`, `Strip` do `tokenizers`).
struct Decodificador {
    id_para_token: Vec<String>,
    especiais: HashSet<u32>,
}

impl Decodificador {
    fn carregar(caminho: &Path) -> Result<Self, String> {
        let texto = std::fs::read_to_string(caminho)
            .map_err(|e| format!("ler tokenizer {}: {e}", caminho.display()))?;
        Self::de_json(&texto)
    }

    fn de_json(texto: &str) -> Result<Self, String> {
        let valor: serde_json::Value =
            serde_json::from_str(texto).map_err(|e| format!("tokenizer JSON inválido: {e}"))?;
        let vocab = valor
            .get("model")
            .and_then(|m| m.get("vocab"))
            .and_then(|v| v.as_object())
            .ok_or("tokenizer sem model.vocab")?;
        let mut max_id = 0usize;
        for id in vocab.values() {
            let n = id.as_u64().ok_or("id de token inválido")? as usize;
            max_id = max_id.max(n);
        }
        let mut id_para_token = vec![String::new(); max_id + 1];
        for (token, id) in vocab {
            let n = id.as_u64().ok_or("id de token inválido")? as usize;
            id_para_token[n] = token.clone();
        }
        let mut especiais = HashSet::new();
        if let Some(added) = valor.get("added_tokens").and_then(|a| a.as_array()) {
            for item in added {
                let id = item.get("id").and_then(|x| x.as_u64()).unwrap_or(0) as usize;
                if id >= id_para_token.len() {
                    id_para_token.resize(id + 1, String::new());
                }
                if id_para_token[id].is_empty() {
                    id_para_token[id] = item
                        .get("content")
                        .and_then(|x| x.as_str())
                        .unwrap_or("")
                        .to_owned();
                }
                if item
                    .get("special")
                    .and_then(|x| x.as_bool())
                    .unwrap_or(false)
                {
                    especiais.insert(id as u32);
                }
            }
        }
        Ok(Self {
            id_para_token,
            especiais,
        })
    }

    fn decodificar(&self, ids: &[u32]) -> String {
        let mut bytes: Vec<u8> = Vec::new();
        for &id in ids {
            if self.especiais.contains(&id) {
                continue;
            }
            let Some(token) = self.id_para_token.get(id as usize) else {
                continue;
            };
            if let Some(hex) = token.strip_prefix("<0x").and_then(|s| s.strip_suffix('>')) {
                if let Ok(byte) = u8::from_str_radix(hex, 16) {
                    bytes.push(byte);
                    continue;
                }
            }
            let trocado = token.replace('▁', " ");
            bytes.extend_from_slice(trocado.as_bytes());
        }
        String::from_utf8_lossy(&bytes).trim_matches(' ').to_owned()
    }
}

/// Sessões ONNX do Cohere Nano (encoder int8 + decoder int8) e decodificador.
#[cfg(not(target_arch = "wasm32"))]
pub struct CohereNano {
    encoder: Session,
    decoder: Session,
    decodificador: Decodificador,
}

#[cfg(not(target_arch = "wasm32"))]
fn abrir_sessao(caminho: &Path) -> Result<Session, String> {
    if !caminho.is_file() {
        return Err(format!(
            "modelo Cohere ausente em {} — baixe os arquivos do MANIFEST para a pasta",
            caminho.display()
        ));
    }
    let ambiente = crate::onnx::ambiente()?;
    Session::builder(ambiente)
        .map_err(|e| format!("Cohere ONNX: {e}"))?
        .with_intra_threads(4)
        .map_err(|e| format!("Cohere ONNX threads: {e}"))?
        .with_auto_device(AutoDevicePolicy::PreferCPU)
        .map_err(|e| format!("Cohere ONNX device: {e}"))?
        .with_execution_providers([ort::ep::CPU::default().with_arena_allocator(false).build()])
        .map_err(|e| format!("Cohere ONNX CPU: {e}"))?
        .with_memory_pattern(false)
        .map_err(|e| format!("Cohere ONNX memória: {e}"))?
        .commit_from_file(caminho)
        .map_err(|e| format!("carregar {}: {e}", caminho.display()))
}

#[cfg(not(target_arch = "wasm32"))]
impl CohereNano {
    /// Carrega encoder/decoder int8 e tokenizador de uma pasta com os pesos
    /// baixados da origem (fora do repositório).
    pub fn carregar(diretorio: &Path) -> Result<Self, String> {
        let encoder = abrir_sessao(&diretorio.join(ARQUIVO_ENCODER))?;
        let decoder = abrir_sessao(&diretorio.join(ARQUIVO_DECODER))?;
        let decodificador = Decodificador::carregar(&diretorio.join(ARQUIVO_TOKENIZER))?;
        Ok(Self {
            encoder,
            decoder,
            decodificador,
        })
    }

    /// Transcreve o áudio em texto (sem timestamps por palavra ainda — a
    /// cabeça de alinhamento entra na fatia seguinte da ADR-0072).
    pub fn transcrever_texto(
        &mut self,
        audio: &Audio,
        idioma: Idioma,
    ) -> Result<TextoCohere, String> {
        if audio.amostras.is_empty() || audio.taxa == 0 {
            return Err("áudio vazio ou taxa inválida".to_owned());
        }
        let mono = reamostrar(&audio.amostras, audio.taxa, TAXA_MODELO);
        if mono.len() < 2 * HOP_LENGTH {
            return Err("áudio curto demais para transcrição".to_owned());
        }
        let mut textos = Vec::new();
        for (inicio, fim) in dividir_blocos(&mono) {
            let texto = self.transcrever_bloco(&mono[inicio..fim], idioma)?;
            if !texto.is_empty() {
                textos.push(texto);
            }
        }
        Ok(TextoCohere {
            texto: textos.join(" "),
        })
    }

    fn transcrever_bloco(&mut self, amostras: &[f32], idioma: Idioma) -> Result<String, String> {
        let (feats, validos) = extrair_caracteristicas(amostras)?;
        let quadros = feats.len() / N_MELS;
        let erro = |e: ort::Error| format!("Cohere ONNX: {e}");

        let feat_t = TensorRef::from_array_view((
            vec![1i64, quadros as i64, N_MELS as i64],
            feats.as_slice(),
        ))
        .map_err(erro)?;
        let tamanho = [validos as i64];
        let len_t = TensorRef::from_array_view((vec![1i64], tamanho.as_slice())).map_err(erro)?;
        let saida_enc = self
            .encoder
            .run(ort::inputs![
                "input_features" => feat_t,
                "input_lengths" => len_t
            ])
            .map_err(|e| format!("Cohere encoder: {e}"))?;
        let (dims_enc, _) = saida_enc["last_hidden_state"]
            .try_extract_tensor::<f32>()
            .map_err(|e| format!("Cohere encoder saída: {e}"))?;
        if dims_enc.len() != 3 {
            return Err(format!(
                "Cohere encoder: last_hidden_state com forma inesperada {:?}",
                dims_enc
            ));
        }
        let enc_quadros = dims_enc[1] as usize;
        let mut cross_k: Vec<Vec<f32>> = Vec::with_capacity(DECODER_LAYERS);
        let mut cross_v: Vec<Vec<f32>> = Vec::with_capacity(DECODER_LAYERS);
        for i in 0..DECODER_LAYERS {
            for (sufixo, destino) in [("key", &mut cross_k), ("value", &mut cross_v)] {
                let nome = format!("cross_attn.{i}.encoder.{sufixo}");
                let (dims, dados) = saida_enc[nome.as_str()]
                    .try_extract_tensor::<f32>()
                    .map_err(|e| format!("Cohere encoder {nome}: {e}"))?;
                if dims.len() != 4
                    || dims[1] != CROSS_HEADS
                    || dims[2] as usize != enc_quadros
                    || dims[3] != HEAD_DIM
                {
                    return Err(format!("Cohere encoder {nome}: forma inesperada {dims:?}"));
                }
                destino.push(dados.to_vec());
            }
        }
        drop(saida_enc);

        let mut validos_enc = validos;
        for _ in 0..3 {
            validos_enc = (validos_enc - 1) / 2 + 1;
        }
        let validos_enc = validos_enc.min(enc_quadros);
        let mut cross_bias = vec![0.0f32; enc_quadros];
        for valor in &mut cross_bias[validos_enc..] {
            *valor = -1.0e4;
        }

        let prompt_len = PROMPT_PREFIX.len() + 1;
        let mut tokens: Vec<i64> = PROMPT_PREFIX.to_vec();
        tokens.push(idioma.token());
        let mut posicao = 0i64;
        let mut passado = 0usize;
        let mut past_k: Vec<Vec<f32>> = vec![Vec::new(); DECODER_LAYERS];
        let mut past_v: Vec<Vec<f32>> = vec![Vec::new(); DECODER_LAYERS];
        let mut gerados: Vec<u32> = Vec::new();
        let max_novos = MAX_LENGTH - prompt_len;

        loop {
            let seq = tokens.len();
            let ids: Vec<i64> = tokens.clone();
            let posicoes: Vec<i64> = (posicao..posicao + seq as i64).collect();
            let (melhor_id, novo_k, novo_v) = {
                let ids_t = TensorRef::from_array_view((vec![1i64, seq as i64], ids.as_slice()))
                    .map_err(erro)?;
                let pos_t =
                    TensorRef::from_array_view((vec![1i64, seq as i64], posicoes.as_slice()))
                        .map_err(erro)?;
                let bias_t = TensorRef::from_array_view((
                    vec![1i64, 1, 1, enc_quadros as i64],
                    cross_bias.as_slice(),
                ))
                .map_err(erro)?;
                let mut entradas = ort::inputs![
                    "input_ids" => ids_t,
                    "position_ids" => pos_t,
                    "cross_bias" => bias_t
                ];
                for i in 0..DECODER_LAYERS {
                    let ck = TensorRef::from_array_view((
                        vec![1i64, CROSS_HEADS, enc_quadros as i64, HEAD_DIM],
                        cross_k[i].as_slice(),
                    ))
                    .map_err(erro)?;
                    entradas.push((format!("cross_attn.{i}.encoder.key").into(), ck.into()));
                    let cv = TensorRef::from_array_view((
                        vec![1i64, CROSS_HEADS, enc_quadros as i64, HEAD_DIM],
                        cross_v[i].as_slice(),
                    ))
                    .map_err(erro)?;
                    entradas.push((format!("cross_attn.{i}.encoder.value").into(), cv.into()));
                    let pk = TensorRef::from_array_view((
                        vec![1i64, DECODER_KV_HEADS, passado as i64, HEAD_DIM],
                        past_k[i].as_slice(),
                    ))
                    .map_err(erro)?;
                    entradas.push((format!("past_key_values.{i}.decoder.key").into(), pk.into()));
                    let pv = TensorRef::from_array_view((
                        vec![1i64, DECODER_KV_HEADS, passado as i64, HEAD_DIM],
                        past_v[i].as_slice(),
                    ))
                    .map_err(erro)?;
                    entradas.push((
                        format!("past_key_values.{i}.decoder.value").into(),
                        pv.into(),
                    ));
                }
                let saida = self
                    .decoder
                    .run(entradas)
                    .map_err(|e| format!("Cohere decoder: {e}"))?;
                let (dims_log, dados_log) = saida["logits"]
                    .try_extract_tensor::<f32>()
                    .map_err(|e| format!("Cohere decoder logits: {e}"))?;
                if dims_log.last() != Some(&(VOCAB_SIZE as i64)) || dados_log.len() < VOCAB_SIZE {
                    return Err(format!(
                        "Cohere decoder: logits com forma inesperada {dims_log:?}"
                    ));
                }
                let ultimos = &dados_log[dados_log.len() - VOCAB_SIZE..];
                let mut melhor = 0usize;
                let mut melhor_valor = f32::NEG_INFINITY;
                for (i, &v) in ultimos.iter().enumerate() {
                    if v > melhor_valor {
                        melhor_valor = v;
                        melhor = i;
                    }
                }
                let mut nk = Vec::with_capacity(DECODER_LAYERS);
                let mut nv = Vec::with_capacity(DECODER_LAYERS);
                for i in 0..DECODER_LAYERS {
                    let nome_k = format!("present.{i}.decoder.key");
                    let (_, dk) = saida[nome_k.as_str()]
                        .try_extract_tensor::<f32>()
                        .map_err(|e| format!("Cohere decoder {nome_k}: {e}"))?;
                    nk.push(dk.to_vec());
                    let nome_v = format!("present.{i}.decoder.value");
                    let (_, dv) = saida[nome_v.as_str()]
                        .try_extract_tensor::<f32>()
                        .map_err(|e| format!("Cohere decoder {nome_v}: {e}"))?;
                    nv.push(dv.to_vec());
                }
                (melhor as u32, nk, nv)
            };
            if melhor_id == EOS_TOKEN_ID {
                break;
            }
            gerados.push(melhor_id);
            if gerados.len() >= max_novos {
                break;
            }
            posicao += seq as i64;
            passado += seq;
            past_k = novo_k;
            past_v = novo_v;
            tokens = vec![melhor_id as i64];
        }
        Ok(self.decodificador.decodificar(&gerados))
    }
}

#[cfg(target_arch = "wasm32")]
impl CohereNano {
    pub fn carregar(_diretorio: &Path) -> Result<Self, String> {
        Err("transcrição Cohere indisponível no alvo web".to_owned())
    }

    pub fn transcrever_texto(
        &mut self,
        _audio: &Audio,
        _idioma: Idioma,
    ) -> Result<TextoCohere, String> {
        Err("transcrição Cohere indisponível no alvo web".to_owned())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn janela_e_filtros_tem_a_forma_do_modelo() {
        let janela = janela_hann();
        assert_eq!(janela.len(), WIN_LENGTH);
        assert!(janela[0].abs() < 1e-7);
        assert!((janela[WIN_LENGTH / 2] - 1.0).abs() < 1e-3);
        let mel = filtros_mel();
        assert_eq!(mel.len(), N_MELS * N_FREQ_BINS);
        for m in 0..N_MELS {
            let linha = &mel[m * N_FREQ_BINS..(m + 1) * N_FREQ_BINS];
            assert!(linha.iter().any(|&v| v > 0.0), "filtro mel {m} vazio");
        }
    }

    #[test]
    fn blocos_de_35s_cobrem_o_audio_sem_buraco() {
        let amostras = vec![0.01f32; 1_200_000];
        let blocos = dividir_blocos(&amostras);
        assert!(blocos.len() >= 2);
        assert_eq!(blocos[0].0, 0);
        assert_eq!(blocos.last().unwrap().1, amostras.len());
        for par in blocos.windows(2) {
            assert_eq!(par[0].1, par[1].0);
        }
        assert!(
            blocos
                .iter()
                .all(|(i, f)| f > i && f - i <= MAX_CHUNK_SAMPLES)
        );
    }

    #[test]
    fn decodificador_entende_peca_byte_e_ignora_especial() {
        let json = r#"{
            "model": {"vocab": {"▁Ol": 0, "a": 1, "▁é": 2, "b": 3, "<0xC3>": 4, "<0xA9>": 5, "<|eos|>": 6}},
            "added_tokens": [{"id": 6, "content": "<|eos|>", "special": true}]
        }"#;
        let d = Decodificador::de_json(json).expect("tokenizer de teste");
        assert_eq!(d.decodificar(&[0, 1]), "Ola");
        assert_eq!(d.decodificar(&[2]), "é");
        // byte fallback: 0xC3 0xA9 = 'é' em UTF-8
        assert_eq!(d.decodificar(&[0, 4, 5]), "Olé");
        assert_eq!(d.decodificar(&[6, 0, 1]), "Ola");
    }

    /// Prova manual do runtime com os pesos ONNX e áudios fora do repositório.
    #[test]
    #[ignore = "precisa dos pesos ONNX e áudios fora do repositório (COHERE_NANO_DIR/COHERE_AUDIO_DIR)"]
    fn transcreve_audio_externo() {
        let dir = std::env::var("COHERE_NANO_DIR").expect("COHERE_NANO_DIR");
        let audio_dir = std::env::var("COHERE_AUDIO_DIR").expect("COHERE_AUDIO_DIR");
        let mut motor = CohereNano::carregar(Path::new(&dir)).expect("carregar Cohere Nano");
        let mut caminhos: Vec<std::path::PathBuf> = std::fs::read_dir(&audio_dir)
            .expect("ler pasta de áudio")
            .filter_map(|e| e.ok().map(|e| e.path()))
            .filter(|p| p.extension().and_then(|s| s.to_str()) == Some("wav"))
            .collect();
        caminhos.sort();
        for caminho in caminhos {
            let audio = crate::decode::abrir(&caminho).expect("abrir áudio");
            let t0 = std::time::Instant::now();
            let resultado = motor
                .transcrever_texto(&audio, Idioma::Pt)
                .expect("transcrever");
            let nome = caminho.file_stem().unwrap().to_string_lossy().into_owned();
            println!("=== {nome} ({} s)", t0.elapsed().as_secs_f32());
            println!("{}", resultado.texto);
        }
    }
}
