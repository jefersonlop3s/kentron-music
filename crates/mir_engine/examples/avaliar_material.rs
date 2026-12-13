//! Avalia o pipeline REAL do app (notas_isoladas -> 50 features -> 2 modelos)
//! por gravação. Uso: `avaliar_material <tabela.csv> <dir_audio> <piano.onnx> <material.onnx>`.

use std::collections::HashMap;
use std::io::Write;

const TAXA: u32 = 22_050;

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
    let mut out = std::io::stdout();
    for (g, classe) in &classes {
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
        if notas.is_empty() {
            writeln!(out, "{g}\t{classe}\tsem_notas")?;
            continue;
        }
        let feats: Vec<Vec<f32>> = notas
            .iter()
            .take(200)
            .map(|n| {
                let ini = (n.inicio_s * TAXA as f32).round().max(0.0) as usize;
                let fim = (ini + (0.6 * TAXA as f32) as usize).min(amostras.len());
                let trecho = if ini < fim { &amostras[ini..fim] } else { &[] };
                mir_engine::identidade_descritor::features_do_trecho(trecho)
            })
            .collect();
        let bin = mir_engine::identidade_descritor::classificar_notas_bytes(&modelo_piano, &feats)?;
        let qua =
            mir_engine::identidade_descritor::classificar_notas_bytes(&modelo_material, &feats)?;
        let evidencia: Vec<bool> = notas
            .iter()
            .take(200)
            .map(|nota| {
                mir_engine::identidade_descritor::energia_abaixo(&amostras, nota.inicio_s, 55.0)
                    <= 0.05
            })
            .collect();
        let probs_bin: Vec<Vec<f32>> = bin.iter().map(|v| v.probabilidades.clone()).collect();
        let probs_qua: Vec<Vec<f32>> = qua.iter().map(|v| v.probabilidades.clone()).collect();
        let (p_piano, p4, tem_corda) =
            mir_engine::identidade_descritor::agregar_com_gate(&probs_bin, &probs_qua, &evidencia);
        let mut atk = Vec::new();
        let mut cen = Vec::new();
        let mut am = Vec::new();
        for (i, nota) in notas.iter().take(200).enumerate() {
            let Some(midi) = mir_engine::identidade::midi_do_audio(&amostras, nota.inicio_s) else {
                continue;
            };
            let inv = mir_engine::invariantes::invariantes_do_audio(&amostras, nota.inicio_s, midi);
            atk.push(inv[9]);
            am.push(inv[7]);
            cen.push(feats[i].get(40).copied().unwrap_or(f32::INFINITY));
        }
        let fracao = mir_engine::identidade_descritor::fracao_na_caixa_do_di(&atk, &cen, &am);
        let dec = if fracao >= 0.30 {
            "guitarra"
        } else if tem_corda {
            publico(p_piano, p4)
        } else {
            "indefinido"
        };
        let real = rotulo(classe);
        if dec == real {
            acertos += 1;
        }
        total += 1;
        writeln!(
            out,
            "{g}\t{classe}\t{dec}\tp_piano={p_piano:.3}\tp_violao={:.3}\tp_guitarra={:.3}\tnotas={}",
            p4[0] + p4[2],
            p4[1],
            bin.len()
        )?;
        out.flush()?;
    }
    eprintln!(
        "acerto publico {acertos}/{total} = {:.3}",
        acertos as f32 / total.max(1) as f32
    );
    Ok(())
}
