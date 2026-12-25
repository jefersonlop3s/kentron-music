//! Dinâmica e pressão sonora por EBU R128.
//!
//! Implementa a pesagem K (dois biquads: prateleira de agudos + passa-alta RLB),
//! o loudness em blocos de 400 ms com 75% de sobreposição, o **portão** absoluto
//! (−70 LUFS) e relativo (−10 LU), a faixa de volume (LRA) por percentis e o
//! pico de amostra e **pico verdadeiro** (4× sobreamostragem com sinc janelado).
//!
//! Verificação: o valor integrado é comparado com o filtro `ebur128` do
//! `ffmpeg` no teste de integração — dois medidores independentes no mesmo sinal.
//! `pico_amostra_dbfs` continua sendo o pico das amostras; `pico_verdadeiro_dbfs`
//! é o estimador de pico entre amostras (4× para cima, fases 1/4, 1/2 e 3/4),
//! exposto separado para o relatório não misturar os dois números.

use serde::Serialize;

const OFFSET: f64 = -0.691;

/// Biquad direto, forma II transposta.
#[derive(Debug, Clone, Copy)]
struct Biquad {
    b: [f64; 3],
    a: [f64; 3],
}

impl Biquad {
    fn aplicar(self, entrada: &[f32]) -> Vec<f32> {
        let mut saida = Vec::with_capacity(entrada.len());
        let (mut z1, mut z2) = (0.0f64, 0.0f64);
        for &x in entrada {
            let x = f64::from(x);
            let y = self.b[0] * x + z1;
            z1 = self.b[1] * x - self.a[1] * y + z2;
            z2 = self.b[2] * x - self.a[2] * y;
            saida.push(y as f32);
        }
        saida
    }
}

/// Prateleira de agudos da pesagem K (parâmetros do ITU-R BS.1770).
fn prateleira(taxa: f64) -> Biquad {
    let (f0, g, q) = (1681.974450955533, 3.999843853973347, 0.7071752369554196);
    let k = (std::f64::consts::PI * f0 / taxa).tan();
    let vh = 10f64.powf(g / 20.0);
    let vb = vh.powf(0.499_666_774_154_541_6);
    let a0 = 1.0 + k / q + k * k;
    Biquad {
        b: [
            (vh + vb * k / q + k * k) / a0,
            2.0 * (k * k - vh) / a0,
            (vh - vb * k / q + k * k) / a0,
        ],
        a: [1.0, 2.0 * (k * k - 1.0) / a0, (1.0 - k / q + k * k) / a0],
    }
}

/// Passa-alta RLB da pesagem K.
fn passa_alta(taxa: f64) -> Biquad {
    let (f0, q) = (38.135_470_876_024_44, 0.500_327_037_323_877_3);
    let k = (std::f64::consts::PI * f0 / taxa).tan();
    let a0 = 1.0 + k / q + k * k;
    Biquad {
        b: [1.0, -2.0, 1.0],
        a: [1.0, 2.0 * (k * k - 1.0) / a0, (1.0 - k / q + k * k) / a0],
    }
}

/// Loudness de cada bloco, em LUFS: `(segundo, LUFS)`.
fn blocos_lufs(pesado: &[f32], taxa: u32, janela_s: f64, passo_s: f64) -> Vec<(f64, f64)> {
    let janela = ((janela_s * f64::from(taxa)) as usize).max(1);
    let passo = ((passo_s * f64::from(taxa)) as usize).max(1);
    let mut saida = Vec::new();
    let mut inicio = 0usize;
    while inicio + janela <= pesado.len() {
        let soma: f64 = pesado[inicio..inicio + janela]
            .iter()
            .map(|&x| f64::from(x) * f64::from(x))
            .sum();
        let media = soma / janela as f64;
        if media > 0.0 {
            // Um canal (mono), peso G = 1.0.
            saida.push((
                inicio as f64 / f64::from(taxa),
                OFFSET + 10.0 * media.log10(),
            ));
        }
        inicio += passo;
    }
    saida
}

/// Integrado com portão absoluto e relativo (EBU R128).
fn integrado(blocos: &[(f64, f64)]) -> f64 {
    let acima_absoluto: Vec<f64> = blocos
        .iter()
        .map(|&(_, l)| l)
        .filter(|&l| l > -70.0)
        .collect();
    if acima_absoluto.is_empty() {
        return f64::NEG_INFINITY;
    }
    let media_abs: f64 = acima_absoluto.iter().sum::<f64>() / acima_absoluto.len() as f64;
    let relativo = media_abs - 10.0;
    let acima_relativo: Vec<f64> = acima_absoluto
        .into_iter()
        .filter(|&l| l > relativo)
        .collect();
    if acima_relativo.is_empty() {
        return f64::NEG_INFINITY;
    }
    acima_relativo.iter().sum::<f64>() / acima_relativo.len() as f64
}

/// Faixa de volume (LRA) a partir dos blocos de curto prazo.
fn lra(curto: &[(f64, f64)]) -> f64 {
    let mut valores: Vec<f64> = curto
        .iter()
        .map(|&(_, l)| l)
        .filter(|&l| l > -70.0)
        .collect();
    if valores.len() < 2 {
        return 0.0;
    }
    valores.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
    let media: f64 = valores.iter().sum::<f64>() / valores.len() as f64;
    let gate = media - 20.0;
    let filtrados: Vec<f64> = valores.iter().copied().filter(|&v| v > gate).collect();
    if filtrados.len() < 2 {
        return 0.0;
    }
    let baixo = filtrados[(filtrados.len() as f64 * 0.10) as usize];
    let alto = filtrados[((filtrados.len() as f64 * 0.95) as usize).min(filtrados.len() - 1)];
    (alto - baixo).max(0.0)
}

/// Resultado da análise dinâmica.
#[derive(Debug, Clone, Serialize)]
pub struct Dynamics {
    /// Loudness integrado, em LUFS.
    pub lufs_integrado: f64,
    /// Faixa de volume, em LU.
    pub lra_lu: f64,
    /// Pico de amostra, em dBFS.
    pub pico_amostra_dbfs: f64,
    /// Pico verdadeiro estimado por sobreamostragem 4×, em dBFS (dBTP).
    pub pico_verdadeiro_dbfs: f64,
    /// Curva de curto prazo (3 s), amostrada a cada segundo: `(segundo, LUFS)`.
    pub curva_curto_prazo: Vec<(f64, f64)>,
    /// Instante do trecho mais alto, em segundos.
    pub mais_alto_s: f64,
    /// Instante do trecho mais baixo (acima do portão), em segundos.
    pub mais_baixo_s: f64,
}

struct DinamicaBase {
    lufs_integrado: f64,
    lra_lu: f64,
    pico_amostra_dbfs: f64,
    curva_curto_prazo: Vec<(f64, f64)>,
    mais_alto_s: f64,
    mais_baixo_s: f64,
}

fn dinamica_base(amostras: &[f32], taxa: u32) -> DinamicaBase {
    let taxa_f = f64::from(taxa.max(1));
    let pesado = passa_alta(taxa_f).aplicar(&prateleira(taxa_f).aplicar(amostras));
    let curtos = blocos_lufs(&pesado, taxa, 3.0, 1.0);
    let integrado_lufs = integrado(&blocos_lufs(&pesado, taxa, 0.4, 0.1));

    let mut mais_alto = (0.0f64, f64::NEG_INFINITY);
    let mut mais_baixo = (0.0f64, f64::INFINITY);
    for &(t, l) in &curtos {
        if l > mais_alto.1 {
            mais_alto = (t, l);
        }
        if l < mais_baixo.1 {
            mais_baixo = (t, l);
        }
    }

    let pico = amostras
        .iter()
        .fold(0.0f64, |m, &x| m.max(f64::from(x).abs()));
    DinamicaBase {
        lufs_integrado: integrado_lufs,
        lra_lu: lra(&curtos),
        pico_amostra_dbfs: if pico > 0.0 {
            20.0 * pico.log10()
        } else {
            f64::NEG_INFINITY
        },
        curva_curto_prazo: curtos,
        mais_alto_s: mais_alto.0,
        mais_baixo_s: if mais_baixo.1.is_finite() {
            mais_baixo.0
        } else {
            0.0
        },
    }
}

/// Meia-largura do sinc janelado da sobreamostragem 4× do pico verdadeiro
/// (33 taps por fase): mediu o pico de um seno em fs/4 com fase 45° em
/// −1,93 dBFS (o analítico é −1,94) e segura 19 kHz sem o overshoot de janelas
/// curtas. O filtro é o mesmo `sinc × Blackman` da reamostragem.
const MEIA_JANELA_PICO: isize = 16;

fn pico_verdadeiro(amostras: &[f32]) -> f64 {
    use crate::resample::{blackman, sinc};
    let mut max = amostras
        .iter()
        .fold(0.0f64, |m, &x| m.max(f64::from(x).abs()));
    let n = amostras.len();
    if n == 0 {
        return 0.0;
    }
    let h = MEIA_JANELA_PICO as f64;
    for fase in 1..4 {
        let frac = fase as f64 / 4.0;
        let mut pesos = Vec::with_capacity((2 * MEIA_JANELA_PICO) as usize);
        let mut soma = 0.0f64;
        for k in (-MEIA_JANELA_PICO + 1)..=MEIA_JANELA_PICO {
            let d = frac - k as f64;
            let w = sinc(d) * blackman(d / h);
            pesos.push((k, w));
            soma += w;
        }
        if soma.abs() <= 1e-12 {
            continue;
        }
        for i in 0..n {
            let base = i as isize;
            let mut acc = 0.0f64;
            for &(k, w) in &pesos {
                let j = base + k;
                if j >= 0 && (j as usize) < n {
                    acc += f64::from(amostras[j as usize]) * w;
                }
            }
            let valor = (acc / soma).abs();
            if valor > max {
                max = valor;
            }
        }
    }
    max
}

/// Analisa a dinâmica do sinal mono (inclui o pico verdadeiro 4×).
#[must_use]
pub fn analyze(amostras: &[f32], taxa: u32) -> Dynamics {
    let base = dinamica_base(amostras, taxa);
    let pico_verdadeiro = pico_verdadeiro(amostras);
    Dynamics {
        lufs_integrado: base.lufs_integrado,
        lra_lu: base.lra_lu,
        pico_amostra_dbfs: base.pico_amostra_dbfs,
        pico_verdadeiro_dbfs: if pico_verdadeiro > 0.0 {
            20.0 * pico_verdadeiro.log10()
        } else {
            f64::NEG_INFINITY
        },
        curva_curto_prazo: base.curva_curto_prazo,
        mais_alto_s: base.mais_alto_s,
        mais_baixo_s: base.mais_baixo_s,
    }
}

/// Dinâmica para **stems**: os stems não são o relatório público e repetir a
/// sobreamostragem 4× em seis WAV longos custaria caro; devolve só loudness,
/// LRA e pico de amostra (os campos que `StemDinamica` usa).
#[must_use]
pub(crate) fn analisar_para_stem(amostras: &[f32], taxa: u32) -> (f64, f64, f64) {
    let base = dinamica_base(amostras, taxa);
    (base.lufs_integrado, base.lra_lu, base.pico_amostra_dbfs)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn senoide(freq_hz: f64, fase: f64, amplitude: f64, n: usize) -> Vec<f32> {
        (0..n)
            .map(|i| {
                (amplitude
                    * (2.0 * std::f64::consts::PI * freq_hz * i as f64 / 48_000.0 + fase).sin())
                    as f32
            })
            .collect()
    }

    #[test]
    fn pico_verdadeiro_encontra_o_pico_entre_amostras() {
        // Senoide em fs/4 com fase de 45°: as amostras caem em ±0,8/√2
        // (−4,95 dBFS), mas o pico contínuo é 0,8 (−1,94 dBTP).
        let amostras = senoide(12_000.0, std::f64::consts::FRAC_PI_4, 0.8, 4_800);
        let d = analyze(&amostras, 48_000);
        assert!(
            (d.pico_amostra_dbfs - (-4.95)).abs() < 0.05,
            "pico de amostra: {:.3}",
            d.pico_amostra_dbfs
        );
        assert!(
            (d.pico_verdadeiro_dbfs - (-1.94)).abs() < 0.25,
            "pico verdadeiro: {:.3}",
            d.pico_verdadeiro_dbfs
        );
        assert!(
            d.pico_verdadeiro_dbfs > d.pico_amostra_dbfs + 2.5,
            "{}",
            d.pico_verdadeiro_dbfs
        );
    }

    #[test]
    fn pico_verdadeiro_de_silencio_e_menos_infinito() {
        let d = analyze(&vec![0.0; 2_000], 48_000);
        assert_eq!(d.pico_amostra_dbfs, f64::NEG_INFINITY);
        assert_eq!(d.pico_verdadeiro_dbfs, f64::NEG_INFINITY);
    }

    #[test]
    fn pico_verdadeiro_acompanha_senoide_grave() {
        let amostras = senoide(1_000.0, 0.3, 0.8, 4_800);
        let d = analyze(&amostras, 48_000);
        assert!(
            (d.pico_verdadeiro_dbfs - d.pico_amostra_dbfs).abs() < 0.3,
            "{:.3} × {:.3}",
            d.pico_verdadeiro_dbfs,
            d.pico_amostra_dbfs
        );
        assert!(d.pico_verdadeiro_dbfs >= d.pico_amostra_dbfs);
    }
}
