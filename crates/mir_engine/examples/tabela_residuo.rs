//! Gera a tabela de treino com onsets do app + 50 features + bloco de
//! resíduo/ataque (55 features). Manifesto TSV: `gravacao<TAB>classe<TAB>grupo`.
//! Uso: `tabela_residuo <manifesto.tsv> <dir_audio> <saida.tsv>`.

use std::io::Write;

const TAXA: u32 = 22_050;

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let a: Vec<String> = std::env::args().skip(1).collect();
    let (manifesto, dir, saida) = (&a[0], &a[1], &a[2]);
    let texto = std::fs::read_to_string(manifesto)?;
    let mut linhas = texto.lines();
    let cab: Vec<&str> = linhas
        .next()
        .ok_or("manifesto vazio")?
        .split('\t')
        .collect();
    let idx = |n: &str| cab.iter().position(|c| *c == n);
    let ig = idx("gravacao").ok_or("falta gravacao")?;
    let ic = idx("classe").ok_or("falta classe")?;
    let igr = idx("grupo");
    let ip = idx("pico");

    let mut out = std::fs::File::create(saida)?;
    write!(out, "grupo\tgravacao\tonset_s\tmidi\tclasse")?;
    for i in 0..50 {
        write!(out, "\tb{i}")?;
    }
    for n in mir_engine::identidade_descritor::RESIDUO {
        write!(out, "\t{n}")?;
    }
    writeln!(out)?;

    let mut total_notas = 0usize;
    let mut arquivos = 0usize;
    for (linha_num, l) in linhas.enumerate() {
        let c: Vec<&str> = l.split('\t').collect();
        if c.len() <= ig.max(ic).max(igr.unwrap_or(0)) {
            continue;
        }
        let g = c[ig];
        let grupo = igr.map_or(g, |i| c[i]);
        let classe = c[ic];
        let caminho = std::path::Path::new(dir).join(g);
        let audio = mir_engine::decode::abrir(&caminho)?;
        let mut amostras = if audio.taxa == TAXA {
            audio.amostras.clone()
        } else {
            mir_engine::resample::reamostrar(&audio.amostras, audio.taxa, TAXA)
        };
        let mut pico = amostras.iter().fold(0.0f32, |m, v| m.max(v.abs()));
        if let Some(i) = ip {
            if let Ok(v) = c.get(i).copied().unwrap_or("").parse::<f32>() {
                if v > 0.0 {
                    pico = v;
                }
            }
        }
        if pico > 0.0 {
            for v in &mut amostras {
                *v /= pico;
            }
        }
        let notas = mir_engine::identidade::notas_isoladas(&audio);
        let mut escritas = 0usize;
        for nota in notas.iter().take(200) {
            let f = mir_engine::identidade_descritor::features_com_residuo_da_nota(
                &amostras,
                nota.inicio_s,
            );
            let midi =
                mir_engine::identidade::midi_do_audio(&amostras, nota.inicio_s).unwrap_or(60.0);
            write!(
                out,
                "{grupo}\t{g}\t{:.3}\t{midi:.2}\t{classe}",
                nota.inicio_s
            )?;
            for v in &f {
                write!(out, "\t{v:.6}")?;
            }
            writeln!(out)?;
            escritas += 1;
        }
        total_notas += escritas;
        arquivos += 1;
        if arquivos % 25 == 0 {
            eprintln!("[{linha_num}] {arquivos} arquivos, {total_notas} notas");
        }
    }
    eprintln!("fim: {arquivos} arquivos, {total_notas} notas");
    Ok(())
}
