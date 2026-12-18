//! Descritor de material (piano / nylon / aço / elétrica) — as 50 features do
//! modelo treinado em 2026-12-12.
//!
//! O contrato é **exato** com o pré-processamento do treino (librosa):
//! STFT 1024/256 com Hann periódica e `center=True`, `power_to_db(S²)` com
//! `top_db=80`, DCT-II orto da primeira metade do espectro (20 coeficientes) e
//! os cinco escalares (centroide, largura, rolloff 0,85, flatness e ZCR), com
//! média e desvio por quadro. A normalização **por gravação** e o modelo ONNX
//! ficam no `modelo50_preproc.onnx`; esta função devolve os 50 valores **crus**.
//!
//! O teste dourado (`identidade50.json`) foi gerado pelo mesmo código Python do
//! treino sobre um sinal sintético (três senoides), sem material de terceiros.

use rustfft::FftPlanner;
use rustfft::num_complex::Complex;

use crate::wav::Audio;

/// Taxa do modelo (o treino foi feito em 22,05 kHz).
pub const TAXA: u32 = 22_050;
/// FFT e salto do treino.
pub const N_FFT: usize = 1024;
pub const HOP: usize = 256;
/// Coeficientes cepstrais (DCT-II orto) e total de features.
pub const N_MFCC: usize = 20;
pub const N_FEATURES: usize = 50;

/// Hann periódica, como `librosa.stft` (`fftbins=True`).
fn hann(n: usize) -> Vec<f32> {
    (0..n)
        .map(|i| {
            let x = std::f32::consts::PI * 2.0 * i as f32 / n as f32;
            0.5 - 0.5 * x.cos()
        })
        .collect()
}

/// Magnitudes da STFT com `center=True` e padding de zeros.
fn stft_mag(amostras: &[f32]) -> Vec<Vec<f32>> {
    let pad = N_FFT / 2;
    let mut padded = vec![0.0f32; pad];
    padded.extend_from_slice(amostras);
    padded.extend(std::iter::repeat_n(0.0f32, pad));
    let frames = 1 + amostras.len() / HOP;
    let janela = hann(N_FFT);
    let mut planejador = FftPlanner::<f32>::new();
    let fft = planejador.plan_fft_forward(N_FFT);
    let mut saida = Vec::with_capacity(frames);
    for f in 0..frames {
        let inicio = f * HOP;
        let mut buffer: Vec<Complex<f32>> = (0..N_FFT)
            .map(|i| Complex::new(padded[inicio + i] * janela[i], 0.0))
            .collect();
        fft.process(&mut buffer);
        saida.push(buffer[..N_FFT / 2 + 1].iter().map(|c| c.norm()).collect());
    }
    saida
}

fn media_desvio(valores: &[f32]) -> (f32, f32) {
    if valores.is_empty() {
        return (0.0, 0.0);
    }
    let media = valores.iter().sum::<f32>() / valores.len() as f32;
    let var = valores
        .iter()
        .map(|v| (v - media) * (v - media))
        .sum::<f32>()
        / valores.len() as f32;
    (media, var.sqrt())
}

fn power_to_db(mag: &[Vec<f32>]) -> Vec<Vec<f32>> {
    let mut db: Vec<Vec<f32>> = mag
        .iter()
        .map(|quadro| {
            quadro
                .iter()
                .map(|m| {
                    let p = (m * m).max(1e-10);
                    10.0 * p.log10()
                })
                .collect()
        })
        .collect();
    let maximo = db
        .iter()
        .flat_map(|q| q.iter())
        .copied()
        .fold(f32::NEG_INFINITY, f32::max);
    let piso = maximo - 80.0;
    for quadro in &mut db {
        for v in quadro.iter_mut() {
            if *v < piso {
                *v = piso;
            }
        }
    }
    db
}

/// DCT-II orto (scipy `norm='ortho'`) dos primeiros 20 coeficientes por quadro.
fn dct20(quadro: &[f32]) -> Vec<f32> {
    let n = quadro.len();
    (0..N_MFCC)
        .map(|k| {
            let soma: f32 = quadro
                .iter()
                .enumerate()
                .map(|(i, v)| {
                    v * (std::f32::consts::PI / n as f32 * (i as f32 + 0.5) * k as f32).cos()
                })
                .sum();
            let escala = if k == 0 {
                (1.0 / n as f32).sqrt()
            } else {
                (2.0 / n as f32).sqrt()
            };
            soma * escala
        })
        .collect()
}

/// Frames de ZCR: padding de **borda** (librosa), frame 2048, salto 512.
fn zcr_frames(amostras: &[f32]) -> Vec<f32> {
    const FRAME: usize = 2048;
    const HOP_ZCR: usize = 512;
    let pad = FRAME / 2;
    let mut padded = Vec::with_capacity(amostras.len() + FRAME);
    padded.extend(std::iter::repeat_n(
        amostras.first().copied().unwrap_or(0.0),
        pad,
    ));
    padded.extend_from_slice(amostras);
    padded.extend(std::iter::repeat_n(
        amostras.last().copied().unwrap_or(0.0),
        pad,
    ));
    let frames = 1 + amostras.len() / HOP_ZCR;
    (0..frames)
        .map(|f| {
            let inicio = f * HOP_ZCR;
            let quadro = &padded[inicio..inicio + FRAME];
            let cruzamentos = quadro
                .windows(2)
                .filter(|par| par[0].is_sign_negative() != par[1].is_sign_negative())
                .count();
            cruzamentos as f32 / (FRAME - 1) as f32
        })
        .collect()
}

/// As 50 features cruas de um trecho de 0,6 s começando em `inicio_s`.
///
/// A taxa é convertida para [`TAXA`] quando necessário; trecho vazio devolve
/// zeros (o chamador deve **abster**, não classificar silêncio).
#[must_use]
pub fn features_da_nota(audio: &Audio, inicio_s: f32, duracao_s: f32) -> Vec<f32> {
    let amostras = if audio.taxa == TAXA {
        audio.amostras.clone()
    } else {
        crate::resample::reamostrar(&audio.amostras, audio.taxa, TAXA)
    };
    let inicio = (inicio_s * TAXA as f32).round().max(0.0) as usize;
    let fim = (inicio + (duracao_s * TAXA as f32).round() as usize).min(amostras.len());
    let trecho = if inicio < fim {
        &amostras[inicio..fim]
    } else {
        &[]
    };
    if trecho.is_empty() {
        return vec![0.0; N_FEATURES];
    }
    features_do_trecho(trecho)
}

/// As 50 features de um trecho já na taxa [`TAXA`] (sem reamostrar).
#[must_use]
pub fn features_do_trecho(trecho: &[f32]) -> Vec<f32> {
    if trecho.is_empty() {
        return vec![0.0; N_FEATURES];
    }
    let mag = stft_mag(trecho);
    if mag.is_empty() {
        return vec![0.0; N_FEATURES];
    }
    let db = power_to_db(&mag);
    let ceps: Vec<Vec<f32>> = db.iter().map(|q| dct20(q)).collect();
    let mut features = Vec::with_capacity(N_FEATURES);
    for k in 0..N_MFCC {
        let valores: Vec<f32> = ceps.iter().map(|q| q[k]).collect();
        let (m, _) = media_desvio(&valores);
        features.push(m);
    }
    for k in 0..N_MFCC {
        let valores: Vec<f32> = ceps.iter().map(|q| q[k]).collect();
        let (_, d) = media_desvio(&valores);
        features.push(d);
    }
    let hz_por_bin = TAXA as f32 / N_FFT as f32;
    let freqs: Vec<f32> = (0..mag[0].len()).map(|k| k as f32 * hz_por_bin).collect();
    let mut centroides = Vec::new();
    let mut larguras = Vec::new();
    let mut rolloffs = Vec::new();
    let mut flatnesses = Vec::new();
    for quadro in &mag {
        let total: f32 = quadro.iter().sum();
        if total <= 0.0 {
            centroides.push(0.0);
            larguras.push(0.0);
            rolloffs.push(0.0);
            flatnesses.push(0.0);
            continue;
        }
        let centroide = quadro.iter().zip(&freqs).map(|(m, f)| m * f).sum::<f32>() / total;
        centroides.push(centroide);
        let var = quadro
            .iter()
            .zip(&freqs)
            .map(|(m, f)| m * (f - centroide) * (f - centroide))
            .sum::<f32>()
            / total;
        larguras.push(var.sqrt());
        let mut acumulado = 0.0;
        let mut rolloff = 0.0;
        for (m, f) in quadro.iter().zip(&freqs) {
            acumulado += m;
            if acumulado >= 0.85 * total {
                rolloff = *f;
                break;
            }
        }
        rolloffs.push(rolloff);
        let potencia: Vec<f32> = quadro.iter().map(|m| m * m).collect();
        let aritmetica = potencia.iter().sum::<f32>() / potencia.len() as f32;
        let geometrica =
            (potencia.iter().map(|p| (p + 1e-10).ln()).sum::<f32>() / potencia.len() as f32).exp();
        flatnesses.push(if aritmetica > 0.0 {
            geometrica / aritmetica
        } else {
            0.0
        });
    }
    let zcr = zcr_frames(trecho);
    for valores in [&centroides, &larguras, &rolloffs, &flatnesses, &zcr] {
        let (m, d) = media_desvio(valores);
        features.push(m);
        features.push(d);
    }
    features
}

/// As 5 features do **bloco de resíduo/ataque** (2026-12-18), sem MIDI: medem
/// o ruído de ataque e o resíduo de alta frequência que separam piano × corda e
/// nylon × aço (insight 2026-12-13). São calculadas sobre amostras já na taxa
/// [`TAXA`] (o chamador reamostra e normaliza por pico uma vez).
pub const RESIDUO: [&str; 5] = ["r_flat_atk", "r_pre_hi", "r_perc_hi", "r_res_hi", "r_cauda"];

/// Total de features do descritor com o bloco de resíduo (50 + 5).
pub const N_FEATURES_COM_RESIDUO: usize = N_FEATURES + 5;

fn hann_simetrica(n: usize) -> Vec<f32> {
    if n <= 1 {
        return vec![1.0; n];
    }
    (0..n)
        .map(|i| {
            let x = std::f32::consts::PI * 2.0 * i as f32 / (n - 1) as f32;
            0.5 - 0.5 * x.cos()
        })
        .collect()
}

fn hann_periodica(n: usize) -> Vec<f32> {
    (0..n)
        .map(|i| {
            let x = std::f32::consts::PI * 2.0 * i as f32 / n as f32;
            0.5 - 0.5 * x.cos()
        })
        .collect()
}

fn potencias_fft(seg: &[f32], janela: &[f32]) -> Vec<f32> {
    if seg.is_empty() {
        return Vec::new();
    }
    let n = seg.len();
    let mut buffer: Vec<Complex<f32>> = (0..n)
        .map(|i| Complex::new(seg[i] * janela.get(i).copied().unwrap_or(1.0), 0.0))
        .collect();
    FftPlanner::<f32>::new()
        .plan_fft_forward(n)
        .process(&mut buffer);
    buffer[..n / 2 + 1]
        .iter()
        .map(|c| c.norm_sqr() + 1e-20)
        .collect()
}

/// Energia das potências cujas frequências caem em `[lo, hi]` Hz.
fn energia_banda(potencias: &[f32], lo: f32, hi: f32) -> f32 {
    let df = TAXA as f32 / ((potencias.len() - 1).max(1) * 2) as f32;
    potencias
        .iter()
        .enumerate()
        .filter(|(k, _)| {
            let f = *k as f32 * df;
            f >= lo && f <= hi
        })
        .map(|(_, p)| *p)
        .sum()
}

/// As 5 features de resíduo/ataque de uma nota: `(flatness 30 ms, pré-ataque
/// >4 kHz, percussivo >4 kHz, resíduo harmônico >4 kHz, cauda do percussivo)`.
///
/// `amostras` está na taxa [`TAXA`] e `inicio_s` é o onset. `flat_atk` usa o
/// mesmo ataque de 30 ms do bloco de invariantes; as demais separam bandas
/// (60–10 kHz × 4–10 kHz) em três janelas: 50 ms antes do onset, 0–50 ms e
/// 50–600 ms (cauda: 150–300 ms ÷ 0–50 ms).
#[must_use]
pub fn residuo_da_nota(amostras: &[f32], inicio_s: f32) -> [f32; 5] {
    if amostras.is_empty() {
        return [0.0; 5];
    }
    let n = amostras.len();
    let ini = ((inicio_s * TAXA as f32).round().max(0.0) as usize).min(n);

    // 1) flatness do ataque (30 ms, Hann simétrica, FFT do comprimento exato).
    let atk_len = (0.03 * TAXA as f32) as usize;
    let atk_fim = (ini + atk_len).min(n);
    let flat_atk = if atk_fim > ini + 16 {
        let seg = &amostras[ini..atk_fim];
        let janela = hann_simetrica(seg.len());
        let pot = potencias_fft(seg, &janela);
        let aritmetica = pot.iter().sum::<f32>() / pot.len() as f32;
        let geometrica =
            (pot.iter().map(|p| p.max(1e-20).ln()).sum::<f32>() / pot.len() as f32).exp();
        if aritmetica > 0.0 {
            geometrica / aritmetica
        } else {
            0.0
        }
    } else {
        0.0
    };

    // 2) ruído antes do onset (50 ms): fração acima de 4 kHz.
    let pre_ini = ini.saturating_sub((0.05 * TAXA as f32) as usize);
    let pre_hi = if ini > pre_ini + 64 {
        let seg = &amostras[pre_ini..ini];
        let janela = hann_simetrica(seg.len());
        let pot = potencias_fft(seg, &janela);
        let total = energia_banda(&pot, 60.0, 10_000.0);
        if total > 0.0 {
            energia_banda(&pot, 4_000.0, 10_000.0) / total
        } else {
            0.0
        }
    } else {
        0.0
    };

    // 3) STFT do trecho da nota (0,6 s a partir do onset): 1024/128 Hz Hann
    // periódica, sem padding central, para as três janelas temporais.
    const N_FFT: usize = 1024;
    const HOP: usize = 128;
    let fim = (ini + (0.6 * TAXA as f32) as usize).min(n);
    let trecho = if fim > ini { &amostras[ini..fim] } else { &[] };
    let janela = hann_periodica(N_FFT);
    let mut hi_ataque = 0.0f32;
    let mut tot_ataque = 0.0f32;
    let mut hi_cauda = 0.0f32;
    let mut hi_resto = 0.0f32;
    let mut tot_resto = 0.0f32;
    if !trecho.is_empty() {
        let quadros = if trecho.len() <= N_FFT {
            1
        } else {
            1 + (trecho.len() - N_FFT) / HOP
        };
        for q in 0..quadros {
            let inicio_q = q * HOP;
            let mut buffer: Vec<Complex<f32>> = (0..N_FFT)
                .map(|i| {
                    let v = trecho.get(inicio_q + i).copied().unwrap_or(0.0);
                    Complex::new(v * janela[i], 0.0)
                })
                .collect();
            FftPlanner::<f32>::new()
                .plan_fft_forward(N_FFT)
                .process(&mut buffer);
            let pot: Vec<f32> = buffer[..N_FFT / 2 + 1]
                .iter()
                .map(|c| c.norm_sqr() + 1e-20)
                .collect();
            let hi = energia_banda(&pot, 4_000.0, 10_000.0);
            let tot = energia_banda(&pot, 60.0, 10_000.0);
            let t = (q * HOP) as f32 / TAXA as f32;
            if t < 0.05 {
                hi_ataque += hi;
                tot_ataque += tot;
            } else {
                hi_resto += hi;
                tot_resto += tot;
            }
            if (0.15..0.30).contains(&t) {
                hi_cauda += hi;
            }
        }
    }
    let tot = tot_ataque + tot_resto;
    let perc_hi = if tot > 0.0 { hi_ataque / tot } else { 0.0 };
    let res_hi = if tot > 0.0 { hi_resto / tot } else { 0.0 };
    let cauda = if hi_ataque > 1e-12 {
        (hi_cauda / hi_ataque).min(20.0)
    } else {
        0.0
    };
    [
        flat_atk.clamp(0.0, 1.0),
        pre_hi.clamp(0.0, 1.0),
        perc_hi.clamp(0.0, 1.0),
        res_hi.clamp(0.0, 1.0),
        cauda,
    ]
}

/// As 55 features (50 do descritor + 5 de resíduo/ataque) de uma nota, nas
/// amostras já em [`TAXA`]. O trecho-base é o mesmo `0,6 s` a partir do onset.
#[must_use]
pub fn features_com_residuo_da_nota(amostras: &[f32], inicio_s: f32) -> Vec<f32> {
    let ini = ((inicio_s * TAXA as f32).round().max(0.0) as usize).min(amostras.len());
    let fim = (ini + (0.6 * TAXA as f32) as usize).min(amostras.len());
    let trecho = if ini < fim { &amostras[ini..fim] } else { &[] };
    let mut features = features_do_trecho(trecho);
    features.extend_from_slice(&residuo_da_nota(amostras, inicio_s));
    features
}

/// Classes na ordem do modelo (`modelo50_preproc.onnx`).
pub const CLASSES: [&str; 4] = ["aco", "electric", "nylon", "piano"];

/// Classes do modelo binário piano × corda (ordem das colunas do ONNX).
pub const CLASSES_PIANO: [&str; 2] = ["corda", "piano"];

/// Uma nota classificada pelo descritor.
#[derive(Debug, Clone, PartialEq)]
pub struct VereditoDaNota {
    /// Probabilidades na ordem de [`CLASSES`] (4 classes) ou de
    /// [`CLASSES_PIANO`] (binário), conforme o modelo.
    pub probabilidades: Vec<f32>,
    /// Índice da maior probabilidade.
    pub classe: usize,
}

#[cfg(not(target_arch = "wasm32"))]
/// Um único ambiente ORT por processo — o runtime recusa um segundo.
fn ambiente() -> Result<&'static ort::environment::Environment, String> {
    static AMBIENTE: std::sync::OnceLock<Option<ort::environment::Environment>> =
        std::sync::OnceLock::new();
    AMBIENTE
        .get_or_init(|| ort::init().build().ok())
        .as_ref()
        .ok_or_else(|| "não foi possível inicializar o runtime do ONNX".to_owned())
}

/// Cria a sessão ORT com as opções medidas (CPU, sem arena/memory pattern).
#[cfg(not(target_arch = "wasm32"))]
fn sessao_de<F>(carregar: F) -> Result<ort::session::Session, String>
where
    F: FnOnce(
        &mut ort::session::builder::SessionBuilder,
    ) -> Result<ort::session::Session, ort::Error>,
{
    let env = ambiente()?;
    use ort::session::builder::AutoDevicePolicy;
    let mut construtor = ort::session::Session::builder(env)
        .map_err(|e| e.to_string())?
        .with_intra_threads(2)
        .map_err(|e| e.to_string())?
        .with_auto_device(AutoDevicePolicy::PreferCPU)
        .map_err(|e| e.to_string())?
        .with_execution_providers([ort::ep::CPU::default().with_arena_allocator(false).build()])
        .map_err(|e| e.to_string())?
        .with_memory_pattern(false)
        .map_err(|e| e.to_string())?;
    carregar(&mut construtor).map_err(|e| e.to_string())
}

/// Roda a sessão num lote de notas **da mesma gravação**.
#[cfg(not(target_arch = "wasm32"))]
fn classificar_com_sessao(
    sess: &mut ort::session::Session,
    notas: &[Vec<f32>],
) -> Result<Vec<VereditoDaNota>, String> {
    if notas.is_empty() {
        return Err("nenhuma nota para classificar".to_owned());
    }
    if notas.iter().any(|n| n.len() != N_FEATURES) {
        return Err(format!("feature com tamanho diferente de {N_FEATURES}"));
    }
    let mut flat = Vec::with_capacity(notas.len() * N_FEATURES);
    for nota in notas {
        flat.extend_from_slice(nota);
    }
    use ort::value::TensorRef;
    let entrada =
        TensorRef::from_array_view((vec![notas.len() as i64, N_FEATURES as i64], flat.as_slice()))
            .map_err(|e| e.to_string())?;
    let saida = sess
        .run(ort::inputs!["raw_features" => entrada])
        .map_err(|e| e.to_string())?;
    let (dims, dados) = saida["probabilities"]
        .try_extract_tensor::<f32>()
        .map_err(|e| e.to_string())?;
    if dims.len() != 2 {
        return Err(format!("saída inesperada: {dims:?}"));
    }
    let n = dims[0] as usize;
    let colunas = dims[1] as usize;
    if colunas < 2 {
        return Err(format!("saída inesperada: {dims:?}"));
    }
    let mut vereditos = Vec::with_capacity(n);
    for i in 0..n {
        let p: Vec<f32> = dados[i * colunas..(i + 1) * colunas].to_vec();
        let classe = p
            .iter()
            .enumerate()
            .max_by(|a, b| a.1.partial_cmp(b.1).unwrap_or(std::cmp::Ordering::Equal))
            .map_or(0, |(i, _)| i);
        vereditos.push(VereditoDaNota {
            probabilidades: p,
            classe,
        });
    }
    Ok(vereditos)
}

/// Roda o modelo de 4 classes (`modelo50_preproc.onnx`) num lote de notas **da
/// mesma gravação**.
///
/// O modelo já contém a normalização z-score por gravação e o classificador; a
/// entrada é `[n_notas, 50]` de features cruas (a ordem de [`features_da_nota`]).
/// O chamador agrega as probabilidades por arquivo e aplica o limiar de
/// abstenção da ADR-0019.
///
/// # Errors
///
/// Modelo ausente/ilegível, entrada vazia ou saída com forma inesperada.
#[cfg(not(target_arch = "wasm32"))]
pub fn classificar_notas(
    caminho_modelo: &std::path::Path,
    notas: &[Vec<f32>],
) -> Result<Vec<VereditoDaNota>, String> {
    let mut sess = sessao_de(|b| b.commit_from_file(caminho_modelo))
        .map_err(|e| format!("carregar {}: {e}", caminho_modelo.display()))?;
    classificar_com_sessao(&mut sess, notas)
}

/// Como [`classificar_notas`], com o modelo em **memória** (o app empacota o
/// ONNX como asset e o passa pela ponte, sem depender de caminho no disco).
///
/// # Errors
///
/// Bytes inválidos, entrada vazia ou saída com forma inesperada.
#[cfg(not(target_arch = "wasm32"))]
pub fn classificar_notas_bytes(
    modelo: &[u8],
    notas: &[Vec<f32>],
) -> Result<Vec<VereditoDaNota>, String> {
    let mut sess = sessao_de(|b| b.commit_from_memory(modelo))
        .map_err(|e| format!("carregar modelo em memória: {e}"))?;
    classificar_com_sessao(&mut sess, notas)
}

/// No web não há ONNX Runtime: a classificação por modelo abstém (não inventa).
#[cfg(target_arch = "wasm32")]
pub fn classificar_notas(
    _caminho_modelo: &std::path::Path,
    _notas: &[Vec<f32>],
) -> Result<Vec<VereditoDaNota>, String> {
    Err("classificação por modelo indisponível no alvo web".to_owned())
}

/// No web não há ONNX Runtime: a classificação por modelo abstém.
#[cfg(target_arch = "wasm32")]
pub fn classificar_notas_bytes(
    _modelo: &[u8],
    _notas: &[Vec<f32>],
) -> Result<Vec<VereditoDaNota>, String> {
    Err("classificação por modelo indisponível no alvo web".to_owned())
}

/// Fração da energia abaixo de `corte_hz` num quadro de 4096 a partir de
/// `inicio_s` (30 ms após o onset). Serve ao gate de registro: um baixo tem
/// energia real abaixo de C2; uma guitarra em C2 (65,4 Hz) não tem. Medido no
/// corpus: violão aço ≤ 0,0013, elétrica ≤ 0,017, piano grave até 0,90.
#[must_use]
pub fn energia_abaixo(amostras: &[f32], inicio_s: f32, corte_hz: f32) -> f32 {
    const N: usize = 4096;
    let ini = ((inicio_s + 0.03) * TAXA as f32).max(0.0) as usize;
    let fim = (ini + N).min(amostras.len());
    if fim <= ini + 512 {
        return 0.0;
    }
    let seg = &amostras[ini..fim];
    let n = seg.len();
    let mut buffer: Vec<Complex<f32>> = (0..n)
        .map(|i| {
            let janela = 0.5 - 0.5 * (2.0 * std::f32::consts::PI * i as f32 / n as f32).cos();
            Complex::new(seg[i] * janela, 0.0)
        })
        .collect();
    FftPlanner::<f32>::new()
        .plan_fft_forward(n)
        .process(&mut buffer);
    let df = TAXA as f32 / n as f32;
    let mut baixa = 0.0f32;
    let mut total = 0.0f32;
    for (k, c) in buffer.iter().enumerate().take(n / 2 + 1) {
        let p = c.norm_sqr();
        total += p;
        if k as f32 * df < corte_hz {
            baixa += p;
        }
    }
    if total > 0.0 { baixa / total } else { 0.0 }
}

/// A caixa que identifica a **guitarra DI limpa** (pickup cru, notas graves):
/// ataque limpo, centroide escuro e AM baixo. Medida em 2026-12-13: pega o DI
/// (57% das notas) e **nenhum piano** (máx. 11,7%) ou violão (máx. 14,3%).
#[must_use]
pub fn na_caixa_do_di(atk: f32, cen: f32, am: f32) -> bool {
    atk < 1e-5 && cen < 500.0 && am < 1.0
}

/// Fração de notas na caixa do DI; ≥ 0,30 identifica a guitarra.
#[must_use]
pub fn fracao_na_caixa_do_di(atk: &[f32], cen: &[f32], am: &[f32]) -> f32 {
    let n = atk.len().min(cen.len()).min(am.len());
    if n == 0 {
        return 0.0;
    }
    let dentro = (0..n)
        .filter(|&i| na_caixa_do_di(atk[i], cen[i], am[i]))
        .count();
    dentro as f32 / n as f32
}

/// Agrega as probabilidades por nota aplicando o gate de registro:
/// as classes de corda (aço, elétrica, nylon — índices 0, 1, 2) só somam notas
/// com evidência de corda; o piano (índice 3) soma todas. Devolve a tripla
/// `(p_piano, p4, tem_evidencia_de_corda)`.
#[must_use]
pub fn agregar_com_gate(
    binario: &[Vec<f32>],
    quatro: &[Vec<f32>],
    evidencia_corda: &[bool],
) -> (f32, [f32; 4], bool) {
    let total = binario.len() as f32;
    let p_piano = binario
        .iter()
        .map(|p| p.get(1).copied().unwrap_or(0.0))
        .sum::<f32>()
        / total;
    let mut p4 = [0.0f32; 4];
    for (i, valor) in p4.iter_mut().enumerate() {
        *valor = quatro
            .iter()
            .enumerate()
            .filter(|(j, _)| i == 3 || evidencia_corda.get(*j).copied().unwrap_or(false))
            .map(|(_, p)| p.get(i).copied().unwrap_or(0.0))
            .sum::<f32>()
            / total;
    }
    (p_piano, p4, evidencia_corda.iter().any(|&c| c))
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::HashMap;

    fn audio_sintetico() -> Audio {
        let taxa = TAXA;
        let n = 13_230usize;
        let amostras = (0..n)
            .map(|i| {
                let t = i as f32 / taxa as f32;
                let tau = std::f32::consts::TAU;
                0.5 * (tau * 220.0 * t).sin()
                    + 0.25 * (tau * 440.0 * t + 0.7).sin()
                    + 0.1 * (tau * 1320.0 * t + 1.3).sin()
            })
            .collect();
        Audio {
            metadados: HashMap::new(),
            taxa,
            canais: 1,
            amostras,
        }
    }

    #[test]
    fn energia_abaixo_nao_bloqueia_c2_nem_d2() {
        let seno = |f: f32| -> Vec<f32> {
            (0..4096)
                .map(|i| (std::f32::consts::TAU * f * i as f32 / TAXA as f32).sin())
                .collect()
        };
        // Baixo/contrabaixo (E1, A#1): bloqueia.
        assert!(energia_abaixo(&seno(41.2), 0.0, 55.0) > 0.5);
        assert!(energia_abaixo(&seno(58.3), 0.0, 55.0) > 0.05);
        // Guitarra em C2 e violão em D2: NÃO bloqueia.
        assert!(energia_abaixo(&seno(65.4), 0.0, 55.0) < 0.05);
        assert!(energia_abaixo(&seno(73.4), 0.0, 55.0) < 0.05);
    }

    #[test]
    fn a_caixa_do_di_pega_o_di_e_nao_o_piano() {
        assert!(na_caixa_do_di(1e-6, 361.0, 0.25));
        assert!(!na_caixa_do_di(1e-6, 525.0, 2.03));
        assert!(!na_caixa_do_di(1e-4, 472.0, 1.04));
        assert_eq!(
            fracao_na_caixa_do_di(&[1e-6; 3], &[360.0; 3], &[0.2; 3]),
            1.0
        );
        assert_eq!(
            fracao_na_caixa_do_di(&[1e-6; 3], &[600.0; 3], &[0.2; 3]),
            0.0
        );
    }

    #[test]
    fn o_gate_tira_a_corda_das_notas_sem_evidencia() {
        let bin = vec![vec![0.9, 0.1], vec![0.2, 0.8]];
        let qua = vec![vec![0.8, 0.1, 0.05, 0.05], vec![0.1, 0.1, 0.1, 0.7]];
        let (pp, p4, tem) = agregar_com_gate(&bin, &qua, &[true, false]);
        assert!(tem);
        assert!((pp - 0.45).abs() < 1e-6);
        assert!((p4[0] - 0.4).abs() < 1e-6);
        assert!((p4[3] - 0.375).abs() < 1e-6);
        let (_, _, tem2) = agregar_com_gate(&bin, &qua, &[false, false]);
        assert!(!tem2);
    }

    #[test]
    fn features_batem_com_o_dourado_do_treino() {
        let esperado: Vec<f32> =
            serde_json::from_str(include_str!("../tests/fixtures/identidade50.json"))
                .expect("fixture");
        let audio = audio_sintetico();
        let obtido = features_da_nota(&audio, 0.0, 0.6);
        assert_eq!(obtido.len(), N_FEATURES);
        let mut maior = 0.0f32;
        let mut onde = 0;
        for (i, (a, b)) in esperado.iter().zip(&obtido).enumerate() {
            let d = (a - b).abs() / a.abs().max(1.0);
            if d > maior {
                maior = d;
                onde = i;
            }
        }
        assert!(
            maior < 2e-2,
            "maior diferença relativa {maior} no índice {onde}: esperado {} obtido {}",
            esperado[onde],
            obtido[onde]
        );
    }

    #[test]
    fn residuo_da_nota_e_finito_e_separa_ruido_de_tonal() {
        let sr = TAXA as f32;
        let n = (0.8 * sr) as usize;
        let mut tonal = vec![0.0f32; n];
        for (i, v) in tonal.iter_mut().enumerate() {
            if i >= (0.05 * sr) as usize {
                let t = i as f32 / sr;
                *v = 0.4 * (std::f32::consts::TAU * 220.0 * t).sin();
            }
        }
        let mut ruidoso = tonal.clone();
        let inicio = (0.05 * sr) as usize;
        let fim = (0.08 * sr) as usize;
        for (campo, i) in ruidoso[inicio..fim].iter_mut().zip(inicio..fim) {
            // ruído pseudoaleatório determinístico no ataque
            let x = (i as f32 * 12.9898).sin() * 43_758.547_f32;
            *campo += 0.5 * (x - x.floor() - 0.5);
        }
        let a = residuo_da_nota(&tonal, 0.05);
        let b = residuo_da_nota(&ruidoso, 0.05);
        for v in a.iter().chain(b.iter()) {
            assert!(v.is_finite(), "resíduo deveria ser finito: {v:?}");
        }
        assert!(
            b[0] > a[0],
            "ataque ruidoso tem flatness maior: {a:?} x {b:?}"
        );
        assert!(b[2] > a[2], "ruído alto sobe perc_hi: {a:?} x {b:?}");
        let f = features_com_residuo_da_nota(&tonal, 0.05);
        assert_eq!(f.len(), N_FEATURES_COM_RESIDUO);
        assert!(f.iter().all(|v| v.is_finite()));
    }
}
