//! Bancada do detector de onset — os cinco casos rotulados do E-002.
//!
//! Uso: `cargo run --release -p mir_engine --example onset_banco`
//!
//! Cada caso tem o número de onsets **esperado**; o detector atual é medido
//! contra ele. Sem esta bancada, cada ajuste no onset acerta um caso e quebra
//! outro (medido em 2026-12-09: três tentativas, três reversões).
//!
//! Os quatro fenômenos que o detector tem de separar:
//! 1. **decaimento/legato** — notas que decaem e emendam: um onset por ataque;
//! 2. **tremolo** — uma nota sustentada com modulação de amplitude: **um** onset;
//! 3. **subida lenta** — pad que sobe em 400 ms: onset no **início** da subida;
//! 4. **silêncio** — nada: **nenhum** onset;
//! 5. **percussão** — golpes curtos: um onset por golpe.

use std::collections::HashMap;

use mir_engine::identidade::notas_isoladas;
use mir_engine::wav::Audio;

const TAXA: u32 = 44_100;

fn audio(amostras: Vec<f32>) -> Audio {
    Audio {
        metadados: HashMap::new(),
        taxa: TAXA,
        canais: 1,
        amostras,
    }
}

fn senoide(frequencia: f32) -> impl Fn(usize) -> f32 {
    move |i: usize| (2.0 * std::f32::consts::PI * frequencia * i as f32 / TAXA as f32).sin()
}

/// Notas de 0,5 s emendadas, com decaimento exponencial (piano legato).
fn decaimento_legato() -> Audio {
    let s = senoide(220.0);
    let amostras = (0..(TAXA as f32 * 3.0) as usize)
        .map(|i| {
            let local = (i as f32 / TAXA as f32) % 0.5;
            0.3 * (-local / 0.35).exp() * s(i)
        })
        .collect();
    audio(amostras)
}

/// Uma nota de 4 s com tremolo de 5 Hz (0,7–1,0 da amplitude).
fn tremolo() -> Audio {
    let s = senoide(220.0);
    let amostras = (0..(TAXA as f32 * 4.0) as usize)
        .map(|i| {
            let t = i as f32 / TAXA as f32;
            let trem = 0.85 + 0.15 * (2.0 * std::f32::consts::PI * 5.0 * t).sin();
            0.3 * trem * s(i)
        })
        .collect();
    audio(amostras)
}

/// Quatro notas com subida linear de 400 ms e 1 s de silêncio entre elas.
fn subida_lenta() -> Audio {
    let s = senoide(220.0);
    let amostras = (0..(TAXA as f32 * 10.0) as usize)
        .map(|i| {
            let local = (i as f32 / TAXA as f32) % 2.5;
            let env = if local < 0.4 {
                local / 0.4
            } else if local < 1.5 {
                1.0
            } else {
                0.0
            };
            0.3 * env * s(i)
        })
        .collect();
    audio(amostras)
}

/// Piano com pedal: notas isoladas a cada 0,5 s, mas o nível **entre** elas fica
/// em 75% do pico (a cauda do pedal). É o caso real que derrubou a tentativa de
/// 2026-12-09: o ataque sobe só 25%, então "salto de 35%" não o pega.
fn piano_com_pedal() -> Audio {
    let s = senoide(220.0);
    let n = (TAXA as f32 * 3.0) as usize;
    let amostras = (0..n)
        .map(|i| {
            let local = (i as f32 / TAXA as f32) % 0.5;
            let env = 0.75 + 0.25 * (-local / 0.05).exp();
            0.28 * env * s(i)
        })
        .collect();
    audio(amostras)
}

/// Silêncio digital.
fn silencio() -> Audio {
    audio(vec![0.0; (TAXA as f32 * 2.0) as usize])
}

/// Quatro golpes curtos de 20 ms (percussão).
fn percussao() -> Audio {
    let s = senoide(900.0);
    let amostras = (0..(TAXA as f32 * 3.0) as usize)
        .map(|i| {
            let local = (i as f32 / TAXA as f32) % 0.6;
            let env = if local < 0.02 {
                (-local / 0.005).exp()
            } else {
                0.0
            };
            0.6 * env * s(i)
        })
        .collect();
    audio(amostras)
}

/// Tolerância do onset esperado, em segundos. O ataque de 400 ms começa em 0;
/// 100 ms absorve a resolução de 10 ms do envelope e a interpolação.
const TOLERANCIA_S: f32 = 0.10;

fn main() {
    let casos: [(&str, Audio, Vec<f32>); 6] = [
        (
            "decaimento/legato (0,5 s emendados)",
            decaimento_legato(),
            vec![0.0, 0.5, 1.0, 1.5, 2.0, 2.5],
        ),
        ("tremolo (uma nota, 5 Hz)", tremolo(), vec![0.0]),
        (
            "subida lenta (400 ms, 4 notas)",
            subida_lenta(),
            vec![0.0, 2.5, 5.0, 7.5],
        ),
        (
            "piano com pedal (nível entre notas em 75%)",
            piano_com_pedal(),
            vec![0.0, 0.5, 1.0, 1.5, 2.0, 2.5],
        ),
        ("silêncio", silencio(), vec![]),
        (
            "percussão (5 golpes)",
            percussao(),
            vec![0.0, 0.6, 1.2, 1.8, 2.4],
        ),
    ];
    println!(
        "{:<38} {:>8} {:>7}  onsets (s)",
        "caso", "esperado", "medido"
    );
    let mut falhas = 0;
    for (nome, audio, esperado) in casos {
        let onsets = notas_isoladas(&audio);
        let tempos: Vec<f32> = onsets.iter().map(|n| n.inicio_s).collect();
        let bate = tempos.len() == esperado.len()
            && tempos
                .iter()
                .zip(&esperado)
                .all(|(m, e)| (m - e).abs() <= TOLERANCIA_S);
        if !bate {
            falhas += 1;
        }
        let marca = if bate { "  " } else { "✘ " };
        let medido: Vec<String> = tempos.iter().take(8).map(|t| format!("{t:.2}")).collect();
        let querido: Vec<String> = esperado.iter().map(|t| format!("{t:.2}")).collect();
        println!(
            "{marca}{nome:<36} {:>8} {:>7}  medido [{}]  esperado [{}]",
            esperado.len(),
            tempos.len(),
            medido.join(" "),
            querido.join(" ")
        );
    }
    if std::env::var_os("DEPURAR").is_some() {
        println!("\n--- depuração: fluxo e onsets crus ---");
        for (nome, audio, _) in [
            ("decaimento", decaimento_legato(), 0),
            ("tremolo", tremolo(), 0),
            ("subida", subida_lenta(), 0),
            ("pedal", piano_com_pedal(), 0),
            ("percussão", percussao(), 0),
        ] {
            let passo = (0.01 * TAXA as f32) as usize;
            let env: Vec<f32> = audio
                .amostras
                .chunks(passo)
                .map(|b| (b.iter().map(|v| v * v).sum::<f32>() / b.len() as f32).sqrt())
                .collect();
            let fluxo = mir_engine::onset::fluxo_espectral(&env);
            let crus = mir_engine::onset::detectar(&fluxo, 1.0 / 0.01);
            let tempos: Vec<String> = crus
                .iter()
                .take(10)
                .map(|(t, _)| format!("{t:.2}"))
                .collect();
            println!(
                "{nome:<12} env max {:.3} | fluxo max {:.1} | crus {} [{}]",
                env.iter().copied().fold(0.0f32, f32::max),
                fluxo.iter().copied().fold(0.0f32, f32::max),
                crus.len(),
                tempos.join(" ")
            );
        }
    }

    println!("\n{falhas} caso(s) fora do esperado");
    if falhas > 0 {
        std::process::exit(1);
    }
}
