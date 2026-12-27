//! Mostra o ChordPro do caminho real (`cifra_com_grade`) com a letra oficial +
//! as palavras do ASR — o caso do acorde por sílaba.
//!
//! Uso: `cargo run -q -p kentron_ffi --example cifra_com_grade -- letra.txt audio.wav asr.json [biblioteca]`
//!
//! Com a pasta da biblioteca, os acordes são revistos pelos stems e pelo leitor
//! de notas que houver nela.

use kentron_ffi::bridge::{PalavraTempo, cifra_com_grade};

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let args: Vec<String> = std::env::args().collect();
    let letra = std::fs::read_to_string(&args[1])?;
    let audio = args[2].clone();
    let json = std::fs::read_to_string(&args[3])?;
    let palavras = palavras_do_json(&json);
    let biblioteca = args.get(4).cloned().unwrap_or_default();
    let cifra = cifra_com_grade(
        biblioteca,
        audio,
        letra,
        "Teste".to_string(),
        None,
        "bemóis".to_string(),
        palavras,
    )?;
    println!("{cifra}");
    Ok(())
}

fn palavras_do_json(json: &str) -> Vec<PalavraTempo> {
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
        let mut cur: Option<(String, f64, f64)> = None;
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
                    out.push(PalavraTempo {
                        texto: c.0,
                        inicio_s: c.1 as f32,
                        fim_s: c.2 as f32,
                    });
                }
                cur = Some((text.trim().to_string(), from, to));
            } else if let Some(c) = cur.as_mut() {
                c.0.push_str(text);
                c.2 = to;
            }
        }
        if let Some(c) = cur.take() {
            out.push(PalavraTempo {
                texto: c.0,
                inicio_s: c.1 as f32,
                fim_s: c.2 as f32,
            });
        }
    }
    out
}
