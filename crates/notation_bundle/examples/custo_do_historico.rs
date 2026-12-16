//! Mede o custo de **abrir a biblioteca** com o histórico de revisões da cifra
//! (ADR-0040): a mesma biblioteca com 0, 5 e 20 revisões por obra.
//!
//! O histórico põe até 20 arquivos extras por obra no disco, e `load_library` abre o
//! bundle de toda obra que o índice lista. Este medidor existe para que a ADR não
//! decida o custo por estimativa: ele grava as bibliotecas num diretório temporário,
//! lê cada uma várias vezes e imprime a mediana, o disco usado e o número de arquivos.
//!
//! Uso: `cargo run --release -q -p notation_bundle --example custo_do_historico -- [obras]`
//! (o padrão são 200 obras; a cifra de teste tem ~2 KB, o tamanho de uma cifra de culto).
//!
//! O que a medida **não** diz: o disco frio de um celular (a leitura aqui é de um SSD
//! com cache quente) e a cifra de 1 MB do pior caso. Dá a ordem de grandeza e a razão
//! entre 0 e 20 revisões, que é o que a decisão precisa.

use std::path::Path;
use std::time::Instant;

use notation_bundle::bundle::{Library, SongBundle, SongId};
use notation_bundle::bundle_store::{load_library, save_bundle, save_library};
use notation_bundle::chordpro::ChordProParser;
use notation_bundle::revisao::{Destino, NovaRevisao, Origem};

/// Uma cifra de ~2 KB (4 seções, acordes sobre a letra) que muda de `variante` em `variante`.
fn cifra(titulo: &str, variante: usize) -> String {
    let mut texto = format!("{{title: {titulo}}}\n{{key: G}}\n");
    for secao in 0..4 {
        texto.push_str(&format!("\n[Verso {}]\n", secao + 1));
        for linha in 0..8 {
            texto.push_str(&format!(
                "[G]Santo, santo, [D]santo é o {variante} Senhor [Em]Deus {secao}-{linha} [C]todo-poderoso\n"
            ));
        }
    }
    texto
}

fn gravar_biblioteca(
    base: &Path,
    obras: usize,
    revisoes: usize,
) -> Result<(), Box<dyn std::error::Error>> {
    std::fs::create_dir_all(base)?;
    let mut indice = Library::new();
    for n in 0..obras {
        let id = format!("obra-{n:04}");
        let titulo = format!("Obra {n}");
        let song = ChordProParser::parse(&cifra(&titulo, 0))?;
        let mut bundle = SongBundle::new(SongId::new(&id)?, song)?;
        for variante in 1..=revisoes {
            bundle.gravar_revisao(
                &cifra(&titulo, variante),
                NovaRevisao::nova(Origem::Digitada, Destino::Atual),
            )?;
        }
        save_bundle(&base.join(&id), &bundle, None)?;
        indice.add(bundle)?;
    }
    save_library(base, &indice)?;
    Ok(())
}

fn contar(dir: &Path) -> (usize, u64) {
    let (mut arquivos, mut bytes) = (0, 0);
    let mut pendentes = vec![dir.to_path_buf()];
    while let Some(atual) = pendentes.pop() {
        for entrada in std::fs::read_dir(&atual).into_iter().flatten().flatten() {
            let caminho = entrada.path();
            if caminho.is_dir() {
                pendentes.push(caminho);
            } else {
                arquivos += 1;
                bytes += entrada.metadata().map_or(0, |m| m.len());
            }
        }
    }
    (arquivos, bytes)
}

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let obras: usize = std::env::args()
        .nth(1)
        .and_then(|a| a.parse().ok())
        .unwrap_or(200);
    let raiz = std::env::temp_dir().join(format!("kentron-custo-historico-{}", std::process::id()));
    println!("{obras} obras, cifra de ~2 KB; mediana de 7 leituras de `load_library`");
    println!(
        "{:>10} {:>10} {:>12} {:>14} {:>10}",
        "revisões", "arquivos", "disco (KB)", "mediana (ms)", "ms/obra"
    );
    let mut base_ms = 0.0_f64;
    for revisoes in [0_usize, 5, 20] {
        let dir = raiz.join(format!("r{revisoes}"));
        gravar_biblioteca(&dir, obras, revisoes)?;
        let (arquivos, bytes) = contar(&dir);
        let mut tempos = Vec::new();
        for _ in 0..7 {
            let t = Instant::now();
            let lida = load_library(&dir)?;
            tempos.push(t.elapsed().as_secs_f64() * 1000.0);
            assert_eq!(lida.len(), obras, "a biblioteca lida tem as obras todas");
        }
        tempos.sort_by(f64::total_cmp);
        let mediana = tempos[tempos.len() / 2];
        if revisoes == 0 {
            base_ms = mediana;
        }
        println!(
            "{revisoes:>10} {arquivos:>10} {:>12} {mediana:>14.1} {:>10.3}   ({:.1}x)",
            bytes / 1024,
            mediana / obras as f64,
            mediana / base_ms.max(f64::EPSILON)
        );
    }
    std::fs::remove_dir_all(&raiz)?;
    Ok(())
}
