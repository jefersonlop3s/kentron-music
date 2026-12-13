//! Roda os invariantes de uma nota: audio, onset_s, midi.
fn main() -> Result<(), Box<dyn std::error::Error>> {
    let a: Vec<String> = std::env::args().skip(1).collect();
    if a.len() != 3 {
        eprintln!("uso: invariantes_dump <audio> <onset_s> <midi>");
        return Ok(());
    }
    let audio = mir_engine::decode::abrir(std::path::Path::new(&a[0]))?;
    let onset: f32 = a[1].parse()?;
    let midi: f32 = a[2].parse()?;
    let v = mir_engine::invariantes::invariantes_da_nota(&audio, onset, midi);
    for (nome, valor) in mir_engine::invariantes::INVARIANTES.iter().zip(v) {
        println!("{nome}={valor:.6}");
    }
    Ok(())
}
