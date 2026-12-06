//! Textura **por trecho**: a fração de energia percussiva (HPSS).
//!
//! O dono rotulou as 14 faixas em 2026-12-04 e mostrou que textura é **eixo**,
//! não classe: uma peça tem golpes e sustentação ao mesmo tempo, e uma que começa
//! sustentada pode terminar golpeada. A mediana da música esconde isso; a fração
//! **por trecho** mostra a curva.
//!
//! A medida foi validada contra os rótulos do dono (`tools/bench/
//! verdade_textura.json`): fração percussiva do HPSS × escala G/A/S deu
//! **Pearson 0,88 · Spearman 0,95** (n=14). Os cortes vêm dessa medição: S abaixo
//! de 18%, G a partir de 28%, A no meio.

use serde::Serialize;

use crate::spectrum::Spectrogram;
use crate::structure::Section;

/// A partir desta fração percussiva o trecho é **golpeado** (medido: G ≥ 28%).
pub const GOLPEADA: f32 = 0.28;
/// Abaixo desta fração o trecho é **sustentado** (medido: S < 18%).
pub const SUSTENTADA: f32 = 0.18;

/// Textura de um trecho da peça.
#[derive(Debug, Clone, Serialize)]
pub struct TexturaTrecho {
    pub inicio_s: f32,
    pub fim_s: f32,
    /// Fração da energia que está na componente percussiva (0 a 1).
    pub percussiva: f32,
    /// `G` (golpeada) · `A` (articulada) · `S` (sustentada).
    pub rotulo: String,
}

/// Mede a fração percussiva de cada trecho.
#[must_use]
pub fn medir(spectro: &Spectrogram, taxa: u32, secoes: &[Section]) -> Vec<TexturaTrecho> {
    if spectro.quadros.is_empty() || secoes.is_empty() {
        return Vec::new();
    }
    let (janela_tempo, janela_freq) = (9usize, 17usize);
    let harmonico = spectro.harmonico(janela_tempo, janela_freq);
    medir_com_harmonico(spectro, taxa, secoes, &harmonico)
}

/// Como [`medir`], reaproveitando a matriz harmônica já calculada (a `melody`
/// usa a mesma 9×17).
#[must_use]
pub fn medir_com_harmonico(
    spectro: &Spectrogram,
    taxa: u32,
    secoes: &[Section],
    harmonico: &[Vec<f32>],
) -> Vec<TexturaTrecho> {
    if spectro.quadros.is_empty() || secoes.is_empty() || harmonico.len() != spectro.quadros.len() {
        return Vec::new();
    }
    let fps = spectro.quadros_por_segundo(taxa);
    if fps <= 0.0 {
        return Vec::new();
    }
    secoes
        .iter()
        .filter_map(|secao| {
            let i0 = (secao.inicio_s * fps) as usize;
            let i1 = ((secao.fim_s * fps) as usize).min(spectro.quadros.len());
            if i1 <= i0 {
                return None;
            }
            let mut energia_h = 0.0f64;
            let mut energia_p = 0.0f64;
            for (quadro, harmonico_t) in
                spectro.quadros[i0..i1].iter().zip(harmonico[i0..i1].iter())
            {
                for (magnitude, h) in quadro.iter().zip(harmonico_t.iter()) {
                    let p = (magnitude - h).max(0.0);
                    energia_h += f64::from(*h) * f64::from(*h);
                    energia_p += f64::from(p) * f64::from(p);
                }
            }
            let total = energia_h + energia_p;
            if total <= 0.0 {
                return None;
            }
            let percussiva = (energia_p / total) as f32;
            let rotulo = if percussiva >= GOLPEADA {
                "G"
            } else if percussiva < SUSTENTADA {
                "S"
            } else {
                "A"
            };
            Some(TexturaTrecho {
                inicio_s: secao.inicio_s,
                fim_s: secao.fim_s,
                percussiva,
                rotulo: rotulo.to_owned(),
            })
        })
        .collect()
}

#[cfg(test)]
mod testes {
    use super::*;
    use crate::wav::Audio;
    use std::collections::HashMap;
    use std::f32::consts::PI;

    fn audio(amostras: Vec<f32>, taxa: u32) -> Audio {
        Audio {
            taxa,
            canais: 1,
            amostras,
            metadados: HashMap::new(),
        }
    }

    fn tom(freq: f32, dur_s: f32) -> Vec<f32> {
        let taxa = 44_100u32;
        let n = (dur_s * taxa as f32) as usize;
        (0..n)
            .map(|i| 0.5 * (2.0 * PI * freq * i as f32 / taxa as f32).sin())
            .collect()
    }

    fn ruido(n: usize) -> Vec<f32> {
        (0..n)
            .map(|i| {
                let x = (i as f32 * 12.9898).sin() * 43_758.547;
                (x - x.floor() - 0.5) * 0.5
            })
            .collect()
    }

    fn secao(inicio: f32, fim: f32) -> Section {
        Section {
            inicio_s: inicio,
            fim_s: fim,
            rotulo: "A".to_owned(),
            papel: "tema".to_owned(),
            energia_relativa: 1.0,
        }
    }

    #[test]
    fn tom_sustentado_e_ruido_golpeado_se_dividem() {
        let taxa = 44_100;
        let n = (2.0 * taxa as f32) as usize;
        let mut amostras = tom(220.0, 2.0);
        amostras.extend(ruido(n));
        let audio = audio(amostras, taxa);
        let spectro = Spectrogram::new(&audio, 4096, 1024);
        let t = medir(&spectro, taxa, &[secao(0.0, 2.0), secao(2.0, 4.0)]);
        assert_eq!(t.len(), 2);
        assert!(
            t[0].percussiva < t[1].percussiva,
            "tom {:.2} devia ser menos percussivo que o ruído {:.2}",
            t[0].percussiva,
            t[1].percussiva
        );
        assert_eq!(t[0].rotulo, "S");
    }

    #[test]
    fn sem_secoes_nao_ha_textura() {
        let audio = audio(tom(220.0, 1.0), 44_100);
        let spectro = Spectrogram::new(&audio, 4096, 1024);
        assert!(medir(&spectro, 44_100, &[]).is_empty());
    }
}
