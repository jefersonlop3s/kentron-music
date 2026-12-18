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
        "arquivo", "notas", "curto", "medio", "sust", "perc", "ind", "ret100", "ret300"
    );
    for caminho in caminhos {
        let audio = mir_engine::decode::abrir(std::path::Path::new(&caminho))?;
        let d = mir_engine::identidade::distribuicao(&audio);
        let v = mir_engine::identidade::familia(&audio);
        println!(
            "   família {:?} · ataque_ms {:.0} · flatness_ataque {:.4} · modulação {:.0} cents · retenção {:.2}",
            v.familia, v.ataque_ms, v.ataque, v.modulacao, v.retencao
        );
        if std::env::var_os("KENTRON_NOTAS").is_some() {
            for n in mir_engine::identidade::notas_isoladas(&audio) {
                let r1 = n
                    .retencao_1000ms
                    .map_or("—".to_owned(), |v| format!("{v:.2}"));
                let r2 = n
                    .retencao_2000ms
                    .map_or("—".to_owned(), |v| format!("{v:.2}"));
                println!(
                    "   {:7.2}s  ret100 {:.2}  ret300 {:.2}  ret1s {r1:>4}  ret2s {r2:>4}  ataque {:>4} ms  {:?}",
                    n.inicio_s,
                    n.retencao_100ms,
                    n.retencao_300ms,
                    n.ataque_ms.map_or("None".to_owned(), |v| format!("{v:.0}")),
                    n.classe
                );
            }
        }
        let nome = std::path::Path::new(&caminho)
            .file_name()
            .map(|n| n.to_string_lossy().into_owned())
            .unwrap_or_default();
        println!(
            "{nome:>28} {:>5} {:>6} {:>5} {:>6} {:>4} {:>4} {:>7.2} {:>7.2}",
            d.notas,
            d.curto,
            d.medio,
            d.sustentado,
            d.percussivo,
            d.indefinido,
            d.mediana_100ms,
            d.mediana_300ms
        );
    }
    Ok(())
}
