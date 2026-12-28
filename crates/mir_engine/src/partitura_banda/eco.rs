//! Eco sincronizado ao andamento (delay de teclado, show ao vivo): o leitor de
//! notas ouve a repetição como nota tocada e a partitura fica cheia.
//!
//! Alcança o eco **discreto**, uma cópia atrasada do som. A cauda difusa do
//! reverb não é repetição e fica como está. O limiar foi ajustado em quatro
//! músicas: uma com eco, três sem.

use rustfft::{FftPlanner, num_complex::Complex};

use crate::pitch_polifonico::NotaPolifonica;
use crate::wav::Audio;

/// Janela do cepstro (~6 s a 44,1 kHz): cabem o som e a cópia dele.
const JANELA: usize = 1 << 18;
/// Quanto o pico no atraso precisa passar da mediana para ser uma cópia.
const PICO_DE_COPIA: f64 = 20.0;
/// Atrasos procurados, em tempos (colcheia, colcheia pontuada, semínima).
const EM_TEMPOS: [f32; 3] = [0.5, 0.75, 1.0];
/// Folga entre o ataque da repetição e o atraso, do tamanho do quadro do leitor.
const FOLGA_S: f32 = 0.065;
/// A repetição só é eco quando chega bem mais fraca que a origem.
const RAZAO: f32 = 0.7;

/// O menor atraso, em segundos, em que o áudio traz uma cópia de si mesmo.
pub(super) fn atraso(audio: &Audio, bpm: f32) -> Option<f32> {
    let amostras = &audio.amostras;
    if bpm <= 0.0 || amostras.len() < JANELA {
        return None;
    }
    let mut planejador = FftPlanner::<f32>::new();
    let ida = planejador.plan_fft_forward(JANELA);
    let volta = planejador.plan_fft_inverse(JANELA);
    let mut soma = vec![0.0f64; JANELA];
    let mut quantas = 0u32;
    for inicio in (0..=amostras.len() - JANELA).step_by(JANELA / 4) {
        let trecho = &amostras[inicio..inicio + JANELA];
        if trecho.iter().map(|v| v * v).sum::<f32>() / (JANELA as f32) < 1e-6 {
            continue;
        }
        let mut x: Vec<Complex<f32>> = trecho
            .iter()
            .enumerate()
            .map(|(k, &v)| {
                let fase = std::f32::consts::TAU * k as f32 / JANELA as f32;
                Complex::new(v * (0.5 - 0.5 * fase.cos()), 0.0)
            })
            .collect();
        ida.process(&mut x);
        let teto = x.iter().map(|v| v.norm()).fold(0.0, f32::max);
        for v in &mut x {
            *v = Complex::new((v.norm() + 1e-4 * teto).ln(), 0.0);
        }
        volta.process(&mut x);
        for (acumulado, v) in soma.iter_mut().zip(&x) {
            *acumulado += f64::from(v.re);
        }
        quantas += 1;
    }
    if quantas == 0 {
        return None;
    }
    let taxa = audio.taxa as f32;
    let faixa = (taxa * 0.08) as usize..((taxa * 0.9) as usize).min(JANELA / 2);
    let mut modulos: Vec<f64> = soma[faixa.clone()].iter().map(|v| v.abs()).collect();
    modulos.sort_by(f64::total_cmp);
    let mediana = modulos.get(modulos.len() / 2).copied()?;
    let tempo_s = 60.0 / bpm;
    EM_TEMPOS
        .iter()
        .map(|&t| t * tempo_s)
        .filter(|&s| s >= 0.18)
        .find(|&s| {
            // O andamento medido erra um pouco: 1,5% de folga.
            let de = (s * 0.985 * taxa) as usize;
            let ate = (s * 1.015 * taxa) as usize;
            faixa.contains(&de)
                && faixa.contains(&ate)
                && soma[de..=ate].iter().any(|&v| v > PICO_DE_COPIA * mediana)
        })
}

/// Tira as notas que são a repetição de outra da mesma altura, um ou dois
/// atrasos depois e bem mais fraca.
pub(super) fn sem_eco(notas: Vec<NotaPolifonica>, atraso_s: f32) -> Vec<NotaPolifonica> {
    let eco = |nota: &NotaPolifonica| {
        notas.iter().any(|origem| {
            origem.midi == nota.midi
                && nota.amplitude <= RAZAO * origem.amplitude
                && [1.0, 2.0]
                    .iter()
                    .any(|k| (nota.inicio_s - origem.inicio_s - k * atraso_s).abs() <= FOLGA_S)
        })
    };
    notas.iter().filter(|n| !eco(n)).cloned().collect()
}

#[cfg(test)]
mod testes {
    use super::*;

    /// Estalos de ruído em tempos irregulares, com ou sem uma cópia atrasada.
    fn estalos(copia_s: Option<f32>) -> Audio {
        let taxa = 22_050u32;
        let mut base = vec![0.0f32; taxa as usize * 40];
        let mut semente = 0x2545_f491u32;
        let mut sorteio = move || {
            semente ^= semente << 13;
            semente ^= semente >> 17;
            semente ^= semente << 5;
            semente as f32 / u32::MAX as f32
        };
        let mut inicio = 0usize;
        while inicio + 4000 < base.len() {
            for k in 0..3000 {
                base[inicio + k] = (sorteio() - 0.5) * (-(k as f32) / 600.0).exp();
            }
            inicio += (taxa as f32 * (0.4 + sorteio())) as usize;
        }
        let mut amostras = base.clone();
        if let Some(s) = copia_s {
            let d = (s * taxa as f32) as usize;
            for k in d..amostras.len() {
                amostras[k] += 0.5 * base[k - d];
            }
        }
        Audio {
            metadados: std::collections::HashMap::new(),
            amostras,
            taxa,
            canais: 1,
        }
    }

    fn nota(inicio_s: f32, midi: u8, amplitude: f32) -> NotaPolifonica {
        NotaPolifonica {
            inicio_s,
            fim_s: inicio_s + 0.1,
            midi,
            amplitude,
            ataque: 0.0,
            pico: 0.0,
            preenchimento: 0.0,
        }
    }

    #[test]
    fn a_copia_atrasada_e_achada_e_sem_ela_nao_ha_atraso() {
        // A 120 bpm, meio tempo são 0,25 s.
        let achado = atraso(&estalos(Some(0.25)), 120.0).expect("há cópia");
        assert!((achado - 0.25).abs() < 0.01, "{achado}");
        assert_eq!(atraso(&estalos(None), 120.0), None);
    }

    #[test]
    fn sai_a_repeticao_fraca_e_fica_a_nota_tocada_de_novo() {
        let notas = vec![
            nota(1.00, 82, 1.0),
            nota(1.25, 82, 0.5), // eco
            nota(1.50, 82, 0.3), // segundo eco
            nota(2.00, 82, 1.0), // tocada de novo
            nota(2.25, 84, 0.4), // outra altura
        ];
        let tempos: Vec<f32> = sem_eco(notas, 0.25).iter().map(|n| n.inicio_s).collect();
        assert_eq!(tempos, vec![1.00, 2.00, 2.25]);
    }
}
