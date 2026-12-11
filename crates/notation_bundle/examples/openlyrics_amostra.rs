//! Escreve uma **amostra OpenLyrics** para o teste de compatibilidade (R1-B).
//!
//! Uso: `cargo run -p notation_bundle --example openlyrics_amostra -- <saida.xml>`
fn main() -> Result<(), Box<dyn std::error::Error>> {
    let destino = std::env::args()
        .nth(1)
        .unwrap_or_else(|| "/tmp/kentron-amostra.xml".to_owned());
    // `--openlp` gera o XML do OpenLP — o formato que o Holyrics abre (medido em
    // 2026-12-10). Sem a opção, sai OpenLyrics 0.9 (a norma).
    let openlp = std::env::args().any(|a| a == "--openlp");
    // `--holyrics` gera o JSON `Music` — o que o consumidor importa de fato
    // (medido em 2026-12-10, caminho Música → Importar → Outros).
    let holyrics = std::env::args().any(|a| a == "--holyrics");
    // Cifra de exemplo com seções, acordes e duas estrofes — o suficiente para
    // um consumidor mostrar seções, acordes e navegação.
    let input = "{title: Santo é o Senhor}\n{key: G}\n{artist: Kentron}\n\n\
[Verse]\n[G]Santo, [D]santo, [Em]santo é o Se[C]nhor\n\
[G]Toda a [D]terra o [C]louva\n\n\
[Chorus]\n[G]Cantai [D]todos, [Em]celebrai [C]com alegria\n";
    let song = notation_bundle::chordpro::ChordProParser::parse(input)?;
    let xml = if holyrics {
        notation_bundle::holyrics::export_json(&song)
    } else if openlp {
        notation_bundle::openlyrics::export_openlp(&song)
    } else {
        notation_bundle::openlyrics::export(&song)?
    };
    std::fs::write(&destino, xml)?;
    println!("{destino}");
    Ok(())
}
