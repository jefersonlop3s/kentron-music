fn main() -> Result<(), Box<dyn std::error::Error>> {
    let a: Vec<String> = std::env::args().skip(1).collect();
    let mut audio = mir_engine::decode::abrir(std::path::Path::new(&a[0]))?;
    let onset: f32 = a[1].parse()?;
    // normaliza por pico, como a extração do treino
    let pico = audio.amostras.iter().fold(0.0f32, |m, v| m.max(v.abs()));
    if pico > 0.0 {
        for v in &mut audio.amostras {
            *v /= pico;
        }
    }
    let f = mir_engine::identidade_descritor::features_da_nota(&audio, onset, 0.6);
    for (i, v) in f.iter().enumerate() {
        println!("{i} {v:.6}");
    }
    Ok(())
}
