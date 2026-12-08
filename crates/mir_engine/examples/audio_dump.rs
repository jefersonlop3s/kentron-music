//! Despeja o áudio **decodificado** pelo motor, no formato nativo do arquivo:
//! `taxa`, `canais` e as amostras mono em f32 cru. Serve para comparar a
//! decodificação do Symphonia com a de outra ferramenta (ffmpeg), que é a
//! dúvida de 2026-12-08 — mp3 de 48 kHz dava stems que não reconstruíam o mix.
//!
//! Uso:
//! ```text
//! cargo run --release --example audio_dump -- <audio> <saida.bin>
//! ```

use std::io::Write;

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let mut args = std::env::args().skip(1);
    let caminho = args.next().ok_or("faltou o áudio")?;
    let destino = args.next().ok_or("faltou a saída .bin")?;
    let audio = mir_engine::decode::abrir(std::path::Path::new(&caminho))?;
    eprintln!(
        "taxa {} Hz · canais {} · {} amostras · {:.2} s",
        audio.taxa,
        audio.canais,
        audio.amostras.len(),
        audio.duracao()
    );
    let mut arquivo = std::fs::File::create(&destino)?;
    for v in &audio.amostras {
        arquivo.write_all(&v.to_le_bytes())?;
    }
    Ok(())
}
