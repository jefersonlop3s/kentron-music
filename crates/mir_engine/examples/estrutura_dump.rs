//! Despeja a assinatura por segundo usada pelo detector de estrutura.
//!
//! Uso: `cargo run --release -p mir_engine --example estrutura_dump -- <audio> [audio...]`
//!
//! Imprime, por arquivo, uma linha por segundo com as **19 dimensões** do
//! detector (`structure::segment`): 12 de croma normalizado + 7 de energia de
//! banda em escala log. Serve para o experimento de novidade **aprendida**: o
//! classificador é treinado em Python, mas sobre **as mesmas features** que o
//! motor usa — senão o número mediria outra coisa.
//!
//! Saída: `arquivo<TAB>segundo<TAB>f0<TAB>f1…`, TSV, sem cabeçalho.

use mir_engine::spectrum::Spectrogram;

const BANDAS: [(f32, f32); 7] = [
    (60.0, 120.0),
    (120.0, 250.0),
    (250.0, 500.0),
    (500.0, 1_000.0),
    (1_000.0, 2_000.0),
    (2_000.0, 4_000.0),
    (4_000.0, 8_000.0),
];

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let caminhos: Vec<String> = std::env::args().skip(1).collect();
    if caminhos.is_empty() {
        eprintln!("uso: estrutura_dump <audio> [audio...]");
        return Ok(());
    }
    for caminho in caminhos {
        let audio = mir_engine::decode::abrir(std::path::Path::new(&caminho))?;
        let spectro = Spectrogram::new(&audio, 4096, 1024);
        let chroma = spectro.chroma(audio.taxa);
        let fps = spectro.quadros_por_segundo(audio.taxa).max(1.0);
        let segundos = (audio.amostras.len() as f32 / audio.taxa as f32).ceil() as usize;
        for k in 0..segundos {
            let (de, ate) = (k as f32, (k + 1) as f32);
            let croma = chroma.media(de, ate);
            let norma: f32 = croma.iter().map(|v| v * v).sum::<f32>().sqrt().max(1e-6);
            let mut vetor = [0.0f32; 19];
            for (i, v) in croma.iter().enumerate() {
                vetor[i] = v / norma;
            }
            for (i, (f_baixa, f_alta)) in BANDAS.iter().enumerate() {
                let energia = spectro.energia_banda(audio.taxa, *f_baixa, *f_alta);
                let a = ((de * fps) as usize).min(energia.len().saturating_sub(1));
                let b = ((ate * fps) as usize).min(energia.len());
                let media = if b > a {
                    energia[a..b].iter().sum::<f32>() / (b - a) as f32
                } else {
                    0.0
                };
                vetor[12 + i] = (1.0f32 + 1_000.0 * media.max(0.0)).ln();
            }
            let norma: f32 = vetor.iter().map(|v| v * v).sum::<f32>().sqrt().max(1e-6);
            let campos: Vec<String> = vetor.iter().map(|v| format!("{:.5}", v / norma)).collect();
            println!("{}\t{k}\t{}", caminho, campos.join("\t"));
        }
    }
    Ok(())
}
