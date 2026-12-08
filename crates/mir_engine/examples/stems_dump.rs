//! Despeja a saída **bruta** de um segmento do modelo de separação — a
//! ferramenta do diagnóstico de paridade (2026-12-08).
//!
//! Não grava WAV: escreve os f32 crus de um segmento (1,6,2,N) para comparar
//! com a execução de referência em numpy, sem passar pelo overlap-add nem pelo
//! escritor.
//!
//! Uso:
//! ```text
//! cargo run --release --example stems_dump -- <modelo.onnx> <audio.wav> <saida.bin> [offset_s]
//! ```

use std::io::Write;

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let mut args = std::env::args().skip(1);
    let modelo = args.next().ok_or("faltou o modelo")?;
    let audio_path = args.next().ok_or("faltou o áudio")?;
    let destino = args.next().ok_or("faltou a saída .bin")?;
    let offset_s: f32 = args.next().and_then(|v| v.parse().ok()).unwrap_or(0.0);

    const N: usize = 343_980;
    let (_, estereo) = mir_engine::decode::abrir_estereo(std::path::Path::new(&audio_path))?;
    let estereo = estereo.ok_or("o áudio não é estéreo")?;
    let n = estereo.len() / 2;
    let inicio = (offset_s * 44_100.0) as usize;
    let fim = (inicio + N).min(n);
    let mut chunk = vec![0.0f32; N * 2];
    for i in 0..(fim - inicio) {
        chunk[i * 2] = estereo[(inicio + i) * 2];
        chunk[i * 2 + 1] = estereo[(inicio + i) * 2 + 1];
    }
    eprintln!(
        "entrada: {fim}−{inicio} = {} amostras (de {n})",
        fim - inicio
    );

    // Despeja a **entrada** também: sem isso, a diferença entre a execução do
    // app e a de referência fica sem culpado (2026-12-08).
    {
        let mut entrada = std::fs::File::create(format!("{destino}.in.bin"))?;
        for v in chunk.iter() {
            entrada.write_all(&v.to_le_bytes())?;
        }
    }

    let env = ort::init().build()?;
    let mut sess = ort::session::Session::builder(&env)?
        .with_intra_threads(2)?
        .with_auto_device(ort::session::builder::AutoDevicePolicy::PreferCPU)?
        .with_execution_providers([ort::ep::CPU::default().with_arena_allocator(false).build()])?
        .with_memory_pattern(false)?
        .commit_from_file(&modelo)?;

    let entrada =
        ort::value::TensorRef::from_array_view((vec![1i64, 2, N as i64], chunk.as_slice()))?;
    let saida = sess.run(ort::inputs!["mix" => entrada])?;
    let (dims, dados) = saida["stems"].try_extract_tensor::<f32>()?;
    eprintln!("forma da saída: {dims:?} · {} amostras", dados.len());
    let mut arquivo = std::fs::File::create(&destino)?;
    for v in dados.iter() {
        arquivo.write_all(&v.to_le_bytes())?;
    }
    eprintln!("escrito {destino}");
    Ok(())
}
