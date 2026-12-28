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
use crate::aderencia::PalavraAsr;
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
#[cfg(not(target_arch = "wasm32"))]
use unicode_general_category::{GeneralCategory, get_general_category};
#[cfg(not(target_arch = "wasm32"))]
use unicode_normalization::UnicodeNormalization;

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
/// Amplitude do dither de ruído branco determinístico (`dither = 1e-5`).
const DITHER: f32 = 1e-5;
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
/// Subsampling do encoder (80 ms por quadro do timestamp; 8 quadros de 10 ms).
const SUBSAMPLING_FACTOR: usize = 8;
/// Janela (quadros) do refinamento de fronteira de palavra.
const WORD_BOUNDARY_WINDOW_FRAMES: f64 = 48.0;
/// Penalidade de distância do âncora CTC no refinamento de fronteira.
const WORD_BOUNDARY_PENALTY: f64 = 0.05;
/// Duração mínima de uma palavra, em quadros de 10 ms.
const WORD_BOUNDARY_MIN_DURATION_FRAMES: usize = 6;
/// Hop do espectrograma em segundos (160 amostras a 16 kHz = 10 ms).
const HOP_SECONDS: f32 = HOP_LENGTH as f32 / TAXA_MODELO as f32;
/// Token de fim de geração (`<|endoftext|>`).
const EOS_TOKEN_ID: u32 = 3;
/// Comprimento máximo da geração (prompt + tokens gerados), como no config.
const MAX_LENGTH: usize = 512;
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
pub const ARQUIVO_ALINHAMENTO: &str = "alignment_head.onnx";
pub const ARQUIVO_TOKENIZER: &str = "tokenizer.json";
/// Dimensões do modelo (camadas do decoder e largura do encoder).
pub const ARQUIVO_CONFIG: &str = "config.json";
pub const ARQUIVO_TOKENIZER_ALINHAMENTO: &str = "alignment_tokenizer/tokenizer.json";
/// Repositório público onde os artefatos derivados foram publicados (decisão
/// do dono em 2026-12-26), sob Apache-2.0, com proveniência e hashes.
pub const REPO_PESOS: &str = "jefersonlop3s/kentron-cohere-transcribe-2.0-nano-onnx";
/// Revisão pinada do repositório (todo arquivo é baixado por esta revisão).
pub const REVISAO_PESOS: &str = "1a81453dff35b4caac3d609d4dfaccada5b70dd9";

/// Um arquivo do conjunto ONNX int8 do Cohere Nano (nome relativo à pasta do
/// modelo, sha256 e tamanho exato), a mesma verdade do `models/MANIFEST.toml`.
#[derive(Debug, Clone, Copy)]
pub struct ArquivoCohere {
    pub nome: &'static str,
    pub sha256: &'static str,
    pub bytes: u64,
}

/// Os oito arquivos que o runtime baixa e confere antes de transcrever: tudo o
/// que [`CohereNano::carregar`] lê.
pub const ARQUIVOS: [ArquivoCohere; 8] = [
    ArquivoCohere {
        nome: ARQUIVO_CONFIG,
        sha256: "257e3681520efc671c34dc065cb04efdb93cb0688ace7654ea2662e5ee506d95",
        bytes: 1_936,
    },
    ArquivoCohere {
        nome: ARQUIVO_ENCODER,
        sha256: "c0fb56eac060dc3a79bf6521eed95fb2ca47ab6400a9b30b4c9a322fe181da60",
        bytes: 1_654_637,
    },
    ArquivoCohere {
        nome: "encoder_model_int8.onnx_data",
        sha256: "058aae3ee693e8ad2bcf0bd30bc1cb2310c47517ca9377229ce1675641b3657f",
        bytes: 496_539_648,
    },
    ArquivoCohere {
        nome: ARQUIVO_DECODER,
        sha256: "82203c04bc1327ca01727366b31bf9ce1c1db339039382538de178009950d42a",
        bytes: 564_381,
    },
    ArquivoCohere {
        nome: "decoder_model_merged_int8.onnx_data",
        sha256: "55036fc206fad17e8b4b9f40072d384c148610f4b4e80a40bc3ebaeb9add1b2e",
        bytes: 142_659_584,
    },
    ArquivoCohere {
        nome: ARQUIVO_ALINHAMENTO,
        sha256: "2bea280af6efca573bad38a1095022d1e83e99b5ed0d7c946f01363038524283",
        bytes: 53_836_550,
    },
    ArquivoCohere {
        nome: ARQUIVO_TOKENIZER,
        sha256: "e1d0e811976d86979b8d4320d26b52c626b45588b1d9bb39846613bdb054fee5",
        bytes: 1_816_684,
    },
    ArquivoCohere {
        nome: ARQUIVO_TOKENIZER_ALINHAMENTO,
        sha256: "f8cc0473d6eddf38289a2084c3a12bbf211911ff95819fe5f3ee43c113bb1587",
        bytes: 1_639_617,
    },
];

/// URL de download de um arquivo do conjunto, na revisão pinada do HF.
#[must_use]
pub fn url_arquivo(nome: &str) -> String {
    format!("https://huggingface.co/{REPO_PESOS}/resolve/{REVISAO_PESOS}/{nome}")
}

/// Conjunto opcional **Cohere Transcribe 2.0 (2B)** para desktop (ADR-0072):
/// encoder int8 do Masterx com duas saídas extras (`timestamp_hidden` da
/// camada 8 e `boundary_hidden` da camada 24), decoder int8 do Masterx,
/// cabeça de alinhamento exportada por nós do oficial e tokenizadores
/// oficiais. Repositório público próprio, revisão pinada, Apache-2.0.
pub const REPO_PESOS_2B: &str = "jefersonlop3s/kentron-cohere-transcribe-2.0-onnx";
pub const REVISAO_PESOS_2B: &str = "983209444f55a4858eb7e6fd99b48a92219ba639";

pub const ARQUIVOS_2B: [ArquivoCohere; 8] = [
    ArquivoCohere {
        nome: ARQUIVO_CONFIG,
        sha256: "ef82fbeab78cb16d616784ca68a0b718c1fefde75bb22de1703fb7a9fa006a68",
        bytes: 1_938,
    },
    ArquivoCohere {
        nome: ARQUIVO_ENCODER,
        sha256: "014797590f73c58327ea975632eef13c78ad9147256fa64f4ace1e17a78449a2",
        bytes: 3_456_725,
    },
    ArquivoCohere {
        nome: "encoder_model_int8.onnx_data",
        sha256: "0b7bc99e96c8d9cd1e338a0b98ade3255e6e9ad341d185c5d409e90a90631ca6",
        bytes: 2_705_631_232,
    },
    ArquivoCohere {
        nome: ARQUIVO_DECODER,
        sha256: "85e9c0b29bd4a643c01768fdba48eb03a6d1702930913cadd437e617b7bafdfb",
        bytes: 1_039_868,
    },
    ArquivoCohere {
        nome: "decoder_model_merged_int8.onnx_data",
        sha256: "43543310a7fc2dbf31b609c77975e75feeae5fdde45bfe67f8270397a21c73fa",
        bytes: 201_428_992,
    },
    ArquivoCohere {
        nome: ARQUIVO_ALINHAMENTO,
        sha256: "763a15c817022e72e78bec518d1ffd38ce305098d219236054c937c08cdb1a0b",
        bytes: 85_018_212,
    },
    ArquivoCohere {
        nome: ARQUIVO_TOKENIZER,
        sha256: "e1d0e811976d86979b8d4320d26b52c626b45588b1d9bb39846613bdb054fee5",
        bytes: 1_816_684,
    },
    ArquivoCohere {
        nome: ARQUIVO_TOKENIZER_ALINHAMENTO,
        sha256: "f8cc0473d6eddf38289a2084c3a12bbf211911ff95819fe5f3ee43c113bb1587",
        bytes: 1_639_617,
    },
];

/// URL de download de um arquivo do conjunto 2B, na revisão pinada do HF.
#[must_use]
pub fn url_arquivo_2b(nome: &str) -> String {
    format!("https://huggingface.co/{REPO_PESOS_2B}/resolve/{REVISAO_PESOS_2B}/{nome}")
}

/// Idioma do prompt (`pt`, `en`, `es` ou `auto`).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Idioma {
    Pt,
    En,
    Es,
    /// Detecção automática (prompt `<|unklang|>`, token 21 do config oficial).
    Auto,
}

impl Idioma {
    fn token(self) -> i64 {
        match self {
            Self::Pt => 149,
            Self::En => 62,
            Self::Es => 169,
            Self::Auto => 21,
        }
    }
}

/// Resultado da transcrição com palavras e tempo (início/fim em segundos).
#[derive(Debug, Clone, Serialize)]
pub struct TranscricaoCohere {
    pub texto: String,
    pub palavras: Vec<PalavraAsr>,
    /// Avisos do alinhador (ex.: refinamento de fronteira caiu nas âncoras CTC).
    pub avisos: Vec<String>,
}

/// Pausa que encerra um verso: o fôlego de quem canta.
const PAUSA_DE_VERSO_S: f32 = 0.5;
/// Pausa que separa estrofes, com uma linha em branco.
const PAUSA_DE_ESTROFE_S: f32 = 4.0;
/// Palavras que um verso aceita antes de quebrar na vírgula, e no máximo.
const VERSO_CHEIO: usize = 6;
const VERSO_MAXIMO: usize = 10;

/// O texto transcrito em versos, pelas pausas e pela pontuação. Sem quebra, a
/// letra chegava num parágrafo só e a cifra saía numa linha de mil letras.
///
/// Só quebra quando há um tempo para cada palavra do texto; senão o devolve como
/// veio, para nenhuma palavra se perder nem mudar.
#[must_use]
pub fn em_versos(texto: &str, palavras: &[PalavraAsr]) -> String {
    let termos: Vec<&str> = texto.split_whitespace().collect();
    if termos.len() != palavras.len() {
        return texto.to_owned();
    }
    let mut saida = String::new();
    let mut no_verso = 0usize;
    for (i, termo) in termos.iter().enumerate() {
        saida.push_str(termo);
        no_verso += 1;
        let Some(seguinte) = palavras.get(i + 1) else {
            break;
        };
        let pausa = seguinte.inicio_s - palavras[i].fim_s;
        let fecha = termo.ends_with(['.', '!', '?', '…']);
        let meia = termo.ends_with([',', ';', ':']);
        if pausa >= PAUSA_DE_ESTROFE_S {
            saida.push_str("\n\n");
            no_verso = 0;
        } else if (no_verso >= 2 && (fecha || pausa >= PAUSA_DE_VERSO_S))
            || (no_verso >= VERSO_CHEIO && meia)
            || no_verso >= VERSO_MAXIMO
        {
            saida.push('\n');
            no_verso = 0;
        } else {
            saida.push(' ');
        }
    }
    saida
}

/// Resultado provisório só-texto (mantido para comparação com a fatia anterior).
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

/// MT19937 do PyTorch (`at::mt19937_engine`) — a mesma sequência de
/// `torch.Generator().manual_seed(seed)` no CPU.
struct Mt19937 {
    estado: [u32; 624],
    esquerda: usize,
    proximo: usize,
}

impl Mt19937 {
    fn novo(seed: u64) -> Self {
        let mut estado = [0u32; 624];
        estado[0] = seed as u32;
        for j in 1..624 {
            estado[j] = 1_812_433_253u32
                .wrapping_mul(estado[j - 1] ^ (estado[j - 1] >> 30))
                .wrapping_add(j as u32);
        }
        Self {
            estado,
            esquerda: 1,
            proximo: 0,
        }
    }

    fn girar(&mut self) {
        for j in 0..227 {
            let u = (self.estado[j] & 0x8000_0000) | (self.estado[j + 1] & 0x7fff_ffff);
            let mut v = u >> 1;
            if self.estado[j + 1] & 1 != 0 {
                v ^= 0x9908_b0df;
            }
            self.estado[j] = self.estado[j + 397] ^ v;
        }
        for j in 227..623 {
            let u = (self.estado[j] & 0x8000_0000) | (self.estado[j + 1] & 0x7fff_ffff);
            let mut v = u >> 1;
            if self.estado[j + 1] & 1 != 0 {
                v ^= 0x9908_b0df;
            }
            self.estado[j] = self.estado[j - 227] ^ v;
        }
        let u = (self.estado[623] & 0x8000_0000) | (self.estado[0] & 0x7fff_ffff);
        let mut v = u >> 1;
        if self.estado[0] & 1 != 0 {
            v ^= 0x9908_b0df;
        }
        self.estado[623] = self.estado[396] ^ v;
        self.esquerda = 624;
        self.proximo = 0;
    }

    fn proximo_u32(&mut self) -> u32 {
        self.esquerda -= 1;
        if self.esquerda == 0 {
            self.girar();
        }
        let mut y = self.estado[self.proximo];
        self.proximo += 1;
        y ^= y >> 11;
        y ^= (y << 7) & 0x9d2c_5680;
        y ^= (y << 15) & 0xefc6_0000;
        y ^= y >> 18;
        y
    }
}

/// `torch.randn(n, generator=torch.Generator().manual_seed(n))` no CPU de
/// ponto flutuante, com a mesma Box-Muller em blocos de 16 do PyTorch.
///
/// Porta fiel de `at::native::templates::cpu::normal_fill<float>` (macOS
/// arm64 usa a especialização escalar, sem AVX2) + `uniform_real<float>` +
/// `NormalFill16`: os 24 bits de cada `random()` viram uniforme `[0, 1)`;
/// `u1 = 1 - data[j]`, `u2 = data[j+8]`; a cauda redesenha os últimos 16.
fn preencher_normal_pytorch(n: usize, seed: u64, saida: &mut [f32]) {
    assert!(n >= 16, "normal_fill exige ao menos 16 amostras");
    assert_eq!(saida.len(), n, "saída no tamanho pedido");
    let mut gerador = Mt19937::novo(seed);
    const MASCARA: u32 = (1 << 24) - 1;
    const DIVISOR: f32 = 1.0 / (1u32 << 24) as f32;
    let preencher = |gerador: &mut Mt19937, buf: &mut [f32]| {
        for valor in buf.iter_mut() {
            *valor = (gerador.proximo_u32() & MASCARA) as f32 * DIVISOR;
        }
    };
    preencher(&mut gerador, saida);
    let caixa = |buf: &mut [f32]| {
        let mut out = [0.0f32; 16];
        for j in 0..8 {
            let u1 = 1.0f32 - buf[j];
            let u2 = buf[j + 8];
            let raio = (-2.0f32 * u1.ln()).sqrt();
            let theta = (2.0f64 * std::f64::consts::PI * f64::from(u2)) as f32;
            out[j] = raio * theta.cos();
            out[j + 8] = raio * theta.sin();
        }
        buf.copy_from_slice(&out);
    };
    let mut i = 0usize;
    while i + 16 <= n {
        caixa(&mut saida[i..i + 16]);
        i += 16;
    }
    if n % 16 != 0 {
        let off = n - 16;
        preencher(&mut gerador, &mut saida[off..]);
        caixa(&mut saida[off..]);
    }
}

/// O dither determinístico do frontend de referência: ruído branco normal
/// com semente = quantidade de amostras do bloco, amplitude `1e-5`, somado
/// ao waveform antes da pré-ênfase. Igual a `features()` do `transcribe.py`
/// do bundle oficial (`torch.randn(count, generator=manual_seed(count))`).
fn dither_deterministico(amostras: &[f32]) -> Vec<f32> {
    let n = amostras.len();
    let mut normais = vec![0.0f32; n];
    preencher_normal_pytorch(n, n as u64, &mut normais);
    amostras
        .iter()
        .zip(normais)
        .map(|(amostra, normal)| *amostra + DITHER * normal)
        .collect()
}

/// Extrai o log-mel normalizado de um bloco mono 16 kHz no formato `[T, 128]`
/// (time-major, como o `input_features` do encoder). Devolve também os quadros
/// válidos (`N / hop`), que mascaram o último quadro da STFT centralizada.
///
/// Aplica o **dither determinístico de 1e-5** do PyTorch (semente = número de
/// amostras do bloco) antes da pré-ênfase, como o `features()` do bundle de
/// referência.
pub fn extrair_caracteristicas(amostras: &[f32]) -> Result<(Vec<f32>, usize), String> {
    if amostras.is_empty() {
        return Err("áudio vazio".to_owned());
    }
    let validos = amostras.len() / HOP_LENGTH;
    if validos < 2 {
        return Err("áudio curto demais (menos de 20 ms)".to_owned());
    }
    let n = amostras.len();
    assert!(n >= 16, "áudio com menos de 16 amostras");
    let waveform = dither_deterministico(amostras);
    let total_quadros = 1 + n / HOP_LENGTH;
    let mut pre = vec![0.0f32; n];
    pre[0] = waveform[0];
    for i in 1..n {
        pre[i] = waveform[i] - PREEMPHASIS * waveform[i - 1];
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

/// Alinha os rótulos CTC (subwords) aos quadros do head de timestamp.
///
/// Porta fiel de `label_spans` do `word_timestamps.py` da Cohere: os `scores`
/// são `frames × vocab` (logits em quadros de 80 ms); para cada rótulo devolve
/// `(início, fim)` em quadros de 10 ms (`subsampling = 8`).
fn label_spans(
    scores: &[f32],
    frames: usize,
    vocab: usize,
    labels: &[u32],
    blank: u32,
    subsampling: usize,
) -> Option<Vec<(usize, usize)>> {
    if labels.is_empty() {
        return Some(Vec::new());
    }
    let needed = labels.len() + labels.windows(2).filter(|w| w[0] == w[1]).count();
    let split = if frames >= needed {
        1
    } else if frames * 2 >= needed {
        2
    } else {
        return None;
    };
    let n = 2 * labels.len() + 1;
    let mut states = vec![blank; n];
    for (i, &label) in labels.iter().enumerate() {
        states[2 * i + 1] = label;
    }
    let mut skip = vec![false; n];
    for (s, slot) in skip.iter_mut().enumerate().skip(2) {
        *slot = states[s] != blank && states[s] != states[s - 2];
    }
    let steps = frames * split;
    if steps == 0 {
        return None;
    }
    let score = |frame: usize, state_id: u32| -> f32 { scores[frame * vocab + state_id as usize] };
    let mut prev = vec![f32::NEG_INFINITY; n];
    prev[0] = score(0, states[0]);
    prev[1] = score(0, states[1]);
    let mut back = vec![0u8; steps * n];
    let mut curr = vec![f32::NEG_INFINITY; n];
    for t in 1..steps {
        let frame = t / split;
        for s in 0..n {
            let a = prev[s];
            let b = if s >= 1 {
                prev[s - 1]
            } else {
                f32::NEG_INFINITY
            };
            let c = if s >= 2 && skip[s] {
                prev[s - 2]
            } else {
                f32::NEG_INFINITY
            };
            let (best, which) = if a >= b && a >= c {
                (a, 0u8)
            } else if b >= c {
                (b, 1u8)
            } else {
                (c, 2u8)
            };
            back[t * n + s] = which;
            curr[s] = best + score(frame, states[s]);
        }
        std::mem::swap(&mut prev, &mut curr);
    }
    let mut state = if prev[n - 1] > prev[n - 2] {
        n - 1
    } else {
        n - 2
    };
    let mut path = vec![0usize; steps];
    for t in (0..steps).rev() {
        path[t] = state;
        let b = back[t * n + state] as usize;
        state = state.saturating_sub(b);
    }
    let hop = subsampling / split;
    let mut out = Vec::with_capacity(labels.len());
    for i in 0..labels.len() {
        let label_state = 2 * i + 1;
        let start = path.partition_point(|&x| x < label_state) * hop;
        let end = path.partition_point(|&x| x <= label_state) * hop;
        out.push((start, end));
    }
    Some(out)
}

/// DP de posicionamento do início e do fim de cada palavra perto das âncoras
/// CTC (porta de `_place_word_boundaries` do `word_timestamps.py`).
fn place_word_boundaries(
    start_scores: &[f64],
    end_scores: &[f64],
    anchors: &[(f64, f64)],
    window: f64,
    penalty: f64,
    min_duration: usize,
) -> Option<Vec<(usize, usize)>> {
    if anchors.is_empty() {
        return Some(Vec::new());
    }
    let num_positions = start_scores.len();
    let unreachable = -1.0e18f64;
    let mut previous_start: Option<usize> = None;
    let mut previous_values: Vec<f64> = Vec::new();
    let mut previous_best: Vec<f64> = Vec::new();
    let mut previous_best_index: Vec<usize> = Vec::new();
    let mut backpointers: Vec<Option<(usize, Vec<usize>)>> = Vec::new();
    for boundary in 0..2 * anchors.len() {
        let anchor = if boundary % 2 == 0 {
            anchors[boundary / 2].0
        } else {
            anchors[boundary / 2].1
        };
        let low = (anchor - window).floor().max(0.0) as usize;
        let high_f = (anchor + window).ceil().min(num_positions as f64 - 1.0);
        if high_f < 0.0 {
            return None;
        }
        let high = high_f as usize;
        if low > high {
            return None;
        }
        let positions: Vec<usize> = (low..=high).collect();
        let src = if boundary % 2 == 0 {
            start_scores
        } else {
            end_scores
        };
        let scores: Vec<f64> = positions
            .iter()
            .map(|&p| src[p] - penalty * (p as f64 - anchor).abs())
            .collect();
        let values: Vec<f64>;
        if previous_values.is_empty() {
            values = scores;
            backpointers.push(None);
        } else {
            let prev_start = previous_start?;
            let prev_len = previous_values.len();
            let gap = if boundary % 2 == 1 { min_duration } else { 0 };
            let mut vals = vec![unreachable; positions.len()];
            let mut idxs = vec![0usize; positions.len()];
            for (i, &p) in positions.iter().enumerate() {
                let latest = (p as isize - gap as isize).min((prev_start + prev_len - 1) as isize)
                    - prev_start as isize;
                if latest >= 0 {
                    let latest = latest as usize;
                    let best = previous_best[latest];
                    if best > unreachable / 2.0 {
                        vals[i] = scores[i] + best;
                        idxs[i] = previous_best_index[latest];
                    }
                }
            }
            values = vals;
            backpointers.push(Some((prev_start, idxs)));
        }
        let maxv = values.iter().copied().fold(f64::NEG_INFINITY, f64::max);
        if maxv < unreachable / 2.0 {
            return None;
        }
        let mut best_so_far = f64::NEG_INFINITY;
        let mut best_index = 0usize;
        let mut pb = Vec::with_capacity(values.len());
        let mut pbi = Vec::with_capacity(values.len());
        for (i, &v) in values.iter().enumerate() {
            if v >= best_so_far {
                best_so_far = v;
                best_index = i;
            }
            pb.push(best_so_far);
            pbi.push(best_index);
        }
        previous_start = Some(low);
        previous_values = values;
        previous_best = pb;
        previous_best_index = pbi;
    }
    let prev_start = previous_start?;
    let mut max_idx = 0usize;
    let mut max_val = f64::NEG_INFINITY;
    for (i, &v) in previous_values.iter().enumerate() {
        if v > max_val {
            max_val = v;
            max_idx = i;
        }
    }
    let mut position = prev_start + max_idx;
    let mut path = vec![position];
    let mut window_start = prev_start;
    for boundary in (1..2 * anchors.len()).rev() {
        let (start, idxs) = backpointers[boundary].as_ref()?;
        let rel = position as isize - window_start as isize;
        if rel < 0 || rel as usize >= idxs.len() {
            return None;
        }
        position = *start + idxs[rel as usize];
        window_start = *start;
        path.push(position);
    }
    path.reverse();
    let mut out = Vec::with_capacity(anchors.len());
    for w in 0..anchors.len() {
        out.push((path[2 * w], path[2 * w + 1]));
    }
    Some(out)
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

    /// Decodifica um único `piece` do tokenizador principal (como
    /// `self.text.decoder.decode([piece])` no `WordAligner`): `Replace ▁→espaço`,
    /// `ByteFallback` e `Strip`.
    fn decodificar_peca(&self, piece: &str) -> String {
        let mut bytes: Vec<u8> = Vec::new();
        if let Some(hex) = piece.strip_prefix("<0x").and_then(|s| s.strip_suffix('>')) {
            if let Ok(byte) = u8::from_str_radix(hex, 16) {
                bytes.push(byte);
                return String::from_utf8_lossy(&bytes).trim_matches(' ').to_owned();
            }
        }
        let trocado = piece.replace('▁', " ");
        bytes.extend_from_slice(trocado.as_bytes());
        String::from_utf8_lossy(&bytes).trim_matches(' ').to_owned()
    }
}

#[cfg(not(target_arch = "wasm32"))]
fn nfkc(texto: &str) -> String {
    texto.nfkc().collect()
}

/// Aproximação de `casefold` por minúsculas + casos especiais comuns
/// (`ß/ẞ→ss`, sigma final); cobre pt/en/es do app.
#[cfg(not(target_arch = "wasm32"))]
fn casefold_aprox(texto: &str) -> String {
    let mut out = String::with_capacity(texto.len());
    for ch in texto.chars() {
        match ch {
            'ß' | 'ẞ' => out.push_str("ss"),
            'ς' => out.push('σ'),
            _ => out.extend(ch.to_lowercase()),
        }
    }
    out
}

#[cfg(not(target_arch = "wasm32"))]
fn eh_numero(c: char) -> bool {
    matches!(
        get_general_category(c),
        GeneralCategory::DecimalNumber | GeneralCategory::OtherNumber
    )
}

#[cfg(not(target_arch = "wasm32"))]
fn eh_removido_alinhamento(c: char) -> bool {
    matches!(
        get_general_category(c),
        GeneralCategory::Control
            | GeneralCategory::Format
            | GeneralCategory::Surrogate
            | GeneralCategory::PrivateUse
            | GeneralCategory::Unassigned
            | GeneralCategory::ConnectorPunctuation
            | GeneralCategory::DashPunctuation
            | GeneralCategory::OpenPunctuation
            | GeneralCategory::ClosePunctuation
            | GeneralCategory::InitialPunctuation
            | GeneralCategory::FinalPunctuation
            | GeneralCategory::OtherPunctuation
            | GeneralCategory::MathSymbol
            | GeneralCategory::CurrencySymbol
            | GeneralCategory::ModifierSymbol
            | GeneralCategory::OtherSymbol
    )
}

/// Normalizador do tokenizador principal (Precompiled≈NFKC, Prepend ▁,
/// Replace espaço→▁) sobre o texto já decodificado.
#[cfg(not(target_arch = "wasm32"))]
fn normalizar_texto_principal(texto: &str) -> String {
    let n = nfkc(texto);
    let mut out = String::with_capacity(n.len() + 1);
    out.push('▁');
    for ch in n.chars() {
        if ch == ' ' {
            out.push('▁');
        } else {
            out.push(ch);
        }
    }
    out
}

/// Normalização do tokenizador de alinhamento (regras de espaço/pontuação,
/// normas de dígitos, NFKC, prefixo ▁ e espaço→▁) mais o `NFKC+casefold` que
/// o `WordAligner` aplica à palavra antes de codificar.
#[cfg(not(target_arch = "wasm32"))]
fn normalizar_palavra_alinhamento(palavra: &str) -> String {
    let cf = casefold_aprox(&nfkc(palavra));
    let mut ws = String::with_capacity(cf.len());
    let mut prev_ws = false;
    for ch in cf.chars() {
        let is_ws = ch.is_whitespace() || ('\u{1C}'..='\u{1F}').contains(&ch);
        if is_ws {
            if !prev_ws {
                ws.push(' ');
                prev_ws = true;
            }
        } else {
            ws.push(ch);
            prev_ws = false;
        }
    }
    let chars: Vec<char> = ws.chars().collect();
    let mut arabic = String::with_capacity(ws.len());
    for (i, &ch) in chars.iter().enumerate() {
        if ch == '\u{066B}'
            && i > 0
            && i + 1 < chars.len()
            && eh_numero(chars[i - 1])
            && eh_numero(chars[i + 1])
        {
            arabic.push('.');
        } else {
            arabic.push(ch);
        }
    }
    let chars2: Vec<char> = arabic.chars().collect();
    let mut cleaned = String::with_capacity(arabic.len());
    for (i, &ch) in chars2.iter().enumerate() {
        if ch == '.' {
            if i > 0 && i + 1 < chars2.len() && eh_numero(chars2[i - 1]) && eh_numero(chars2[i + 1])
            {
                cleaned.push('.');
            }
            continue;
        }
        if eh_removido_alinhamento(ch) {
            continue;
        }
        cleaned.push(ch);
    }
    let trimmed = cleaned.trim();
    if trimmed.is_empty() {
        return String::new();
    }
    let re = nfkc(trimmed);
    let mut out = String::with_capacity(re.len() + 1);
    out.push('▁');
    for ch in re.chars() {
        if ch == ' ' {
            out.push('▁');
        } else {
            out.push(ch);
        }
    }
    out
}

/// BPE do tokenizador de alinhamento (vocabulário e merges do
/// `alignment_tokenizer/tokenizer.json`), sem dependência externa de tokenizers.
#[cfg(not(target_arch = "wasm32"))]
struct AlinhadorBpe {
    vocab: std::collections::HashMap<String, u32>,
    merges: std::collections::HashMap<String, usize>,
    blank: u32,
    unk: u32,
}

#[cfg(not(target_arch = "wasm32"))]
impl AlinhadorBpe {
    fn carregar(caminho: &Path) -> Result<Self, String> {
        let texto = std::fs::read_to_string(caminho)
            .map_err(|e| format!("ler tokenizador de alinhamento {}: {e}", caminho.display()))?;
        let valor: serde_json::Value = serde_json::from_str(&texto)
            .map_err(|e| format!("tokenizador de alinhamento JSON inválido: {e}"))?;
        let model = valor.get("model").ok_or("alinhador sem model")?;
        let vocab_obj = model
            .get("vocab")
            .and_then(|v| v.as_object())
            .ok_or("alinhador sem model.vocab")?;
        let mut vocab = std::collections::HashMap::with_capacity(vocab_obj.len());
        for (token, id) in vocab_obj {
            let n = id.as_u64().ok_or("id inválido no alinhador")? as u32;
            vocab.insert(token.clone(), n);
        }
        let mut merges = std::collections::HashMap::new();
        if let Some(arr) = model.get("merges").and_then(|m| m.as_array()) {
            for (rank, item) in arr.iter().enumerate() {
                let par = item.as_array().ok_or("merge inválido no alinhador")?;
                if par.len() != 2 {
                    return Err("merge do alinhador sem 2 tokens".to_owned());
                }
                let a = par[0].as_str().ok_or("merge sem string a")?;
                let b = par[1].as_str().ok_or("merge sem string b")?;
                let mut chave = String::with_capacity(a.len() + 1 + b.len());
                chave.push_str(a);
                chave.push('\u{1}');
                chave.push_str(b);
                merges.insert(chave, rank);
            }
        }
        let blank = *vocab.get("▁").ok_or("alinhador sem token ▁")?;
        let unk = *vocab.get("<unk>").ok_or("alinhador sem <unk>")?;
        Ok(Self {
            vocab,
            merges,
            blank,
            unk,
        })
    }

    fn codificar(&self, palavra: &str) -> Result<Vec<u32>, String> {
        let normalizada = normalizar_palavra_alinhamento(palavra);
        if normalizada.is_empty() {
            return Ok(Vec::new());
        }
        let mut syms: Vec<String> = Vec::new();
        for ch in normalizada.chars() {
            let s = ch.to_string();
            if self.vocab.contains_key(&s) {
                syms.push(s);
            } else {
                let mut buf = [0u8; 4];
                for &b in ch.encode_utf8(&mut buf).as_bytes() {
                    let t = format!("<0x{b:02X}>");
                    if self.vocab.contains_key(&t) {
                        syms.push(t);
                    } else {
                        syms.push("<unk>".to_owned());
                    }
                }
            }
        }
        while syms.len() > 1 {
            let mut melhor_rank = usize::MAX;
            let mut melhor_i = None;
            for i in 0..syms.len() - 1 {
                let mut chave = String::with_capacity(syms[i].len() + 1 + syms[i + 1].len());
                chave.push_str(&syms[i]);
                chave.push('\u{1}');
                chave.push_str(&syms[i + 1]);
                if let Some(&r) = self.merges.get(&chave) {
                    if r < melhor_rank {
                        melhor_rank = r;
                        melhor_i = Some(i);
                    }
                }
            }
            let Some(i) = melhor_i else {
                break;
            };
            let a = syms[i].clone();
            let b = syms[i + 1].clone();
            let mut novos = Vec::with_capacity(syms.len());
            let mut k = 0;
            while k < syms.len() {
                if k + 1 < syms.len() && syms[k] == a && syms[k + 1] == b {
                    novos.push(format!("{a}{b}"));
                    k += 2;
                } else {
                    novos.push(syms[k].clone());
                    k += 1;
                }
            }
            syms = novos;
        }
        let mut ids = Vec::with_capacity(syms.len());
        for s in syms {
            let id = *self.vocab.get(&s).unwrap_or(&self.unk);
            if id != self.blank {
                ids.push(id);
            }
        }
        Ok(ids)
    }
}

/// Sessões ONNX do Cohere Nano (encoder int8 + decoder int8 + alinhamento) e
/// tokenizadores.
#[cfg(not(target_arch = "wasm32"))]
pub struct CohereNano {
    encoder: Session,
    decoder: Session,
    alignment: Session,
    decodificador: Decodificador,
    alinhador: AlinhadorBpe,
    /// Dimensões do `config.json` da pasta: Nano tem 4 camadas/768; 2B tem
    /// 8 camadas/1280. O resto (8 cross heads, 4 KV heads, head_dim 128 e
    /// vocabulário 16.384) é igual nas duas variantes.
    decoder_layers: usize,
    encoder_hidden: usize,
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
#[allow(clippy::too_many_arguments)]
fn alinhar_palavras(
    decodificador: &Decodificador,
    alinhador: &AlinhadorBpe,
    texto: &str,
    ts_logits: &[f32],
    ts_frames: usize,
    ts_vocab: usize,
    bd_logits: &[f32],
    bd_frames: usize,
    validos: usize,
    offset_s: f32,
) -> Result<(Vec<PalavraAsr>, Vec<String>), String> {
    if texto.trim().is_empty() {
        return Ok((Vec::new(), Vec::new()));
    }
    let norm = normalizar_texto_principal(texto);
    // O pre-tokenizador Metaspace(prepend_scheme=Never, split=True) do
    // `WordAligner`: cada ▁ abre uma peça (que mantém o ▁).
    let mut pecas: Vec<&str> = Vec::new();
    let mut inicio = 0usize;
    for (i, ch) in norm.char_indices() {
        if ch == '▁' && i > inicio {
            pecas.push(&norm[inicio..i]);
            inicio = i;
        }
    }
    if inicio < norm.len() {
        pecas.push(&norm[inicio..]);
    }

    let mut words: Vec<String> = Vec::new();
    let mut counts: Vec<usize> = Vec::new();
    let mut labels: Vec<u32> = Vec::new();
    for peca in pecas {
        let word = decodificador.decodificar_peca(peca);
        if word.is_empty() {
            continue;
        }
        let ids = alinhador.codificar(&word)?;
        if ids.is_empty() {
            continue;
        }
        counts.push(ids.len());
        words.push(word);
        labels.extend(ids);
    }
    if words.is_empty() {
        return Ok((Vec::new(), Vec::new()));
    }

    let blank = alinhador.blank;

    let frames = validos.div_ceil(SUBSAMPLING_FACTOR);
    if frames > ts_frames || ts_vocab == 0 || ts_logits.len() < frames * ts_vocab {
        return Err(format!(
            "alinhador Cohere: poucos quadros de timestamp ({frames} > {ts_frames})"
        ));
    }
    let spans = label_spans(
        ts_logits,
        frames,
        ts_vocab,
        &labels,
        blank,
        SUBSAMPLING_FACTOR,
    )
    .ok_or_else(|| "alinhador Cohere: poucos quadros para posicionar os rótulos".to_owned())?;

    let mut ends = Vec::with_capacity(counts.len());
    let mut acc = 0usize;
    for &c in &counts {
        acc += c;
        ends.push(acc);
    }
    if acc != spans.len() {
        return Err(format!(
            "alinhador Cohere: spans {} != rótulos {acc}",
            spans.len()
        ));
    }
    let mut anchors_i: Vec<(usize, usize)> = Vec::with_capacity(words.len());
    for (w, &end) in ends.iter().enumerate() {
        let start_idx = if w == 0 { 0 } else { ends[w - 1] };
        if end == 0 || end > spans.len() {
            return Err("alinhador Cohere: índice de rótulo fora dos spans".to_owned());
        }
        anchors_i.push((spans[start_idx].0, spans[end - 1].1));
    }

    let valid = validos.min(bd_frames);
    if valid == 0 || bd_logits.len() < valid * 2 {
        return Err("alinhador Cohere: fronteiras de palavra sem quadros válidos".to_owned());
    }
    let log_sigmoid = |x: f64| -> f64 {
        let y = -x;
        let lse = if y > 0.0 {
            y + (1.0 + (-y).exp()).ln()
        } else {
            (1.0 + y.exp()).ln()
        };
        -lse
    };
    let mut start_scores = Vec::with_capacity(valid + 1);
    let mut end_scores = Vec::with_capacity(valid + 1);
    for t in 0..valid {
        start_scores.push(log_sigmoid(bd_logits[t * 2] as f64));
        end_scores.push(log_sigmoid(bd_logits[t * 2 + 1] as f64));
    }
    let ultimo_s = *start_scores.last().unwrap_or(&0.0);
    let ultimo_e = *end_scores.last().unwrap_or(&0.0);
    start_scores.push(ultimo_s);
    end_scores.push(ultimo_e);
    let anchors_f: Vec<(f64, f64)> = anchors_i
        .iter()
        .map(|&(a, b)| (a as f64, b as f64))
        .collect();
    let (bounds, aviso) = match place_word_boundaries(
        &start_scores,
        &end_scores,
        &anchors_f,
        WORD_BOUNDARY_WINDOW_FRAMES,
        WORD_BOUNDARY_PENALTY,
        WORD_BOUNDARY_MIN_DURATION_FRAMES,
    ) {
        Some(b) => (b, None),
        None => (
            anchors_i,
            Some(
                "alinhador Cohere: refinamento de fronteira não posicionou todas as palavras; usei âncoras CTC"
                    .to_owned(),
            ),
        ),
    };
    let mut palavras = Vec::with_capacity(words.len());
    for (i, word) in words.into_iter().enumerate() {
        let (a, b) = bounds[i];
        palavras.push(PalavraAsr {
            texto: word,
            inicio_s: offset_s + a as f32 * HOP_SECONDS,
            fim_s: offset_s + b.min(valid) as f32 * HOP_SECONDS,
        });
    }
    Ok((palavras, aviso.into_iter().collect()))
}

#[cfg(not(target_arch = "wasm32"))]
impl CohereNano {
    /// Carrega encoder/decoder/alignment int8 e tokenizadores de uma pasta com
    /// os pesos baixados da origem (fora do repositório).
    pub fn carregar(diretorio: &Path) -> Result<Self, String> {
        let encoder = abrir_sessao(&diretorio.join(ARQUIVO_ENCODER))?;
        let decoder = abrir_sessao(&diretorio.join(ARQUIVO_DECODER))?;
        let alignment = abrir_sessao(&diretorio.join(ARQUIVO_ALINHAMENTO))?;
        let decodificador = Decodificador::carregar(&diretorio.join(ARQUIVO_TOKENIZER))?;
        let alinhador = AlinhadorBpe::carregar(&diretorio.join(ARQUIVO_TOKENIZER_ALINHAMENTO))?;
        let config = std::fs::read_to_string(diretorio.join(ARQUIVO_CONFIG))
            .map_err(|e| format!("ler config.json do Cohere: {e}"))?;
        let config: serde_json::Value = serde_json::from_str(&config)
            .map_err(|e| format!("config.json do Cohere inválido: {e}"))?;
        let decoder_layers = config["decoder_config"]["num_hidden_layers"]
            .as_u64()
            .ok_or("config.json do Cohere sem decoder_config.num_hidden_layers")?
            as usize;
        let encoder_hidden = config["encoder_config"]["hidden_size"]
            .as_u64()
            .ok_or("config.json do Cohere sem encoder_config.hidden_size")?
            as usize;
        if decoder_layers == 0 || encoder_hidden == 0 {
            return Err("config.json do Cohere com dimensões zeradas".to_owned());
        }
        Ok(Self {
            encoder,
            decoder,
            alignment,
            decodificador,
            alinhador,
            decoder_layers,
            encoder_hidden,
        })
    }

    /// Transcreve o áudio com texto e palavras com início/fim em segundos.
    pub fn transcrever(
        &mut self,
        audio: &Audio,
        idioma: Idioma,
    ) -> Result<TranscricaoCohere, String> {
        if audio.amostras.is_empty() || audio.taxa == 0 {
            return Err("áudio vazio ou taxa inválida".to_owned());
        }
        let mono = reamostrar(&audio.amostras, audio.taxa, TAXA_MODELO);
        if mono.len() < 2 * HOP_LENGTH {
            return Err("áudio curto demais para transcrição".to_owned());
        }
        let mut textos = Vec::new();
        let mut palavras = Vec::new();
        let mut avisos = Vec::new();
        for (inicio, fim) in dividir_blocos(&mono) {
            let offset_s = inicio as f32 / TAXA_MODELO as f32;
            let (texto, palavras_bloco, avisos_bloco) =
                self.transcrever_bloco(&mono[inicio..fim], idioma, offset_s)?;
            if !texto.is_empty() {
                textos.push(texto);
            }
            palavras.extend(palavras_bloco);
            avisos.extend(avisos_bloco);
        }
        Ok(TranscricaoCohere {
            texto: em_versos(&textos.join(" "), &palavras),
            palavras,
            avisos,
        })
    }

    /// Mantém a API textual da fatia anterior (sem rodar alinhamento).
    pub fn transcrever_texto(
        &mut self,
        audio: &Audio,
        idioma: Idioma,
    ) -> Result<TextoCohere, String> {
        Ok(TextoCohere {
            texto: self.transcrever(audio, idioma)?.texto,
        })
    }

    fn transcrever_bloco(
        &mut self,
        amostras: &[f32],
        idioma: Idioma,
        offset_s: f32,
    ) -> Result<(String, Vec<PalavraAsr>, Vec<String>), String> {
        let (feats, validos) = extrair_caracteristicas(amostras)?;
        let quadros = feats.len() / N_MELS;
        let decoder_layers = self.decoder_layers;
        let encoder_hidden = self.encoder_hidden;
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
        let mut cross_k: Vec<Vec<f32>> = Vec::with_capacity(decoder_layers);
        let mut cross_v: Vec<Vec<f32>> = Vec::with_capacity(decoder_layers);
        for i in 0..decoder_layers {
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
        let mut timestamp_hidden: Vec<f32> = Vec::new();
        let mut boundary_hidden: Vec<f32> = Vec::new();
        for (nome, destino) in [
            ("timestamp_hidden", &mut timestamp_hidden),
            ("boundary_hidden", &mut boundary_hidden),
        ] {
            let (dims, dados) = saida_enc[nome]
                .try_extract_tensor::<f32>()
                .map_err(|e| format!("Cohere encoder {nome}: {e}"))?;
            if dims.len() != 3
                || dims[1] as usize != enc_quadros
                || dims[2] as usize != encoder_hidden
            {
                return Err(format!("Cohere encoder {nome}: forma inesperada {dims:?}"));
            }
            destino.extend_from_slice(dados);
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
        let mut past_k: Vec<Vec<f32>> = vec![Vec::new(); decoder_layers];
        let mut past_v: Vec<Vec<f32>> = vec![Vec::new(); decoder_layers];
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
                for i in 0..decoder_layers {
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
                let mut nk = Vec::with_capacity(decoder_layers);
                let mut nv = Vec::with_capacity(decoder_layers);
                for i in 0..decoder_layers {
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
        let texto = self.decodificador.decodificar(&gerados);
        if texto.trim().is_empty() {
            return Ok((String::new(), Vec::new(), Vec::new()));
        }
        let mascara: Vec<f32> = (0..quadros)
            .map(|t| if t < validos { 1.0 } else { 0.0 })
            .collect();
        let (palavras, avisos) = {
            let feat_a = TensorRef::from_array_view((
                vec![1i64, quadros as i64, N_MELS as i64],
                feats.as_slice(),
            ))
            .map_err(erro)?;
            let mask_t =
                TensorRef::from_array_view((vec![1i64, quadros as i64], mascara.as_slice()))
                    .map_err(erro)?;
            let ts_t = TensorRef::from_array_view((
                vec![1i64, enc_quadros as i64, encoder_hidden as i64],
                timestamp_hidden.as_slice(),
            ))
            .map_err(erro)?;
            let bd_t = TensorRef::from_array_view((
                vec![1i64, enc_quadros as i64, encoder_hidden as i64],
                boundary_hidden.as_slice(),
            ))
            .map_err(erro)?;
            let saida_al = self
                .alignment
                .run(ort::inputs![
                    "input_features" => feat_a,
                    "attention_mask" => mask_t,
                    "timestamp_hidden" => ts_t,
                    "boundary_hidden" => bd_t
                ])
                .map_err(|e| format!("Cohere alinhamento: {e}"))?;
            let (dims_ts, ts_logits) = saida_al["word_timestamp_logits"]
                .try_extract_tensor::<f32>()
                .map_err(|e| format!("Cohere alinhamento timestamp: {e}"))?;
            let (dims_bd, bd_logits) = saida_al["word_boundary_logits"]
                .try_extract_tensor::<f32>()
                .map_err(|e| format!("Cohere alinhamento boundary: {e}"))?;
            if dims_ts.len() != 3 || dims_bd.len() != 3 || dims_bd[2] != 2 {
                return Err(format!(
                    "Cohere alinhamento: formas inesperadas {dims_ts:?} / {dims_bd:?}"
                ));
            }
            let ts_frames = dims_ts[1] as usize;
            let ts_vocab = dims_ts[2] as usize;
            let bd_frames = dims_bd[1] as usize;
            alinhar_palavras(
                &self.decodificador,
                &self.alinhador,
                &texto,
                ts_logits,
                ts_frames,
                ts_vocab,
                bd_logits,
                bd_frames,
                validos,
                offset_s,
            )?
        };
        Ok((texto, palavras, avisos))
    }
}

#[cfg(target_arch = "wasm32")]
pub struct CohereNano;

#[cfg(target_arch = "wasm32")]
impl CohereNano {
    pub fn carregar(_diretorio: &Path) -> Result<Self, String> {
        Err("transcrição Cohere indisponível no alvo web".to_owned())
    }

    pub fn transcrever(
        &mut self,
        _audio: &Audio,
        _idioma: Idioma,
    ) -> Result<TranscricaoCohere, String> {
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
    #[test]
    fn a_letra_quebra_no_folego_na_pontuacao_e_na_estrofe() {
        let palavra = |inicio_s: f32| crate::aderencia::PalavraAsr {
            texto: String::new(),
            inicio_s,
            fim_s: inicio_s + 0.4,
        };
        let tempos: Vec<_> = [0.0, 0.5, 2.0, 2.5, 3.0, 3.5, 12.0].map(palavra).into();
        assert_eq!(
            super::em_versos("um dois três quatro. cinco seis sete", &tempos),
            "um dois\ntrês quatro.\ncinco seis\n\nsete"
        );
        // Sem um tempo por palavra, nada muda.
        assert_eq!(super::em_versos("um dois", &tempos), "um dois");
        // Canto sem pausa nem pontuação não passa do verso máximo.
        let corrido: Vec<_> = (0..25).map(|i| palavra(i as f32 * 0.4)).collect();
        let versos = super::em_versos(&vec!["la"; 25].join(" "), &corrido);
        assert!(
            versos.lines().all(|l| l.split(' ').count() <= 10),
            "{versos}"
        );
    }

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
    fn dither_reproduz_o_torch_randn_deterministico() {
        let mut normais = vec![0.0f32; 32];
        preencher_normal_pytorch(32, 32, &mut normais);
        // torch.randn(32, generator=torch.Generator().manual_seed(32))[:20]
        let esperado: [f32; 20] = [
            -1.7415627,
            -0.36350328,
            0.98032755,
            -1.7387018,
            0.35303178,
            -0.20259109,
            -0.5070606,
            0.21246785,
            -1.0659876,
            0.70919484,
            -0.32865965,
            -0.2406186,
            -0.33928964,
            -1.3003176,
            -1.3533561,
            0.03485615,
            -1.1846037,
            -0.33475405,
            1.4001311,
            0.9906001,
        ];
        for (i, valor) in esperado.iter().enumerate() {
            assert!(
                (normais[i] - *valor).abs() <= 1e-6,
                "normal[{i}] = {}, esperado {valor}",
                normais[i]
            );
        }
        let amostras = vec![0.0f32; 32];
        let com_dither = dither_deterministico(&amostras);
        assert_eq!(com_dither.len(), 32);
        assert!((com_dither[0] - DITHER * -1.7415627).abs() < 1e-10);
        assert_eq!(com_dither, dither_deterministico(&amostras));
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
            let resultado = motor.transcrever(&audio, Idioma::Pt).expect("transcrever");
            let nome = caminho.file_stem().unwrap().to_string_lossy().into_owned();
            println!("=== {nome} ({} s)", t0.elapsed().as_secs_f32());
            println!("{}", serde_json::to_string(&resultado).expect("serializar"));
        }
    }
}
