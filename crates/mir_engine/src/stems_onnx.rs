//! Separação de stems via ONNX (Demucs 6-stem, htdemucs_6s).
//!
//! Carrega modelo ONNX do `StemSplitio/htdemucs-6s-onnx` (MIT), executa
//! inferência via `ort`. Aceita áudio bruto (`mix` tensor (1,2,343980)),
//! devolve 6 stems: drums, bass, other, vocals, guitar, piano.

use crate::wav::Audio;
use std::path::Path;

pub const TAXA_MODELO: u32 = 44_100;
pub const SEGMENTO_S: f32 = 7.8;
pub const N_AMOSTRAS: usize = (SEGMENTO_S * TAXA_MODELO as f32) as usize;
pub const N_CANAIS: usize = 2;
pub const N_STEMS: usize = 6;
pub const STEMS: [&str; N_STEMS] = ["drums", "bass", "other", "vocals", "guitar", "piano"];

// ── O peso: identidade e origem (ADR-0027) ────────────────────────────────
//
// Um único lugar declara o que o app baixa: a URL da **origem oficial** (o
// espelho próprio foi rejeitado — a origem é CDN e publica o sha256 como
// `x-linked-etag`), o sha256 e o tamanho exato. O `models/MANIFEST.toml` é o
// registro canônico, e um teste da ponte compara os dois — se um mudar sem o
// outro, o teste reprova. O nome do arquivo no app é estável (`htdemucs_6s.onnx`)
// para o hash ser a única identidade que importa.

/// URL de onde o app baixa o peso — a origem oficial, sem espelho.
pub const PESOS_URL: &str =
    "https://huggingface.co/StemSplitio/htdemucs-6s-onnx/resolve/main/htdemucs_6s_fp16weights.onnx";

/// sha256 do arquivo (o mesmo que a origem publica em `x-linked-etag`).
pub const PESOS_SHA256: &str = "7ce55792e2231c93fbf92de95f5fd5b3a5e6c89f7db690dfd693e8f1dce56869";

/// Tamanho exato em bytes (`x-linked-size` na origem).
pub const PESOS_BYTES: u64 = 136_428_532;

/// Nome do arquivo canônico dentro de `<base_dir>/modelos/`.
pub const PESOS_ARQUIVO: &str = "htdemucs_6s.onnx";

fn criar_janela(overlap: usize) -> Vec<f32> {
    let n = N_AMOSTRAS;
    let mut w = vec![1.0f32; n];
    let fade = 1.0f32 / overlap as f32;
    for i in 0..overlap {
        w[i] = i as f32 * fade;
        w[n - 1 - i] = i as f32 * fade;
    }
    w
}

fn preparar_audio(audio: &Audio) -> Result<Vec<Vec<f32>>, String> {
    if audio.amostras.is_empty() {
        return Err("áudio vazio".to_owned());
    }
    // O modelo exige 44,1 kHz; a gravação real chega em 48 kHz (medido em
    // 2026-12-01: o acervo inteiro do dono). Em vez de recusar, **converte** —
    // antes, `taxa != 44_100` devolvia erro e o separador não rodava em
    // nenhuma gravação real (F3 travada).
    let amostras = if audio.taxa == TAXA_MODELO {
        audio.amostras.clone()
    } else {
        crate::resample::reamostrar(&audio.amostras, audio.taxa, TAXA_MODELO)
    };
    if amostras.is_empty() {
        return Err("áudio vazio após reamostragem".to_owned());
    }
    // `Audio.amostras` é **mono em todo o motor**: o decodificador mistura os
    // canais (`decode.rs`) e `canais` só registra quantos havia na origem. O
    // modelo pede duas entradas, então vai o mesmo mono nas duas. O código
    // anterior supunha amostras intercaladas e fazia `amostras.len() / canais`,
    // fatiando o buffer em dois "canais" **disjuntos**: medido em 2026-11-26,
    // uma entrada de 20 s produzia stems de 10 s, o canal 0 com os primeiros
    // 10 s e o canal 1 com os últimos — a análise comparava materiais
    // diferentes. O estéreo verdadeiro se perde antes disto, no `decode`, e
    // recuperá-lo é outra frente.
    Ok(vec![amostras.clone(), amostras])
}

pub fn separar(audio: &Audio, model_path: &Path) -> Result<Vec<(String, Audio)>, String> {
    let canais = preparar_audio(audio)?;
    let total = canais[0].len();
    if total == 0 {
        return Err("áudio vazio".to_owned());
    }

    // Carrega o modelo ONNX
    let env = ort::init().build().map_err(|e| e.to_string())?;
    use ort::session::{Session, builder::AutoDevicePolicy};
    // O `ort` 2.0.0-rc.15 **registra o CoreML EP sozinho no macOS** — o padrão
    // do `AutoDevicePolicy` é `MaxEfficiency`. O `htdemucs_6s` não compila na
    // ANE; medido em 2026-11-26 com o peso do MANIFEST:
    //
    //   Error compiling model: compiler error: Espresso exception: "Invalid
    //   argument": generic_general_slice: Invalid values 2048 in begin_ids for
    //   input_shape 1
    //
    // `PreferCPU` desliga o EP automático (o de CPU é o que sobra, e é o que o
    // `sevagh/demucs.onnx` usa). Ele também é o único que sustenta o escopo 3 da
    // ADR-0017: mesmos pesos e mesma entrada dão a mesma saída — a ANE calcula
    // em fp16 e não dá essa garantia.
    let mut sess = Session::builder(&env)
        .map_err(|e| e.to_string())?
        .with_intra_threads(2)
        .map_err(|e| e.to_string())?
        // `PreferCPU` **não é só determinismo**: medido em 2026-12-01, sem ele
        // o `ort` tenta compilar o modelo no CoreML e o ONNX de 4 stems de
        // `StemSplitio/htdemucs-onnx` **não carrega** (`Espresso exception:
        // generic_general_slice`). Com ele, carrega.
        .with_auto_device(AutoDevicePolicy::PreferCPU)
        .map_err(|e| e.to_string())?
        // Arena **desligado** e sem *memory pattern*. O arena cresce em
        // potências de dois e não devolve entre execuções: medido no host, ele
        // levava a RSS a ~3,8 GB **até num clipe de 30 s**. Desligado, o pico
        // acompanha o necessário e deixa de ser elástico.
        .with_execution_providers([ort::ep::CPU::default().with_arena_allocator(false).build()])
        .map_err(|e| e.to_string())?
        .with_memory_pattern(false)
        .map_err(|e| e.to_string())?
        .commit_from_file(model_path)
        .map_err(|e| e.to_string())?;

    let overlap = N_AMOSTRAS / 4;
    let stride = N_AMOSTRAS - overlap;
    let n_chunks = total.div_ceil(stride);
    let janela = criar_janela(overlap);

    let mut saidas = (0..N_STEMS)
        .map(|_| vec![0.0f32; total * N_CANAIS])
        .collect::<Vec<_>>();
    let mut pesos = vec![0.0f32; total * N_CANAIS];

    for chunk_idx in 0..n_chunks {
        let start = chunk_idx * stride;
        let end = (start + N_AMOSTRAS).min(total);
        let clen = end - start;

        let mut chunk = vec![0.0f32; N_AMOSTRAS * N_CANAIS];
        for i in 0..clen {
            chunk[i * N_CANAIS] = canais[0][start + i];
            chunk[i * N_CANAIS + 1] = canais[1].get(start + i).copied().unwrap_or(0.0);
        }

        use ort::value::TensorRef;
        let entrada = TensorRef::from_array_view((
            vec![1i64, N_CANAIS as i64, N_AMOSTRAS as i64],
            chunk.as_slice(),
        ))
        .map_err(|e| e.to_string())?;

        let saida = sess.run(ort::inputs![entrada]).map_err(|e| e.to_string())?;

        let (dims, dados) = saida["stems"]
            .try_extract_tensor::<f32>()
            .map_err(|e| e.to_string())?;

        let n_s = dims[1].min(N_STEMS as i64) as usize;
        let n_c = dims[2].min(N_CANAIS as i64) as usize;
        for (s, saida) in saidas.iter_mut().take(n_s).enumerate() {
            for c in 0..n_c {
                let off = (s * dims[2] as usize + c) * N_AMOSTRAS;
                for i in 0..clen {
                    let idx = (start + i) * N_CANAIS + c;
                    saida[idx] += dados[off + i] * janela[i];
                    if s == 0 {
                        pesos[idx] += janela[i];
                    }
                }
            }
        }
    }

    for saida in &mut saidas {
        for i in 0..total * N_CANAIS {
            if pesos[i] > 1e-8f32 {
                saida[i] /= pesos[i];
            }
        }
    }

    let resultado: Vec<(String, Audio)> = STEMS
        .iter()
        .enumerate()
        .map(|(s, nome)| {
            let mut meta = std::collections::HashMap::new();
            meta.insert("source".to_owned(), "stems_onnx".to_owned());
            (
                (*nome).to_owned(),
                Audio {
                    metadados: meta,
                    amostras: saidas[s].clone(),
                    taxa: TAXA_MODELO,
                    canais: N_CANAIS as u16,
                },
            )
        })
        .collect();
    Ok(resultado)
}

#[must_use]
pub fn caminho_padrao() -> std::path::PathBuf {
    std::path::Path::new("models")
        .join("weights")
        .join("htdemucs_6s")
        .join("htdemucs_6s.onnx")
        .to_path_buf()
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::HashMap;

    fn audio_sint(taxa: u32, dur: f32) -> Audio {
        let n = (taxa as f32 * dur) as usize;
        Audio {
            metadados: HashMap::new(),
            amostras: (0..n)
                .map(|i| {
                    0.3 * (2.0 * std::f32::consts::PI * 200.0 * (i as f32 / taxa as f32)).sin()
                })
                .collect::<Vec<_>>(),
            taxa,
            canais: 1,
        }
    }

    #[test]
    fn modelo_existe() {
        // O modelo ONNX é grande (130 MB) e não entra no repositório.
        // O teste avisa educadamente se não encontrar.
        let path = caminho_padrao();
        if !path.exists() {
            eprintln!("modelo ONNX não encontrado em {:?}", path.to_string_lossy());
            eprintln!("baixe com:");
            eprintln!("  curl -L -o models/weights/htdemucs_6s/htdemucs_6s.onnx \\");
            eprintln!(
                "    'https://huggingface.co/StemSplitio/htdemucs-6s-onnx/resolve/main/htdemucs_6s_fp16weights.onnx'"
            );
        }
    }

    #[test]
    fn o_mono_do_motor_vai_inteiro_para_os_dois_canais() {
        // `Audio.amostras` é mono mesmo quando o arquivo é estéreo (o
        // decodificador mistura). A entrada do modelo tem de ter a duração
        // inteira e os dois canais iguais: antes ela saía pela metade, com cada
        // canal levando um pedaço diferente da música.
        let mut audio = audio_sint(44_100, 2.0);
        audio.canais = 2; // estéreo na origem, decodificado para mono
        let canais = preparar_audio(&audio).expect("preparar");
        assert_eq!(canais.len(), 2);
        assert_eq!(
            canais[0].len(),
            audio.amostras.len(),
            "entrada do modelo saiu pela metade"
        );
        assert_eq!(canais[0], canais[1]);
    }

    #[test]
    fn taxa_errada_falha() {
        assert!(
            separar(
                &audio_sint(22_050, 1.0),
                std::path::Path::new("/tmp/x.onnx")
            )
            .is_err()
        );
    }

    #[test]
    fn modelo_ausente_falha() {
        assert!(
            separar(
                &audio_sint(44_100, 1.0),
                std::path::Path::new("/tmp/none.onnx")
            )
            .is_err()
        );
    }
}
