//! Transcreve um áudio com o Cohere Nano local e imprime `TranscricaoCohere`
//! em JSON (`texto`, `palavras`, `avisos`). Pesos e áudio ficam fora do repo:
//! `cargo run --release --example transcrever_cohere -- <dir_pesos> <audio.wav> [pt|en|es|auto]`.

use mir_engine::cohere::{CohereNano, Idioma};
use std::path::Path;

fn main() -> Result<(), String> {
    let args: Vec<String> = std::env::args().collect();
    if args.len() < 3 {
        return Err("uso: transcrever_cohere <dir_pesos> <audio.wav> [pt|en|es|auto]".to_owned());
    }
    let idioma = match args.get(3).map_or("auto", String::as_str) {
        "pt" => Idioma::Pt,
        "en" => Idioma::En,
        "es" => Idioma::Es,
        "auto" => Idioma::Auto,
        outro => return Err(format!("idioma não suportado: {outro}")),
    };
    let mut motor = CohereNano::carregar(Path::new(&args[1]))?;
    let audio = mir_engine::decode::abrir(Path::new(&args[2]))?;
    let inicio = std::time::Instant::now();
    let resultado = motor.transcrever(&audio, idioma)?;
    eprintln!("ELAPSED_SEC={:.2}", inicio.elapsed().as_secs_f32());
    println!(
        "{}",
        serde_json::to_string(&resultado).map_err(|e| format!("serializar JSON: {e}"))?
    );
    Ok(())
}
