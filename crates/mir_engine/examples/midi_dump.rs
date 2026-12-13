fn main() -> Result<(), Box<dyn std::error::Error>> {
    let a: Vec<String> = std::env::args().skip(1).collect();
    let audio = mir_engine::decode::abrir(std::path::Path::new(&a[0]))?;
    const TAXA: u32 = 22_050;
    let amostras = if audio.taxa == TAXA {
        audio.amostras.clone()
    } else {
        mir_engine::resample::reamostrar(&audio.amostras, audio.taxa, TAXA)
    };
    for par in a[1..].chunks(2) {
        let onset: f32 = par[0].parse()?;
        let esperado: f32 = par[1].parse()?;
        match mir_engine::identidade::midi_do_audio(&amostras, onset) {
            Some(v) => println!(
                "{onset}\t{esperado:.2}\t{v:.2}\t{:.1}",
                1200.0 * (v - esperado) / 12.0
            ),
            None => println!("{onset}\t{esperado:.2}\tNAO\tNAO"),
        }
    }
    Ok(())
}
