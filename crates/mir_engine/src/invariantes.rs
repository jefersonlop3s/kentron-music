//! Invariantes de ataque, inarmonicidade e cadeia (2026-12-13).
//!
//! Porte fiel do `invariantes_audio.py` que treinou o v3: as 10 features que a
//! cadeia de captação não move (B, desvio do H8, nparc, entalhe H7–H9,
//! decaimentos, curvatura, AM, ataque) e a flatness do ataque. O contrato é o
//! mesmo: áudio a 22,05 kHz, janela de 0,6 s a partir do onset, f0 vindo do
//! MIDI da nota. O teste dourado compara com o Python nas mesmas notas.
//!
//! O B é o coeficiente de rigidez (`f_n = nF√(1 + B n²)`); o AM é o desvio do
//! envelope em torno do ajuste quadrático (batimento). O primeiro é invariante à
//! cadeia; o segundo, não — por isso os dois entram separados.

use rustfft::FftPlanner;
use rustfft::num_complex::Complex;

use crate::wav::Audio;

/// Taxa do modelo.
pub const TAXA: u32 = 22_050;

/// Um parcial (n, frequência Hz, amplitude dB).
type Parcial = (f32, f32, f32);
/// (F0, B, nº de parciais usados no ajuste robusto, parciais).
type Estimativa = (f32, f32, usize, Vec<Parcial>);
/// Nomes na ordem em que o modelo v3 espera.
pub const INVARIANTES: [&str; 10] = [
    "f_inarm_logb",
    "f_desvio_h8_cents",
    "f_inarm_nparc",
    "f_entalhe_h7_9_db",
    "f_decai_h1_db_s",
    "f_decai_h2_4_db_s",
    "f_curvatura_decai",
    "f_am_desvio_db",
    "f_ataque_ms",
    "f_ataque_flatness",
];

/// Hann simétrica (`np.hanning`), usada no espectro do B.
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

/// Hann periódica (`scipy.signal.stft`), usada nos envelopes.
fn hann_periodica(n: usize) -> Vec<f32> {
    (0..n)
        .map(|i| {
            let x = std::f32::consts::PI * 2.0 * i as f32 / n as f32;
            0.5 - 0.5 * x.cos()
        })
        .collect()
}

fn proxima_potencia(n: usize) -> usize {
    n.next_power_of_two()
}

/// Espectro em dB com zero-padding 4× e Hann simétrica.
fn espectro(seg: &[f32]) -> (Vec<f32>, Vec<f32>, f32) {
    let n = proxima_potencia(seg.len() * 4);
    let janela = hann_simetrica(seg.len());
    let mut buffer: Vec<Complex<f32>> = (0..n)
        .map(|i| {
            let v = if i < seg.len() {
                seg[i] * janela[i]
            } else {
                0.0
            };
            Complex::new(v, 0.0)
        })
        .collect();
    let mut plano = FftPlanner::<f32>::new();
    plano.plan_fft_forward(n).process(&mut buffer);
    let df = TAXA as f32 / n as f32;
    let mut db = Vec::with_capacity(n / 2 + 1);
    let mut fr = Vec::with_capacity(n / 2 + 1);
    for (k, c) in buffer.iter().take(n / 2 + 1).enumerate() {
        db.push(20.0 * (c.norm() + 1e-12).log10());
        fr.push(k as f32 * df);
    }
    (db, fr, df)
}

/// Pico interpolado com proeminência (o `_pico` do Python).
fn pico(db: &[f32], fr: &[f32], fc: f32, meia: f32, f0: f32) -> Option<(f32, f32)> {
    let df = fr[1] - fr[0];
    let lo = (1.0f32.max((fc - meia) / df)) as usize;
    let hi = ((db.len() - 2) as f32).min((fc + meia) / df) as usize;
    if hi <= lo + 2 {
        return None;
    }
    let mut k = lo;
    for i in lo..hi {
        if db[i] > db[k] {
            k = i;
        }
    }
    if k <= lo || k >= hi - 1 {
        return None;
    }
    let (a, b, c) = (db[k - 1], db[k], db[k + 1]);
    let den = a - 2.0 * b + c;
    let p = if den != 0.0 { 0.5 * (a - c) / den } else { 0.0 };
    let f = fr[k] + p * df;
    let amp = b - 0.25 * (a - c) * p;
    let blo = (1.0f32.max((fc - 0.5 * f0) / df)) as usize;
    let bhi = ((db.len() - 1) as f32).min((fc + 0.5 * f0) / df) as usize;
    if bhi <= blo {
        return None;
    }
    let mut piso: Vec<f32> = db[blo..bhi].to_vec();
    piso.sort_by(|x, y| x.partial_cmp(y).unwrap_or(std::cmp::Ordering::Equal));
    let mediana = piso[piso.len() / 2];
    if amp - mediana < 12.0 {
        return None;
    }
    Some((f, amp))
}

/// Ajuste B por mínimos quadrados ponderados com 3 iterações robustas.
fn ajuste_b(parc: &[Parcial]) -> (f32, f32, usize) {
    let n = parc.len();
    let mut manter = vec![true; n];
    let mut coef = (0.0f32, 0.0f32);
    for _ in 0..3 {
        // y = (f/n)²; x = n²; pesos = 10^(a/20).
        let mut s0 = 0.0f32;
        let mut s1 = 0.0f32;
        let mut s2 = 0.0f32;
        let mut t0 = 0.0f32;
        let mut t1 = 0.0f32;
        for (i, &(nn, ff, aa)) in parc.iter().enumerate() {
            if !manter[i] {
                continue;
            }
            let w = 10f32.powf(aa / 20.0);
            let x = nn * nn;
            let y = (ff / nn).powi(2);
            s0 += w;
            s1 += w * x;
            s2 += w * x * x;
            t0 += w * y;
            t1 += w * x * y;
        }
        let det = s0 * s2 - s1 * s1;
        if det.abs() < 1e-12 {
            break;
        }
        let a = (t0 * s2 - t1 * s1) / det;
        let b = (s0 * t1 - s1 * t0) / det;
        coef = (a, b);
        // resíduos
        let mut res = Vec::with_capacity(n);
        for &(nn, ff, _) in parc {
            let x = nn * nn;
            let y = (ff / nn).powi(2);
            res.push(y - (a + b * x));
        }
        let usados: Vec<f32> = res
            .iter()
            .zip(&manter)
            .filter_map(|(r, &m)| if m { Some(*r) } else { None })
            .collect();
        let med = mediana(&usados);
        let desv: Vec<f32> = usados.iter().map(|r| (r - med).abs()).collect();
        let mad = mediana(&desv) + 1e-12;
        let novo: Vec<bool> = res.iter().map(|r| r.abs() < 4.0 * 1.4826 * mad).collect();
        let conta = novo.iter().filter(|&&v| v).count();
        if conta < 3 || novo == manter {
            break;
        }
        manter = novo;
    }
    let (a, b) = coef;
    let f2 = a.max(1e-9);
    let f = f2.sqrt();
    let bb = (b / f2).max(0.0);
    (f, bb, manter.iter().filter(|&&v| v).count())
}

/// Estima B e a lista de parciais (n, f, amp) da nota.
fn estimar_inarmonicidade(
    x: &[f32],
    f0: f32,
    t0: f32,
    janela: f32,
    n_max: usize,
    pos_ataque: f32,
) -> Option<Estimativa> {
    let i0 = ((t0 + pos_ataque) * TAXA as f32) as usize;
    let fim = i0 + (janela * TAXA as f32) as usize;
    if fim > x.len() || fim - i0 < (0.15 * TAXA as f32) as usize {
        return None;
    }
    let (db, fr, _) = espectro(&x[i0..fim]);
    let mut parc = Vec::new();
    let (mut f, mut b) = (f0, 0.0f32);
    for n in 1..=n_max {
        let pred = n as f32 * f * (1.0 + b * n as f32 * n as f32).sqrt();
        if pred > 0.45 * TAXA as f32 {
            break;
        }
        let meia = (if parc.len() < 3 { 0.12 } else { 0.06 }) * f0 + 0.002 * pred;
        if let Some((pf, amp)) = pico(&db, &fr, pred, meia, f0) {
            parc.push((n as f32, pf, amp));
            if parc.len() >= 3 {
                let (nf, nb, _) = ajuste_b(&parc);
                f = nf;
                b = nb;
            }
        }
    }
    if parc.len() < 4 {
        return None;
    }
    let (nf, nb, nuse) = ajuste_b(&parc);
    Some((nf, nb, nuse, parc))
}

/// Envelopes dos parciais (STFT 2048/256, Hann periódica).
fn envelopes_parciais(
    x: &[f32],
    freqs: &[f32],
    t0: f32,
    dur: f32,
) -> Option<(Vec<f32>, Vec<Vec<f32>>)> {
    const NFFT: usize = 2048;
    const HOP: usize = 256;
    let i0 = (t0 * TAXA as f32) as usize;
    let fim = i0 + (dur * TAXA as f32) as usize + NFFT;
    if fim > x.len() || fim - i0 < NFFT + 4 * HOP {
        return None;
    }
    let seg = &x[i0..fim];
    let janela = hann_periodica(NFFT);
    let frames = 1 + (seg.len() - NFFT) / HOP;
    let mut plano = FftPlanner::<f32>::new();
    let fft = plano.plan_fft_forward(NFFT);
    let df = TAXA as f32 / NFFT as f32;
    let mut t = Vec::with_capacity(frames);
    let mut env = vec![Vec::with_capacity(frames); freqs.len()];
    for frame in 0..frames {
        let inicio = frame * HOP;
        let mut buffer: Vec<Complex<f32>> = (0..NFFT)
            .map(|i| Complex::new(seg[inicio + i] * janela[i], 0.0))
            .collect();
        fft.process(&mut buffer);
        let mags: Vec<f32> = buffer[..NFFT / 2 + 1]
            .iter()
            .map(|c| 20.0 * (c.norm() + 1e-12).log10())
            .collect();
        for (j, &fc) in freqs.iter().enumerate() {
            let k = (fc / df).round() as isize;
            let lo = (k - 2).max(1) as usize;
            let hi = ((k + 3) as usize).min(mags.len() - 1);
            let mut melhor = f32::NEG_INFINITY;
            for &v in &mags[lo..hi] {
                if v > melhor {
                    melhor = v;
                }
            }
            env[j].push(melhor);
        }
        t.push(frame as f32 * HOP as f32 / TAXA as f32);
    }
    Some((t, env))
}

#[allow(clippy::needless_range_loop)]
fn polyfit(x: &[f32], y: &[f32], grau: usize) -> Vec<f32> {
    let m = grau + 1;
    let mut ata = vec![vec![0.0f32; m]; m];
    let mut atb = vec![0.0f32; m];
    for (i, (&xi, &yi)) in x.iter().zip(y).enumerate() {
        let _ = i;
        let mut pot = 1.0f32;
        for r in 0..m {
            atb[r] += yi * pot;
            let mut pot2 = 1.0f32;
            for c in 0..m {
                ata[r][c] += pot * pot2;
                pot2 *= xi;
            }
            pot *= xi;
        }
    }
    // eliminação de Gauss
    for col in 0..m {
        let mut piv = col;
        for r in col + 1..m {
            if ata[r][col].abs() > ata[piv][col].abs() {
                piv = r;
            }
        }
        ata.swap(col, piv);
        atb.swap(col, piv);
        let d = ata[col][col];
        if d.abs() < 1e-12 {
            return vec![f32::NAN; m];
        }
        for c in col..m {
            ata[col][c] /= d;
        }
        atb[col] /= d;
        for r in 0..m {
            if r != col {
                let fator = ata[r][col];
                for c in col..m {
                    ata[r][c] -= fator * ata[col][c];
                }
                atb[r] -= fator * atb[col];
            }
        }
    }
    atb
}

/// Mediana como `np.median`: média dos dois centrais quando o número é par.
fn mediana(v: &[f32]) -> f32 {
    let mut c: Vec<f32> = v.to_vec();
    c.sort_by(|x, y| x.partial_cmp(y).unwrap_or(std::cmp::Ordering::Equal));
    let n = c.len();
    if n == 0 {
        return f32::NAN;
    }
    if n % 2 == 1 {
        c[n / 2]
    } else {
        0.5 * (c[n / 2 - 1] + c[n / 2])
    }
}

fn media(v: &[f32]) -> f32 {
    let vals: Vec<f32> = v.iter().copied().filter(|x| x.is_finite()).collect();
    if vals.is_empty() {
        f32::NAN
    } else {
        vals.iter().sum::<f32>() / vals.len() as f32
    }
}

/// Decaimento H1, H2–H4, curvatura e AM.
fn decaimento(x: &[f32], parc: &[Parcial], t0: f32, dur: f32) -> [f32; 4] {
    let freqs: Vec<f32> = parc.iter().take(6).map(|p| p.1).collect();
    let Some((t, env)) = envelopes_parciais(x, &freqs, t0, dur) else {
        return [f32::NAN; 4];
    };
    let topo = env
        .iter()
        .flat_map(|e| e.iter().copied())
        .fold(f32::NEG_INFINITY, f32::max);
    let mut inc = Vec::new();
    let mut curv = Vec::new();
    let mut am = Vec::new();
    for e in &env {
        let limite = 3.max(e.len() / 5);
        let mut k = 0;
        for i in 0..limite {
            if e[i] > e[k] {
                k = i;
            }
        }
        let tt: Vec<f32> = t[k..].iter().map(|v| v - t[k]).collect();
        let ee = &e[k..];
        if tt.len() < 10 || ee.iter().copied().fold(f32::NEG_INFINITY, f32::max) < topo - 45.0 {
            inc.push(f32::NAN);
            curv.push(f32::NAN);
            am.push(f32::NAN);
            continue;
        }
        let c1 = polyfit(&tt, ee, 1);
        inc.push(c1[1]);
        let meio = tt.len() / 2;
        let s1 = polyfit(&tt[..meio], &ee[..meio], 1);
        let s2 = polyfit(&tt[meio..], &ee[meio..], 1);
        curv.push(s2[1] - s1[1]);
        let c2 = polyfit(&tt, ee, 2);
        let mut desvios = Vec::with_capacity(tt.len());
        for (i, &tv) in tt.iter().enumerate() {
            let ajuste = c2[0] + c2[1] * tv + c2[2] * tv * tv;
            desvios.push(ee[i] - ajuste);
        }
        let media_d = desvios.iter().sum::<f32>() / desvios.len() as f32;
        let var = desvios.iter().map(|d| (d - media_d).powi(2)).sum::<f32>() / desvios.len() as f32;
        am.push(var.sqrt());
    }
    [
        inc.first().copied().unwrap_or(f32::NAN),
        media(&inc[1..inc.len().min(4)]),
        media(&curv),
        media(&am),
    ]
}

/// Entalhe H7–H9 contra o envelope suave.
fn entalhe(parc: &[Parcial]) -> f32 {
    if parc.len() < 6 {
        return f32::NAN;
    }
    let n: Vec<f32> = parc.iter().map(|p| p.0).collect();
    let a: Vec<f32> = parc.iter().map(|p| p.2).collect();
    let logn: Vec<f32> = n.iter().map(|v| v.log2()).collect();
    let c = polyfit(&logn, &a, 1);
    if !c[1].is_finite() {
        return f32::NAN;
    }
    let mut alvo = Vec::new();
    let mut resto = Vec::new();
    for (i, &nv) in n.iter().enumerate() {
        let r = a[i] - (c[0] + c[1] * logn[i]);
        if (nv - 7.0).abs() < 0.5 || (nv - 8.0).abs() < 0.5 || (nv - 9.0).abs() < 0.5 {
            alvo.push(r);
        } else {
            resto.push(r);
        }
    }
    if alvo.is_empty() || resto.is_empty() {
        return f32::NAN;
    }
    let med = mediana(&resto);
    alvo.iter().copied().fold(f32::INFINITY, f32::min) - med
}

/// Ataque (10–90%) e flatness dos 30 ms.
#[allow(clippy::needless_range_loop)]
fn ataque(x: &[f32], t0: f32) -> (f32, f32) {
    let i0 = ((t0 - 0.02) * TAXA as f32).max(0.0) as usize;
    let fim = i0 + (0.2 * TAXA as f32) as usize;
    if fim > x.len() || fim - i0 < (0.06 * TAXA as f32) as usize {
        return (f32::NAN, f32::NAN);
    }
    let seg = &x[i0..fim];
    let fr = (0.005 * TAXA as f32) as usize;
    let mut rms = vec![0.0f32; seg.len()];
    for i in 0..seg.len() {
        let lo = i.saturating_sub(fr / 2);
        let hi = (i + fr / 2).min(seg.len());
        let soma: f32 = seg[lo..hi].iter().map(|v| v * v).sum();
        rms[i] = (soma / (hi - lo) as f32).sqrt();
    }
    let mut k = 0;
    for i in 0..rms.len() {
        if rms[i] > rms[k] {
            k = i;
        }
    }
    let pk = rms[k] + 1e-12;
    let mut t10 = 0;
    for i in 0..=k {
        if rms[i] >= 0.1 * pk {
            t10 = i;
            break;
        }
    }
    let mut t90 = 0;
    for i in 0..=k {
        if rms[i] >= 0.9 * pk {
            t90 = i;
            break;
        }
    }
    let ms = 1000.0 * (t90 as f32 - t10 as f32) / TAXA as f32;
    let j0 = (0.02 * TAXA as f32) as usize;
    let n30 = (0.03 * TAXA as f32) as usize;
    if j0 + n30 > seg.len() {
        return (ms, f32::NAN);
    }
    let s30 = &seg[j0..j0 + n30];
    let janela = hann_simetrica(s30.len());
    // o Python usa rfft do comprimento exato (sem zero-pad) na flatness
    let n = s30.len();
    let mut buffer: Vec<Complex<f32>> = (0..n)
        .map(|i| {
            let v = if i < s30.len() {
                s30[i] * janela[i]
            } else {
                0.0
            };
            Complex::new(v, 0.0)
        })
        .collect();
    let mut plano = FftPlanner::<f32>::new();
    plano.plan_fft_forward(n).process(&mut buffer);
    let potencia: Vec<f32> = buffer[..n / 2 + 1]
        .iter()
        .map(|c| c.norm_sqr() + 1e-20)
        .collect();
    let aritmetica = potencia.iter().sum::<f32>() / potencia.len() as f32;
    let geometrica = (potencia.iter().map(|p| p.ln()).sum::<f32>() / potencia.len() as f32).exp();
    (ms, geometrica / aritmetica)
}

/// As 10 features cruas da nota, na ordem de [`INVARIANTES`].
///
/// `midi` é a altura da nota; `inicio_s` é o onset. A taxa é convertida para
/// [`TAXA`] quando necessário. Nota sem material suficiente devolve `NaN` nas
/// features que dependem do ajuste — o chamador deve abster, não preencher.
#[must_use]
pub fn invariantes_da_nota(audio: &Audio, inicio_s: f32, midi: f32) -> [f32; 10] {
    let amostras = if audio.taxa == TAXA {
        audio.amostras.clone()
    } else {
        crate::resample::reamostrar(&audio.amostras, audio.taxa, TAXA)
    };
    invariantes_do_audio(&amostras, inicio_s, midi)
}

/// Os 10 invariantes de uma nota sobre amostras **já em [`TAXA`]** (sem reamostrar).
#[must_use]
pub fn invariantes_do_audio(amostras: &[f32], inicio_s: f32, midi: f32) -> [f32; 10] {
    let f0 = 440.0 * 2f32.powf((midi - 69.0) / 12.0);
    let Some((_, b, nuse, parc)) = estimar_inarmonicidade(amostras, f0, inicio_s, 0.6, 14, 0.03)
    else {
        return [f32::NAN; 10];
    };
    let logb = if b > 0.0 && b.is_finite() {
        b.log10()
    } else {
        f32::NAN
    };
    let desvio_h8 = if b.is_finite() {
        1200.0 * (1.0 + b * 64.0).sqrt().log2()
    } else {
        f32::NAN
    };
    let nparc = nuse as f32;
    let ent = entalhe(&parc);
    let dec = decaimento(amostras, &parc, inicio_s, 0.6);
    let (atk_ms, atk_flat) = ataque(amostras, inicio_s);
    [
        logb, desvio_h8, nparc, ent, dec[0], dec[1], dec[2], dec[3], atk_ms, atk_flat,
    ]
}

/// Ajuste polinomial exposto só para diagnóstico.
#[doc(hidden)]
#[must_use]
pub fn polyfit_depurar(x: &[f32], y: &[f32], grau: usize) -> Vec<f32> {
    polyfit(x, y, grau)
}

/// Entalhe exposto só para diagnóstico.
#[doc(hidden)]
#[must_use]
pub fn entalhe_depurar(parc: &[Parcial]) -> f32 {
    entalhe(parc)
}

/// Segmento de 0,2 s do ataque (já reamostrado) — diagnóstico da flatness.
#[doc(hidden)]
#[must_use]
pub fn segmento_ataque_depurar(audio: &Audio, inicio_s: f32) -> Vec<f32> {
    let amostras = if audio.taxa == TAXA {
        audio.amostras.clone()
    } else {
        crate::resample::reamostrar(&audio.amostras, audio.taxa, TAXA)
    };
    let i0 = ((inicio_s - 0.02) * TAXA as f32).max(0.0) as usize;
    let fim = (i0 + (0.2 * TAXA as f32) as usize).min(amostras.len());
    amostras[i0..fim].to_vec()
}

/// Parciais (n, f, amp) da nota — diagnóstico do ajuste B.
#[doc(hidden)]
#[must_use]
pub fn parciais_da_nota(audio: &Audio, inicio_s: f32, midi: f32) -> Vec<Parcial> {
    let amostras = if audio.taxa == TAXA {
        audio.amostras.clone()
    } else {
        crate::resample::reamostrar(&audio.amostras, audio.taxa, TAXA)
    };
    let f0 = 440.0 * 2f32.powf((midi - 69.0) / 12.0);
    estimar_inarmonicidade(&amostras, f0, inicio_s, 0.6, 14, 0.03)
        .map(|(_, _, _, p)| p)
        .unwrap_or_default()
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::HashMap;

    fn audio_sintetico() -> Audio {
        let n = TAXA as usize;
        let amostras = (0..n)
            .map(|i| {
                let t = i as f32 / TAXA as f32;
                let tau = std::f32::consts::TAU;
                (0.4 * (tau * 261.63 * t).sin()
                    + 0.2 * (tau * 523.26 * t).sin()
                    + 0.1 * (tau * 784.89 * t).sin())
                    * (-2.0 * t).exp()
            })
            .collect();
        Audio {
            metadados: HashMap::new(),
            taxa: TAXA,
            canais: 1,
            amostras,
        }
    }

    #[test]
    fn mediana_e_a_media_dos_centrais_quando_par() {
        // Regressão do golden C4: o `entalhe` usava o central de cima e dava
        // 3,47 dB em vez de 6,79. `np.median` de [1,2,3,4] é 2,5.
        assert!((mediana(&[1.0, 2.0, 3.0, 4.0]) - 2.5).abs() < 1e-6);
        assert!((mediana(&[1.0, 5.0, 3.0]) - 3.0).abs() < 1e-6);
        assert!(mediana(&[]).is_nan());
    }

    #[test]
    fn invariantes_saem_no_intervalo_esperado() {
        let audio = audio_sintetico();
        let v = invariantes_da_nota(&audio, 0.0, 60.0);
        assert_eq!(v.len(), INVARIANTES.len());
        // A senoide de 261,63 Hz tem B ~0; o ajuste pode falhar (NaN) ou dar
        // um valor pequeno — o teste não exige acurácia, só que o contrato
        // devolva 10 valores e que o ataque seja finito.
        assert!(v[2] >= 1.0 && v[2] <= 14.0, "nparc fora de 1..=14");
        assert!(v[8].is_finite(), "ataque_ms deveria ser finito");
        assert!(v[9].is_finite(), "ataque_flatness deveria ser finito");
    }
}
