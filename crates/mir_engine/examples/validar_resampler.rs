//! Compara o reamostrador polifásico atual com a implementação de referência
//! em f64 sobre áudio real 48 kHz e mede o tempo da faixa inteira.
//!
//! Uso:
//!   cargo run --release -p mir_engine --example valida_resampler -- <audio> <prefixo> [segundos]

use std::time::Instant;

const MEIA_JANELA: isize = 64;

fn sinc(t: f64) -> f64 {
    if t.abs() < 1e-9 {
        1.0
    } else {
        let x = std::f64::consts::PI * t;
        x.sin() / x
    }
}

fn blackman(u: f64) -> f64 {
    if u.abs() > 1.0 {
        return 0.0;
    }
    let x = std::f64::consts::PI * u;
    0.42 + 0.5 * x.cos() + 0.08 * (2.0 * x).cos()
}

fn referencia(entrada: &[f32], taxa_in: u32, taxa_out: u32) -> Vec<f32> {
    let razao = f64::from(taxa_in) / f64::from(taxa_out);
    let n_saida = ((entrada.len() as f64) / razao).floor() as usize;
    let nyq_in = f64::from(taxa_in) / 2.0;
    let nyq_out = f64::from(taxa_out) / 2.0;
    let n_taps = (2 * MEIA_JANELA + 1) as f64;
    let transicao_hz = 5.5 / n_taps * f64::from(taxa_in);
    let corte = ((nyq_out - transicao_hz / 2.0) / nyq_in).clamp(0.0, 1.0);
    let mut saida = Vec::with_capacity(n_saida);
    for n in 0..n_saida {
        let centro = n as f64 * razao;
        let base = centro.floor() as isize;
        let mut acc = 0.0f64;
        let mut peso_total = 0.0f64;
        for k in (-MEIA_JANELA + 1)..=MEIA_JANELA {
            let idx = base + k;
            if idx < 0 || idx >= entrada.len() as isize {
                continue;
            }
            let dist = centro - idx as f64;
            let peso = corte * sinc(corte * dist) * blackman(dist / MEIA_JANELA as f64);
            acc += f64::from(entrada[idx as usize]) * peso;
            peso_total += peso;
        }
        saida.push(if peso_total.abs() > 1e-12 {
            (acc / peso_total) as f32
        } else {
            0.0
        });
    }
    saida
}

fn rms(x: &[f32]) -> f64 {
    (x.iter().map(|&v| f64::from(v) * f64::from(v)).sum::<f64>() / x.len().max(1) as f64).sqrt()
}

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let mut args = std::env::args().skip(1);
    let audio_path = args.next().ok_or("faltou o áudio")?;
    let prefixo = args.next().ok_or("faltou o prefixo")?;
    let segundos: f32 = args.next().and_then(|v| v.parse().ok()).unwrap_or(30.0);

    let (audio, estereo) = mir_engine::decode::abrir_estereo(std::path::Path::new(&audio_path))?;
    let canais: Vec<(&str, Vec<f32>)> = match estereo {
        Some(inter) => {
            let mut l = Vec::with_capacity(inter.len() / 2);
            let mut r = Vec::with_capacity(inter.len() / 2);
            for par in inter.chunks_exact(2) {
                l.push(par[0]);
                r.push(par[1]);
            }
            vec![("esquerdo", l), ("direito", r)]
        }
        None => vec![("mono", audio.amostras.clone())],
    };
    println!(
        "ARQUIVO taxa={} canais={} dur={:.2}s",
        audio.taxa,
        canais.len(),
        audio.amostras.len() as f64 / f64::from(audio.taxa)
    );

    let n_seg = ((f64::from(audio.taxa) * f64::from(segundos)) as usize).min(canais[0].1.len());
    for (nome, canal) in &canais {
        let seg = &canal[..n_seg];
        let t0 = Instant::now();
        let nova = mir_engine::resample::reamostrar(seg, audio.taxa, 44_100);
        let ms_nova = t0.elapsed().as_secs_f64() * 1000.0;
        let t1 = Instant::now();
        let velha = referencia(seg, audio.taxa, 44_100);
        let ms_velha = t1.elapsed().as_secs_f64() * 1000.0;
        assert_eq!(nova.len(), velha.len(), "{nome}: comprimentos diferentes");
        let mut max_abs = 0.0f32;
        let mut err2 = 0.0f64;
        let mut ref2 = 0.0f64;
        let mut new2 = 0.0f64;
        let mut dot = 0.0f64;
        for (n, v) in nova.iter().zip(&velha) {
            let d = (n - v).abs();
            if d > max_abs {
                max_abs = d;
            }
            let nf = f64::from(*n);
            let vf = f64::from(*v);
            err2 += f64::from(n - v).powi(2);
            ref2 += vf * vf;
            new2 += nf * nf;
            dot += nf * vf;
        }
        let rms_err = (err2 / nova.len().max(1) as f64).sqrt();
        let rms_ref = (ref2 / nova.len().max(1) as f64).sqrt();
        let rms_new = (new2 / nova.len().max(1) as f64).sqrt();
        let corr = dot / ((ref2 * new2).sqrt().max(1e-30));
        let snr = if err2 > 0.0 {
            10.0 * (ref2 / err2).log10()
        } else {
            f64::INFINITY
        };
        println!(
            "AB {nome} seg={:.1}s max_abs={:.3e} rms_ref={:.4} rms_new={:.4} rms_err={:.3e} snr_db={:.1} corr={:.9} nova_ms={:.1} ref_ms={:.1}",
            n_seg as f64 / f64::from(audio.taxa),
            max_abs,
            rms_ref,
            rms_new,
            rms_err,
            snr,
            corr,
            ms_nova,
            ms_velha
        );
        let base = format!("{prefixo}_{nome}");
        let mut bytes = Vec::with_capacity(nova.len() * 4);
        for v in &nova {
            bytes.extend_from_slice(&v.to_le_bytes());
        }
        std::fs::write(format!("{base}_nova.f32"), &bytes)?;
        bytes.clear();
        for v in &velha {
            bytes.extend_from_slice(&v.to_le_bytes());
        }
        std::fs::write(format!("{base}_velha.f32"), &bytes)?;

        // Faixa inteira no reamostrador novo (tempo de produção).
        let t2 = Instant::now();
        let inteira = mir_engine::resample::reamostrar(canal, audio.taxa, 44_100);
        let ms_int = t2.elapsed().as_secs_f64() * 1000.0;
        println!(
            "FAIXA {nome} entrada={} saida={} ms={:.1} rms={:.4}",
            canal.len(),
            inteira.len(),
            ms_int,
            rms(&inteira)
        );
    }
    Ok(())
}
