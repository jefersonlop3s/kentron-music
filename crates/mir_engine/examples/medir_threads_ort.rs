//! Mede o tempo de carga da sessão ORT e a inferência por chunk variando
//! `with_intra_threads` (diagnóstico de desempenho; não altera o separador).
//!
//! Uso:
//!   cargo run --release -p mir_engine --example medir_threads_ort -- <modelo> <wav_44k_estereo> <threads> [chunks]

use std::time::Instant;

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let mut args = std::env::args().skip(1);
    let modelo = args.next().ok_or("faltou o modelo")?;
    let wav = args.next().ok_or("faltou o wav")?;
    let threads: usize = args.next().and_then(|v| v.parse().ok()).unwrap_or(2);
    let n_chunks: usize = args.next().and_then(|v| v.parse().ok()).unwrap_or(4);

    let n_amostras = mir_engine::stems_onnx::N_AMOSTRAS;
    let taxa = mir_engine::stems_onnx::TAXA_MODELO;
    let (audio, estereo) = mir_engine::decode::abrir_estereo(std::path::Path::new(&wav))?;
    if audio.taxa != taxa {
        return Err(format!("taxa {} != {taxa}", audio.taxa).into());
    }
    let e = estereo.ok_or("o wav de teste precisa ser estéreo")?;
    let n_total = audio.amostras.len();
    let l: Vec<f32> = e.iter().step_by(2).take(n_total).copied().collect();
    let r: Vec<f32> = e.iter().skip(1).step_by(2).take(n_total).copied().collect();

    let env = ort::init().build()?;
    let t0 = Instant::now();
    let mut sess = ort::session::Session::builder(&env)?
        .with_intra_threads(threads)?
        .with_auto_device(ort::session::builder::AutoDevicePolicy::PreferCPU)?
        .with_execution_providers([ort::ep::CPU::default().with_arena_allocator(false).build()])?
        .with_memory_pattern(false)?
        .commit_from_file(&modelo)?;
    let sess_ms = t0.elapsed().as_secs_f64() * 1000.0;

    let overlap = n_amostras / 4;
    let stride = n_amostras - overlap;
    let mut tempos = Vec::new();
    for c in 0..n_chunks {
        let start = c * stride;
        let end = (start + n_amostras).min(n_total);
        let clen = end.saturating_sub(start);
        let mut chunk = vec![0.0f32; n_amostras * 2];
        chunk[..clen].copy_from_slice(&l[start..start + clen]);
        chunk[n_amostras..n_amostras + clen].copy_from_slice(&r[start..start + clen]);
        let t = Instant::now();
        let entrada = ort::value::TensorRef::from_array_view((
            vec![1i64, 2, n_amostras as i64],
            chunk.as_slice(),
        ))?;
        let saida = sess.run(ort::inputs!["mix" => entrada])?;
        let (_dims, _dados) = saida["stems"].try_extract_tensor::<f32>()?;
        tempos.push(t.elapsed().as_secs_f64() * 1000.0);
    }
    let (pss_kb, hwm_kb) = memoria_do_processo();
    println!(
        "THREADS={threads} load_ms={sess_ms:.1} chunks_ms={:?} soma_ms={:.1} pss_kb={pss_kb:?} hwm_kb={hwm_kb:?}",
        tempos
            .iter()
            .map(|v| (*v * 10.0).round() / 10.0)
            .collect::<Vec<_>>(),
        tempos.iter().sum::<f64>()
    );
    Ok(())
}

/// PSS e pico de RSS do processo (Linux/Android, via `/proc`): diagnóstico de
/// memória do benchmark no aparelho; no macOS devolve `None` sem falhar.
fn memoria_do_processo() -> (Option<u64>, Option<u64>) {
    let pss_kb = std::fs::read_to_string("/proc/self/smaps_rollup")
        .ok()
        .and_then(|texto| {
            texto.lines().find_map(|linha| {
                let resto = linha.strip_prefix("Pss:")?;
                resto.split_whitespace().next()?.parse().ok()
            })
        });
    let hwm_kb = std::fs::read_to_string("/proc/self/status")
        .ok()
        .and_then(|texto| {
            texto.lines().find_map(|linha| {
                let resto = linha.strip_prefix("VmHWM:")?;
                resto.split_whitespace().next()?.parse().ok()
            })
        });
    (pss_kb, hwm_kb)
}
