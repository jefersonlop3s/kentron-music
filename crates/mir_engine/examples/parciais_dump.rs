fn main() -> Result<(), Box<dyn std::error::Error>> {
    let a: Vec<String> = std::env::args().skip(1).collect();
    let audio = mir_engine::decode::abrir(std::path::Path::new(&a[0]))?;
    let onset: f32 = a[1].parse()?;
    let midi: f32 = a[2].parse()?;
    for (n, f, amp) in mir_engine::invariantes::parciais_da_nota(&audio, onset, midi) {
        println!("{n} {f:.4} {amp:.3}");
    }
    Ok(())
}
