//! Roda o descritor de material em um arquivo: features em Rust + ONNX
//! (`modelo50_preproc.onnx`), com a normalização por gravação dentro do modelo.
//!
//! uso: cargo run --release --example identidade50 -- <audio.wav> <modelo.onnx>
//!
//! Imprime a probabilidade média por arquivo e a classe vencedora. É a prova de
//! integração Rust ↔ ONNX; a decisão de produto (limiar/abstenção) é da ADR-0019.

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let args: Vec<String> = std::env::args().skip(1).collect();
    if args.len() != 2 {
        eprintln!("uso: identidade50 <audio.wav> <modelo.onnx>");
        return Ok(());
    }
    let audio = mir_engine::decode::abrir(std::path::Path::new(&args[0]))?;
    let notas = mir_engine::identidade::notas_isoladas(&audio);
    if notas.is_empty() {
        return Err("nenhuma nota isolada".into());
    }
    let features: Vec<Vec<f32>> = notas
        .iter()
        .take(200)
        .map(|nota| mir_engine::identidade_descritor::features_da_nota(&audio, nota.inicio_s, 0.6))
        .collect();
    let vereditos = mir_engine::identidade_descritor::classificar_notas(
        std::path::Path::new(&args[1]),
        &features,
    )?;
    let n = vereditos.len() as f32;
    let mut media = [0.0f32; 4];
    for v in &vereditos {
        for (m, p) in media.iter_mut().zip(&v.probabilidades) {
            *m += p / n;
        }
    }
    let (classe, prob) = media
        .iter()
        .enumerate()
        .max_by(|a, b| a.1.partial_cmp(b.1).unwrap_or(std::cmp::Ordering::Equal))
        .map_or((0, 0.0), |(i, p)| (i, *p));
    println!(
        "{} notas · classe={} · confiança={:.3} · {:?}",
        vereditos.len(),
        mir_engine::identidade_descritor::CLASSES[classe],
        prob,
        media
    );
    Ok(())
}
