//! Mede o **custo de memória de um modelo de separação** — a ferramenta do spike
//! de variante (ADR-0027 / GAP de memória, 2026-12-01).
//!
//! Não separa música: carrega o modelo com a **mesma configuração da produção**
//! (`ep::CPU` sem arena, sem memory pattern, 2 threads), roda N segmentos de
//! 7,8 s e deixa o processo vivo por alguns segundos. O RSS é amostrado **de
//! fora** (`ps`), que é o que o sistema operacional do aparelho enxerga.
//!
//! Uso:
//! ```text
//! cargo run --release --example memoria_modelo -- <modelo.onnx> [segmentos]
//! ```
//!
//! Imprime os nomes/formas de entrada e saída — o que também confirma quantos
//! stems o modelo devolve (4 ou 6), que é o que o fallback precisa saber.

use std::time::Instant;

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let mut args = std::env::args().skip(1);
    let modelo = args.next().ok_or("faltou o caminho do modelo")?;
    let segmentos: usize = args.next().and_then(|v| v.parse().ok()).unwrap_or(3);

    eprintln!("modelo: {modelo}");
    let env = ort::init().build()?;
    let t0 = Instant::now();
    let mut sess = ort::session::Session::builder(&env)?
        .with_intra_threads(2)?
        .with_auto_device(ort::session::builder::AutoDevicePolicy::PreferCPU)?
        .with_execution_providers([ort::ep::CPU::default().with_arena_allocator(false).build()])?
        .with_memory_pattern(false)?
        .commit_from_file(&modelo)?;
    eprintln!("sessão carregada em {:.1}s", t0.elapsed().as_secs_f32());

    for (i, entrada) in sess.inputs().iter().enumerate() {
        eprintln!("entrada[{i}] {} {:?}", entrada.name(), entrada.dtype());
    }
    for (i, saida) in sess.outputs().iter().enumerate() {
        eprintln!("saída[{i}] {} {:?}", saida.name(), saida.dtype());
    }

    // 7,8 s a 44,1 kHz, estéreo — a janela do modelo.
    const N: usize = 343_980;
    let mut amostras = vec![0.0f32; N * 2];
    for (i, v) in amostras.iter_mut().enumerate() {
        // Ruído determinístico (não silêncio: silêncio pode encurtar caminhos).
        *v = ((i % 97) as f32 / 97.0 - 0.5) * 0.2;
    }
    for s in 0..segmentos {
        let t = Instant::now();
        let entrada =
            ort::value::TensorRef::from_array_view((vec![1i64, 2, N as i64], amostras.as_slice()))?;
        let saida = sess.run(ort::inputs![entrada])?;
        let nomes: Vec<String> = saida.keys().map(str::to_owned).collect();
        let forma = saida[nomes[0].as_str()].shape().to_vec();
        eprintln!(
            "segmento {s}: {:.1}s · saída {:?} {:?}",
            t.elapsed().as_secs_f32(),
            nomes,
            forma
        );
        drop(saida);
    }

    // Fica vivo para a amostragem externa pegar o pico depois do último run.
    std::thread::sleep(std::time::Duration::from_secs(3));
    Ok(())
}
