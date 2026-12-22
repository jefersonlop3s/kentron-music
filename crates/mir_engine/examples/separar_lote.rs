//! Separa os stems de um áudio com o separador do app (o mesmo caminho de
//! `separar_stems`), para o instrumento de medição da transcrição sobre o stem
//! de voz (2026-12-22). Não é produto: só liga o arquivo ao separador.
//!
//! Uso: `separar_lote <pesos.onnx> <audio> <diretorio_de_saida>`

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let mut args = std::env::args().skip(1);
    let pesos = args.next().ok_or("faltou o caminho dos pesos")?;
    let audio_path = args.next().ok_or("faltou o áudio")?;
    let saida = args.next().ok_or("faltou o diretório de saída")?;
    std::fs::create_dir_all(&saida)?;
    let (audio, estereo) = mir_engine::decode::abrir_estereo(std::path::Path::new(&audio_path))?;
    let nomes = mir_engine::stems_onnx::separar_para_diretorio_estereo(
        &audio,
        estereo.as_deref(),
        std::path::Path::new(&pesos),
        std::path::Path::new(&saida),
    )?;
    println!("{}", nomes.join(" "));
    Ok(())
}
