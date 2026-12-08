//! Distribuição por classe do **envelope por nota** — a ferramenta do E-002.
//!
//! Uso:
//! ```text
//! cargo run --release --example identidade_dump -- <audio> [audio...]
//! ```
//!
//! Imprime, por arquivo, a contagem por classe e as medianas das retenções.

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let caminhos: Vec<String> = std::env::args().skip(1).collect();
    if caminhos.is_empty() {
        eprintln!("uso: identidade_dump <audio> [audio...]");
        return Ok(());
    }
    println!(
        "{:>28} {:>5} {:>6} {:>5} {:>6} {:>4} {:>4} {:>7} {:>7}",
        "arquivo", "notas", "dedil", "tecla", "sust", "perc", "ind", "ret100", "ret300"
    );
    for caminho in caminhos {
        let audio = mir_engine::decode::abrir(std::path::Path::new(&caminho))?;
        let d = mir_engine::identidade::distribuicao(&audio);
        let nome = std::path::Path::new(&caminho)
            .file_name()
            .map(|n| {
                n.to_string_lossy()
                    .chars()
                    .rev()
                    .take(28)
                    .collect::<String>()
                    .chars()
                    .rev()
                    .collect::<String>()
            })
            .unwrap_or_default();
        println!(
            "{nome:>28} {:>5} {:>6} {:>5} {:>6} {:>4} {:>4} {:>7.2} {:>7.2}",
            d.notas,
            d.dedilhado,
            d.tecla,
            d.sustentado,
            d.percussivo,
            d.indefinido,
            d.mediana_100ms,
            d.mediana_300ms
        );
    }
    Ok(())
}
