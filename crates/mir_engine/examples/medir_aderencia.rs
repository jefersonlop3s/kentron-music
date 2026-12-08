//! Mede a **aderência** que o `cifraComGrade` usa: a letra oficial do trecho
//! contra as palavras do ASR (o MIMO). O núcleo do alinhamento é o
//! `aderencia::medir` (mesmo que o `cifra_com_grade` chama via
//! `analyze_com_letra_e_tempos`); aqui sem áudio/acordes, para isolar cobertura
//! e tempos.
//!
//! Uso: `cargo run -q -p mir_engine --example medir_aderencia -- letra.txt asr.json`
//! (o JSON é o `-ojf` do whisper.cpp).

use mir_engine::aderencia::{self, PalavraAsr};
use mir_engine::lyrics;

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let args: Vec<String> = std::env::args().collect();
    let texto = std::fs::read_to_string(&args[1])?;
    let json = std::fs::read_to_string(&args[2])?;
    let letra = lyrics::do_usuario(&texto, None)?;
    let palavras = palavras_do_json(&json);
    let a = aderencia::medir(&letra, &palavras);
    println!(
        "cobertura={:.3} casadas={}/{} fora={} ({:.1}%) em_bloco={} repeticoes={} repetidas={} aviso={}",
        a.cobertura,
        a.casadas,
        a.palavras_letra,
        a.fora_da_letra,
        a.fora_da_letra_fracao * 100.0,
        a.fora_da_letra_em_bloco,
        a.repeticoes,
        a.repetidas_palavras,
        a.aviso_letra_incompleta
    );
    for l in &a.linhas {
        println!(
            "  linha {:>2} casadas {:>2}/{:>2} {:?}-{:?}  {}",
            l.indice, l.casadas, l.palavras, l.inicio_s, l.fim_s, l.texto
        );
    }
    Ok(())
}

fn palavras_do_json(json: &str) -> Vec<PalavraAsr> {
    let Ok(v) = serde_json::from_str::<serde_json::Value>(json) else {
        return Vec::new();
    };
    let mut out = Vec::new();
    let Some(segs) = v["transcription"].as_array() else {
        return out;
    };
    for seg in segs {
        let Some(toks) = seg["tokens"].as_array() else {
            continue;
        };
        let mut cur: Option<(String, f32, f32)> = None;
        for tk in toks {
            let text = tk["text"].as_str().unwrap_or("");
            if text.is_empty() || text.starts_with('[') {
                continue;
            }
            let from = tk["offsets"]["from"].as_f64().unwrap_or(-1.0) / 1000.0;
            let to = tk["offsets"]["to"].as_f64().unwrap_or(-1.0) / 1000.0;
            if from < 0.0 {
                continue;
            }
            if text.starts_with(' ') {
                if let Some(c) = cur.take() {
                    out.push(PalavraAsr {
                        texto: c.0,
                        inicio_s: c.1,
                        fim_s: c.2,
                    });
                }
                cur = Some((text.trim().to_string(), from as f32, to as f32));
            } else if let Some(c) = cur.as_mut() {
                c.0.push_str(text);
                c.2 = to as f32;
            }
        }
        if let Some(c) = cur.take() {
            out.push(PalavraAsr {
                texto: c.0,
                inicio_s: c.1,
                fim_s: c.2,
            });
        }
    }
    out
}
