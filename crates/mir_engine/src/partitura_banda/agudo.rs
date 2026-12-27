//! Leitor da melodia aguda e fraca por cima de um acorde parado.

use std::path::Path;

use crate::decode;
use crate::pitch_polifonico::NotaPolifonica;

/// Alturas que o leitor do solo observa: de Sol 5 a Dó 7.
pub(super) const SOLO_GRAVE: u8 = 79;

pub(super) const SOLO_ALTURAS: usize = 18;

/// Melodia aguda e fraca por cima de um acorde parado (a "flauta" do teclado).
/// Mede a força de cada altura a cada 60 ms. O registro e os limiares foram
/// ajustados em uma música.
pub(super) fn solo_agudo(stem: &Path) -> Result<Vec<NotaPolifonica>, String> {
    let audio = decode::abrir(stem)?;
    let taxa = audio.taxa as f32;
    let passo = (0.06 * taxa) as usize;
    let janela: Vec<f32> = (0..(0.16 * taxa) as usize)
        .map(|i| 0.5 - 0.5 * (std::f32::consts::TAU * i as f32 / (0.16 * taxa)).cos())
        .collect();
    let mut quadros: Vec<[f32; SOLO_ALTURAS]> = Vec::new();
    let mut trecho = vec![0.0f32; janela.len()];
    for inicio in (0..audio.amostras.len().saturating_sub(janela.len())).step_by(passo) {
        for (i, v) in trecho.iter_mut().enumerate() {
            *v = audio.amostras[inicio + i] * janela[i];
        }
        let mut quadro = [0.0f32; SOLO_ALTURAS];
        for (altura, forca) in quadro.iter_mut().enumerate() {
            // Goertzel na frequência da nota.
            let midi = f32::from(SOLO_GRAVE) + altura as f32;
            let f = 440.0 * 2f32.powf((midi - 69.0) / 12.0);
            let k = 2.0 * (std::f64::consts::TAU * f64::from(f / taxa)).cos();
            let (mut s1, mut s2) = (0.0f64, 0.0f64);
            for &v in &trecho {
                (s1, s2) = (f64::from(v) + k * s1 - s2, s1);
            }
            *forca = (s1 * s1 + s2 * s2 - k * s1 * s2).max(0.0).sqrt() as f32;
        }
        quadros.push(quadro);
    }
    Ok(notas_do_solo(&quadros, passo as f32 / taxa, 0.08))
}

/// Uma nota por ataque: as anteriores continuam soando por baixo, então vale a
/// altura que acabou de subir, e não a mais forte.
pub(super) fn notas_do_solo(
    quadros: &[[f32; SOLO_ALTURAS]],
    passo_s: f32,
    atraso_s: f32,
) -> Vec<NotaPolifonica> {
    let maximo = quadros.iter().flatten().copied().fold(0.0, f32::max);
    let piso = 0.1 * maximo;
    // (quadro, força, altura)
    let mut ataques: Vec<(usize, f32, usize)> = Vec::new();
    for altura in 0..SOLO_ALTURAS {
        for f in 3..quadros.len().saturating_sub(1) {
            let v = quadros[f][altura];
            let antes = (f - 3..f)
                .map(|g| quadros[g][altura])
                .fold(f32::MAX, f32::min);
            // Pico no tempo e na altura: o semitom vizinho é vazamento.
            let pico = v >= quadros[f - 1][altura]
                && v >= quadros[f + 1][altura]
                && (altura == 0 || v >= quadros[f][altura - 1])
                && (altura + 1 == SOLO_ALTURAS || v >= quadros[f][altura + 1]);
            if pico && v >= piso && v >= 2.0 * antes {
                let mut inicio = f;
                while inicio > f - 3 && quadros[inicio - 1][altura] > 0.5 * v {
                    inicio -= 1;
                }
                ataques.push((inicio, v, altura));
            }
        }
    }
    ataques.sort_by_key(|a| a.0);
    let mut unicos: Vec<(usize, f32, usize)> = Vec::new();
    for a in ataques {
        match unicos.last_mut() {
            Some(u) if a.0 - u.0 <= 1 => {
                if a.1 > u.1 {
                    *u = a;
                }
            }
            Some(u) if u.2 == a.2 && a.0 - u.0 < 4 => {}
            _ => unicos.push(a),
        }
    }
    unicos
        .iter()
        .enumerate()
        .map(|(i, &(inicio, forca, altura))| {
            let limite = unicos.get(i + 1).map_or(quadros.len(), |u| u.0);
            // A nota acaba no ataque seguinte ou quando some.
            let fim = (inicio + 4..limite)
                .find(|&g| quadros[g][altura] < 0.25 * forca)
                .unwrap_or(limite);
            NotaPolifonica {
                inicio_s: inicio as f32 * passo_s + atraso_s,
                fim_s: fim as f32 * passo_s + atraso_s,
                midi: SOLO_GRAVE + altura as u8,
                amplitude: forca,
                ataque: 0.0,
                pico: 0.0,
                preenchimento: 0.0,
            }
        })
        .collect()
}
