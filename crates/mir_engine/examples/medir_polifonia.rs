//! Mede a transcrição polifônica (Basic Pitch) contra um gabarito de notas.
//!
//! Uso:
//!   cargo run --release -p mir_engine --example medir_polifonia -- \
//!       <audio.wav> <gabarito.json> [--modelo <nmp.onnx>] [--varre]
//!
//! `gabarito.json` é uma lista de `{ "start": s, "midi": m }` (o `end` é
//! ignorado nesta medida; o critério é o do `mir_eval` de transcrição: mesma
//! altura e ataque a ≤ 50 ms, casamento guloso pelo ataque mais próximo).
//! `--varre` testa uma grade de limiares de ataque/quadro e a melodia trick.

use std::collections::HashSet;
use std::path::{Path, PathBuf};

use mir_engine::pitch_polifonico::{
    Ativacoes, LIMIAR_ATAQUE, LIMIAR_QUADRO, Limiares, NotaPolifonica, caminho_padrao,
    decodificar_com, inferir,
};

#[derive(serde::Deserialize)]
struct Verdade {
    start: f32,
    midi: u8,
}

const JANELA_S: f32 = 0.05;

struct Placar {
    tp: usize,
    previstos: usize,
    verdadeiros: usize,
    precisao: f32,
    revocacao: f32,
    f1: f32,
}

fn avaliar(verdade: &[Verdade], estimados: &[NotaPolifonica]) -> Placar {
    let mut usados = HashSet::new();
    let mut tp = 0usize;
    for r in verdade {
        let mut melhor: Option<(f32, usize)> = None;
        for (i, e) in estimados.iter().enumerate() {
            if usados.contains(&i) || e.midi != r.midi {
                continue;
            }
            let diferenca = (e.inicio_s - r.start).abs();
            if diferenca <= JANELA_S && melhor.is_none_or(|(atual, _)| diferenca < atual) {
                melhor = Some((diferenca, i));
            }
        }
        if let Some((_, i)) = melhor {
            usados.insert(i);
            tp += 1;
        }
    }
    let p = if estimados.is_empty() {
        0.0
    } else {
        tp as f32 / estimados.len() as f32
    };
    let r = if verdade.is_empty() {
        0.0
    } else {
        tp as f32 / verdade.len() as f32
    };
    let f1 = if p + r > 0.0 {
        2.0 * p * r / (p + r)
    } else {
        0.0
    };
    Placar {
        tp,
        previstos: estimados.len(),
        verdadeiros: verdade.len(),
        precisao: p,
        revocacao: r,
        f1,
    }
}

fn imprime(nome: &str, p: &Placar) {
    println!(
        "{nome}: TP {}/{} (previstos {}) · precisão {:.3} · revocação {:.3} · F1 {:.3}",
        p.tp, p.verdadeiros, p.previstos, p.precisao, p.revocacao, p.f1
    );
}

fn main() -> Result<(), String> {
    let args: Vec<String> = std::env::args().skip(1).collect();
    if args.len() < 2 {
        return Err(
            "uso: medir_polifonia <audio.wav> <gabarito.json> [--modelo <nmp.onnx>] [--varre]"
                .to_owned(),
        );
    }
    let audio_path = PathBuf::from(&args[0]);
    let verdade_path = PathBuf::from(&args[1]);
    let modelo = if let Some(pos) = args.iter().position(|a| a == "--modelo") {
        PathBuf::from(args.get(pos + 1).ok_or("--modelo exige um caminho")?)
    } else {
        caminho_padrao()
    };
    let varre = args.iter().any(|a| a == "--varre");
    let ler_f32 = |bandeira: &str| -> Result<Option<f32>, String> {
        let Some(pos) = args.iter().position(|a| a == bandeira) else {
            return Ok(None);
        };
        let valor = args
            .get(pos + 1)
            .ok_or_else(|| format!("{bandeira} exige um número"))?;
        valor
            .parse::<f32>()
            .map(Some)
            .map_err(|_| format!("{bandeira} inválido: {valor}"))
    };
    let limiares_personalizados = Limiares {
        ataque: ler_f32("--ataque")?.unwrap_or(LIMIAR_ATAQUE),
        quadro: ler_f32("--quadro")?.unwrap_or(LIMIAR_QUADRO),
        melodia_trick: !args.iter().any(|a| a == "--sem-melodia"),
        ..Limiares::oficial()
    };
    let texto = std::fs::read_to_string(&verdade_path)
        .map_err(|e| format!("ler {}: {e}", verdade_path.display()))?;
    let verdade: Vec<Verdade> =
        serde_json::from_str(&texto).map_err(|e| format!("gabarito JSON: {e}"))?;
    let audio = mir_engine::decode::abrir(&audio_path)?;
    let ativacoes: Ativacoes = inferir(&audio, Path::new(&modelo))?;
    let padrao = avaliar(&verdade, &decodificar_com(&ativacoes, &Limiares::oficial()));
    imprime("limiares oficiais", &padrao);
    let medido = avaliar(&verdade, &decodificar_com(&ativacoes, &Limiares::medido()));
    imprime("limiares medidos", &medido);
    if limiares_personalizados.ataque != LIMIAR_ATAQUE
        || limiares_personalizados.quadro != LIMIAR_QUADRO
        || !limiares_personalizados.melodia_trick
    {
        let p = avaliar(
            &verdade,
            &decodificar_com(&ativacoes, &limiares_personalizados),
        );
        imprime("limiares escolhidos", &p);
    }
    if !varre {
        return Ok(());
    }
    let mut placares: Vec<(f32, String, Placar)> = Vec::new();
    for &ataque in &[0.3f32, 0.4, 0.5, 0.6, 0.7] {
        for &quadro in &[0.2f32, 0.3, 0.4, 0.5] {
            for &melodia in &[true, false] {
                let limiares = Limiares {
                    ataque,
                    quadro,
                    melodia_trick: melodia,
                    ..Limiares::default()
                };
                let p = avaliar(&verdade, &decodificar_com(&ativacoes, &limiares));
                let nome = format!("ataque {ataque:.1} · quadro {quadro:.1} · melodia {melodia}");
                placares.push((p.f1, nome, p));
            }
        }
    }
    placares.sort_by(|a, b| b.0.partial_cmp(&a.0).unwrap_or(std::cmp::Ordering::Equal));
    for (_, nome, p) in placares.iter().take(8) {
        imprime(nome, p);
    }
    Ok(())
}
