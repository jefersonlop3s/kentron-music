fn main() -> Result<(), Box<dyn std::error::Error>> {
    let a: Vec<String> = std::env::args().skip(1).collect();
    let audio = mir_engine::decode::abrir(std::path::Path::new(&a[0]))?;
    let notas = mir_engine::identidade::notas_isoladas(&audio);
    for n in &notas {
        println!("{:.3} {:.4} {:?}", n.inicio_s, n.pico, n.classe);
    }
    eprintln!("total {}", notas.len());
    Ok(())
}
