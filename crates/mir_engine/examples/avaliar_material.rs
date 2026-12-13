//! Avalia o pipeline REAL do app (notas_isoladas -> 50 features -> 2 modelos)
//! por gravação. Uso: `avaliar_material <tabela.csv> <dir_audio> <piano.onnx> <material.onnx>`.

use std::collections::HashMap;

fn publico(p_piano: f32, p4: [f32; 4]) -> &'static str {
    let p_violao = p4[0] + p4[2];
    let p_guitarra = p4[1];
    if p_piano >= 0.50 {
        "piano"
    } else if p_violao >= 0.45 && p_violao >= p_guitarra {
        "violao"
    } else if p_guitarra >= 0.45 {
        "guitarra"
    } else {
        "indefinido"
    }
}

fn rotulo(classe: &str) -> &'static str {
    match classe {
        "piano" => "piano",
        "nylon" | "aco" => "violao",
        "eletrica" | "electric" => "guitarra",
        _ => "?",
    }
}

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let a: Vec<String> = std::env::args().skip(1).collect();
    let (tabela, dir, mp, mm) = (&a[0], &a[1], &a[2], &a[3]);
    let modelo_piano = std::fs::read(mp)?;
    let modelo_material = std::fs::read(mm)?;
    let texto = std::fs::read_to_string(tabela)?;
    let mut linhas = texto.lines();
    let cab: Vec<&str> = linhas.next().ok_or("vazia")?.split(',').collect();
    let ig = cab
        .iter()
        .position(|c| *c == "gravacao")
        .ok_or("falta gravacao")?;
    let ic = cab
        .iter()
        .position(|c| *c == "classe")
        .ok_or("falta classe")?;
    let mut classes: Vec<(String, String)> = Vec::new();
    let mut vistos = HashMap::new();
    for l in linhas {
        let c: Vec<&str> = l.split(',').collect();
        if c.len() <= ig.max(ic) {
            continue;
        }
        let g = c[ig].to_owned();
        if vistos.insert(g.clone(), ()).is_none() {
            classes.push((g, c[ic].to_owned()));
        }
    }
    let mut acertos = 0;
    let mut total = 0;
    for (g, classe) in &classes {
        let caminho = std::path::Path::new(dir).join(g);
        let audio = mir_engine::decode::abrir(&caminho)?;
        let notas = mir_engine::identidade::notas_isoladas(&audio);
        if notas.is_empty() {
            println!("{g}\t{classe}\tsem_notas");
            continue;
        }
        let feats: Vec<Vec<f32>> = notas
            .iter()
            .take(200)
            .map(|n| mir_engine::identidade_descritor::features_da_nota(&audio, n.inicio_s, 0.6))
            .collect();
        let bin = mir_engine::identidade_descritor::classificar_notas_bytes(&modelo_piano, &feats)?;
        let qua =
            mir_engine::identidade_descritor::classificar_notas_bytes(&modelo_material, &feats)?;
        let n = bin.len() as f32;
        let p_piano = bin
            .iter()
            .map(|v| v.probabilidades.get(1).copied().unwrap_or(0.0))
            .sum::<f32>()
            / n;
        let mut p4 = [0.0f32; 4];
        for (i, v) in p4.iter_mut().enumerate() {
            *v = qua
                .iter()
                .map(|q| q.probabilidades.get(i).copied().unwrap_or(0.0))
                .sum::<f32>()
                / n;
        }
        let dec = publico(p_piano, p4);
        let real = rotulo(classe);
        if dec == real {
            acertos += 1;
        }
        total += 1;
        println!(
            "{g}\t{classe}\t{dec}\tp_piano={p_piano:.3}\tp_violao={:.3}\tp_guitarra={:.3}\tnotas={}",
            p4[0] + p4[2],
            p4[1],
            bin.len()
        );
    }
    eprintln!(
        "acerto publico {acertos}/{total} = {:.3}",
        acertos as f32 / total.max(1) as f32
    );
    Ok(())
}
