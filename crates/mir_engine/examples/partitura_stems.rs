//! A partitura da banda pela linha de comando (ADR-0074): separa os stems, se
//! preciso, e chama o motor. Grava também os WAVs para conferir de ouvido.
//!
//! ```text
//! cargo run --release -p mir_engine --example partitura_stems -- \
//!     "musica.mp3" saida/ [--compasso 4/4] [--bpm 72] [--sem-conferencia]
//! ```
//!
//! Os stems já gravados em `saida/stems/` são reaproveitados.

use std::path::Path;

use mir_engine::partitura_banda::{Falha, Pedido, STEMS_LIDOS, gerar};
use mir_engine::{batidas, decode, pitch_polifonico, stems_onnx};

fn perguntar_compasso() -> Result<(u8, u8), String> {
    eprint!("O motor não tem certeza do compasso. Qual é (ex.: 4/4, 3/4, 6/8)? ");
    let mut linha = String::new();
    std::io::stdin()
        .read_line(&mut linha)
        .map_err(|e| e.to_string())?;
    notation_bundle::chordpro::metro_valido(linha.trim())
}

fn main() -> Result<(), String> {
    const USO: &str = "uso: partitura_stems <musica> <pasta-de-saida> [--compasso 4/4] [--bpm 72]";
    let args: Vec<String> = std::env::args().skip(1).collect();
    let [musica, saida, ..] = args.as_slice() else {
        return Err(USO.to_owned());
    };
    let valor = |nome: &str| {
        args.iter()
            .position(|a| a == nome)
            .and_then(|i| args.get(i + 1))
    };
    let (musica, saida) = (Path::new(musica), Path::new(saida));
    let peso_notas = Path::new("models/weights/basic_pitch").join(pitch_polifonico::PESOS_ARQUIVO);
    if !peso_notas.is_file() {
        return Err("falta o peso das notas: rode scripts/baixar-peso-basic-pitch.sh".to_owned());
    }
    let stems = saida.join("stems");
    if !STEMS_LIDOS
        .iter()
        .all(|n| stems.join(format!("{n}.wav")).is_file())
    {
        let peso = stems_onnx::caminho_padrao();
        if !peso.is_file() {
            return Err("falta o peso do separador: rode scripts/baixar-pesos.sh".to_owned());
        }
        eprintln!("separando os stems (demora alguns minutos)…");
        std::fs::create_dir_all(&stems).map_err(|e| e.to_string())?;
        let (audio, estereo) = decode::abrir_estereo(musica)?;
        stems_onnx::separar_para_diretorio_estereo(&audio, estereo.as_deref(), &peso, &stems)?;
    }

    let caminho_batidas = Path::new("apps/kentron_app/assets/models").join(batidas::PESOS_ARQUIVO);
    let peso_batidas = batidas::PesoDeBatidas::novo(
        std::fs::read(&caminho_batidas)
            .map_err(|e| format!("{}: {e}", caminho_batidas.display()))?,
    )?;

    let titulo = musica
        .file_stem()
        .map(|nome| nome.to_string_lossy().into_owned())
        .unwrap_or_default();
    let mut pedido = Pedido {
        musica,
        titulo: &titulo,
        stems: &stems,
        peso_notas: &peso_notas,
        batidas: Some(peso_batidas),
        compasso: valor("--compasso")
            .map(|t| notation_bundle::chordpro::metro_valido(t))
            .transpose()?,
        bpm: valor("--bpm")
            .map(|t| t.parse::<f32>().map_err(|e| format!("--bpm: {e}")))
            .transpose()?,
        conferir: (!args.iter().any(|a| a == "--sem-conferencia")).then_some(saida),
    };
    let progresso = |passo: &str| eprintln!("{passo}…");
    let pronto = match gerar(&pedido, &progresso) {
        Err(Falha::CompassoIncerto) => {
            pedido.compasso = Some(perguntar_compasso()?);
            gerar(&pedido, &progresso)
        }
        outro => outro,
    }
    .map_err(|e| e.to_string())?;

    let arquivo = saida.join("partitura.musicxml");
    std::fs::write(&arquivo, &pronto.musicxml).map_err(|e| e.to_string())?;
    println!(
        "compasso {}/{}, {:.2} BPM, primeiro compasso em {:.2} s, tom {}",
        pronto.compasso.0,
        pronto.compasso.1,
        pronto.bpm,
        pronto.inicio_s,
        pronto.tom.as_deref().unwrap_or("indeterminado")
    );
    for (nome, notas) in &pronto.partes {
        println!("{nome}: {notas} notas/acordes");
    }
    for s in &pronto.secoes {
        println!(
            "{} no compasso {} ({} compassos): solo {}, arranjo {}",
            s.rotulo,
            s.compasso,
            s.compassos,
            s.solo.map_or("—", |o| o.nome()),
            s.arranjo.map_or("—", |o| o.nome())
        );
    }
    println!("partitura: {}", arquivo.display());
    Ok(())
}
