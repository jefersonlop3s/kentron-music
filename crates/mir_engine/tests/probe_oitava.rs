//! Sonda (não é teste de regressão): mede erro de oitava do detector de baixo
//! em 36,7–196 Hz, com três perfis harmônicos.
//!
//! **Medido em 2026-12-02:** 19 de 33 casos erram **+12 semitons** (nunca −12):
//! sempre que a fundamental é fraca, de E1 a A2; e D1 (36,71 Hz, fora da banda
//! de 40 Hz) erra nos três perfis. A confiança é 1,00 em **todos** os casos,
//! inclusive nos erros. Ver `docs/gaps/2026-12-02-baixo-erro-de-oitava.md`.
//!
//! Rodar com `cargo test -p mir_engine --test probe_oitava -- --ignored --nocapture`.

use mir_engine::baixo;
use mir_engine::spectrum::Spectrogram;
use mir_engine::wav::Audio;
use std::collections::HashMap;
use std::f32::consts::PI;

const TAXA: u32 = 44_100;

fn tom(freq: f32, amplitudes: &[f32], duracao_s: f32) -> Vec<f32> {
    let n = (duracao_s * TAXA as f32) as usize;
    let norma: f32 = amplitudes.iter().sum();
    (0..n)
        .map(|i| {
            let t = i as f32 / TAXA as f32;
            amplitudes
                .iter()
                .enumerate()
                .map(|(k, a)| (a / norma) * (2.0 * PI * freq * (k + 1) as f32 * t).sin())
                .sum::<f32>()
        })
        .collect()
}

fn medir(freq: f32, amplitudes: &[f32]) -> Option<(u8, f32)> {
    let audio = Audio {
        metadados: HashMap::new(),
        amostras: tom(freq, amplitudes, 2.0),
        taxa: TAXA,
        canais: 1,
    };
    let spectro = Spectrogram::new(&audio, 4096, 1024);
    let b = baixo::extrair(&spectro, TAXA);
    b.do_trecho(0.5, 1.6)
}

#[test]
#[ignore = "sonda: documenta o erro de oitava de +12 semitons; ver o GAP do baixo"]
fn sonda_oitava() {
    let perfis: [(&str, &[f32]); 3] = [
        ("1/h (corda)", &[1.0, 0.5, 0.333, 0.25, 0.2, 0.167]),
        ("fund. fraca", &[0.08, 1.0, 0.6, 0.35, 0.2, 0.1]),
        ("2º domina", &[0.15, 1.0, 0.12, 0.06, 0.03, 0.02]),
    ];
    let frequencias = [
        36.71, 41.20, 46.25, 55.00, 61.74, 73.42, 82.41, 98.00, 110.00, 146.83, 196.00,
    ];
    println!("\n freq  esperado | perfil           obtido  conf  veredito");
    let mut erros = 0;
    for f in frequencias {
        let f: f32 = f;
        let esperado = (69.0_f32 + 12.0_f32 * (f / 440.0).log2()).round() as u8;
        for (nome, amps) in perfis {
            let (obtido, conf) = match medir(f, amps) { Some((m, c)) => (Some(m), c), None => (None, 0.0) };
            let veredito = match obtido {
                Some(m) if m == esperado => "ok".to_string(),
                Some(m) => {
                    erros += 1;
                    let delta = i16::from(m) - i16::from(esperado);
                    format!("ERRO {delta:+} semitons ({})", baixo::nome(m))
                }
                None => {
                    erros += 1;
                    "ABSTÉM".to_string()
                }
            };
            println!(
                "{f:7.2}  {esperado:3} ({:5}) | {nome:16} {:>3} ({:5}) {conf:5.2}  {veredito}",
                baixo::nome(esperado),
                obtido.map_or_else(|| "-".to_string(), |m| m.to_string()),
                obtido.map_or_else(|| "-".to_string(), baixo::nome),
            );
        }
    }
    println!("\ntotal de casos com erro: {erros}");
}
