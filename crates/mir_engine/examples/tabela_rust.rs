//! Gera a tabela de features (50 base + 10 invariantes) com o MESMO código que o
//! app usa. Uso: `tabela_rust <tabela.csv> <dir_audio> <saida.csv>`.
//!
//! Normaliza cada gravação por pico (como a extração do treino) e reamostra uma
//! vez só por gravação. Cada linha de saída copia os metadados da entrada.

use std::collections::HashMap;
use std::io::Write;

const TAXA: u32 = 22_050;

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let a: Vec<String> = std::env::args().skip(1).collect();
    let (tabela, dir, saida) = (&a[0], &a[1], &a[2]);
    let texto = std::fs::read_to_string(tabela)?;
    let mut linhas = texto.lines();
    let cabecalho: Vec<&str> = linhas.next().ok_or("tabela vazia")?.split(',').collect();
    let idx = |nome: &str| cabecalho.iter().position(|c| *c == nome);
    let (ig, io, im) = (
        idx("gravacao").ok_or("falta gravacao")?,
        idx("onset_s").ok_or("falta onset_s")?,
        idx("midi").ok_or("falta midi")?,
    );
    let meta: Vec<usize> = [
        "classe",
        "grupo",
        "cadeia",
        "par",
        "papel",
        "aumento",
        "teste_apenas",
    ]
    .iter()
    .filter_map(|n| idx(n))
    .collect();
    let meta_nomes: Vec<&str> = meta.iter().map(|&i| cabecalho[i]).collect();

    let mut por_gravacao: HashMap<String, Vec<Vec<String>>> = HashMap::new();
    let mut ordem: Vec<String> = Vec::new();
    for l in linhas {
        if l.trim().is_empty() {
            continue;
        }
        let c: Vec<String> = l.split(',').map(str::to_owned).collect();
        let g = c[ig].clone();
        if !por_gravacao.contains_key(&g) {
            ordem.push(g.clone());
        }
        por_gravacao.entry(g).or_default().push(c);
    }

    let mut out = std::fs::File::create(saida)?;
    write!(out, "gravacao,onset_s,midi")?;
    for n in &meta_nomes {
        write!(out, ",{n}")?;
    }
    for i in 0..50 {
        write!(out, ",b{i}")?;
    }
    for n in mir_engine::invariantes::INVARIANTES {
        write!(out, ",{n}")?;
    }
    writeln!(out)?;

    for (gi, g) in ordem.iter().enumerate() {
        let caminho = std::path::Path::new(dir).join(g);
        let audio = mir_engine::decode::abrir(&caminho)?;
        let mut amostras = if audio.taxa == TAXA {
            audio.amostras.clone()
        } else {
            mir_engine::resample::reamostrar(&audio.amostras, audio.taxa, TAXA)
        };
        let pico = amostras.iter().fold(0.0f32, |m, v| m.max(v.abs()));
        if pico > 0.0 {
            for v in &mut amostras {
                *v /= pico;
            }
        }
        for c in &por_gravacao[g] {
            let onset: f32 = c[io].parse()?;
            let midi: f32 = c[im].parse()?;
            let ini = (onset * TAXA as f32).round().max(0.0) as usize;
            let fim = (ini + (0.6 * TAXA as f32).round() as usize).min(amostras.len());
            let trecho = if ini < fim { &amostras[ini..fim] } else { &[] };
            let f50 = mir_engine::identidade_descritor::features_do_trecho(trecho);
            let inv = mir_engine::invariantes::invariantes_do_audio(&amostras, onset, midi);
            write!(out, "{g},{onset},{midi}")?;
            for &mi in &meta {
                write!(out, ",{}", c[mi])?;
            }
            for v in f50 {
                write!(out, ",{v:.6}")?;
            }
            for v in inv {
                write!(out, ",{v:.6}")?;
            }
            writeln!(out)?;
        }
        eprintln!("[{}/{}] {g}", gi + 1, ordem.len());
    }
    Ok(())
}
