//! Gera a tabela de treino com os onsets do PRÓPRIO app (`notas_isoladas`), para
//! que o modelo aprenda a distribuição que o `classificar_material` vê.
//! Uso: `tabela_app <tabela.csv> <dir_audio> <saida.csv>`.

use std::collections::HashMap;
use std::io::Write;

const TAXA: u32 = 22_050;

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let a: Vec<String> = std::env::args().skip(1).collect();
    let (tabela, dir, saida) = (&a[0], &a[1], &a[2]);
    let texto = std::fs::read_to_string(tabela)?;
    let mut linhas = texto.lines();
    let cab: Vec<&str> = linhas.next().ok_or("vazia")?.split(',').collect();
    let idx = |n: &str| cab.iter().position(|c| *c == n);
    let ig = idx("gravacao").ok_or("falta gravacao")?;
    let ic = idx("classe").ok_or("falta classe")?;
    let it = idx("teste_apenas");
    // gravacao -> (classe, teste_apenas)
    let mut meta: HashMap<String, (String, u8)> = HashMap::new();
    let mut ordem: Vec<String> = Vec::new();
    for l in linhas {
        let c: Vec<&str> = l.split(',').collect();
        if c.len() <= ig.max(ic) {
            continue;
        }
        let g = c[ig].to_owned();
        let ta = it
            .and_then(|i| c.get(i))
            .and_then(|v| v.parse().ok())
            .unwrap_or(0u8);
        if !meta.contains_key(&g) {
            ordem.push(g.clone());
        }
        meta.entry(g).or_insert((c[ic].to_owned(), ta));
    }
    let mut out = std::fs::File::create(saida)?;
    write!(out, "gravacao,onset_s,midi,classe,teste_apenas")?;
    for i in 0..50 {
        write!(out, ",b{i}")?;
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
        let notas = mir_engine::identidade::notas_isoladas(&audio);
        let (classe, ta) = &meta[g];
        for nota in &notas {
            let ini = (nota.inicio_s * TAXA as f32).round().max(0.0) as usize;
            let fim = (ini + (0.6 * TAXA as f32) as usize).min(amostras.len());
            let trecho = if ini < fim { &amostras[ini..fim] } else { &[] };
            let f = mir_engine::identidade_descritor::features_do_trecho(trecho);
            write!(out, "{g},{},60,{classe},{ta}", nota.inicio_s)?;
            for v in f {
                write!(out, ",{v:.6}")?;
            }
            writeln!(out)?;
        }
        eprintln!("[{}/{}] {g}: {} notas", gi + 1, ordem.len(), notas.len());
    }
    Ok(())
}
