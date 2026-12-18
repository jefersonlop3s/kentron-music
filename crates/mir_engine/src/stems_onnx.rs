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

#[cfg(not(target_arch = "wasm32"))]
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

#[cfg(not(target_arch = "wasm32"))]
fn preparar_audio(audio: &Audio, estereo: Option<&[f32]>) -> Result<Vec<Vec<f32>>, String> {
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
    // O separador foi treinado em **estéreo**; se o decode preservou os canais,
    // eles vão na entrada (mesma forma, sem custo de memória/CPU).
    if let Some(e) = estereo {
        let n = amostras.len();
        if e.len() >= n * 2 {
            let l: Vec<f32> = e.iter().step_by(2).take(n).copied().collect();
            let r: Vec<f32> = e.iter().skip(1).step_by(2).take(n).copied().collect();
            return Ok(vec![l, r]);
        }
    }
    Ok(vec![amostras.clone(), amostras])
}

/// Monta a entrada do modelo para um segmento: **(canais, amostras), planar**.
///
/// O modelo declara `mix` como `[1, 2, N]` — a memória é canal 0 inteiro e
/// depois canal 1 inteiro. O buffer do *overlap-add* é intercalado por amostra,
/// e a versão anterior montava a entrada no mesmo intercalado: o canal 0 levava
/// `L,R,L,R,…` da primeira metade e o canal 1 a metade seguinte. Medido em
/// 2026-12-08: com a entrada errada, a saída dava **correlação 0** com a
/// referência do StemSplit; alimentando o mesmo buffer em `numpy`, a saída do
/// app batia 1,0000 com a do `numpy` — o modelo e a saída estavam certos, só a
/// entrada não.
#[cfg(not(target_arch = "wasm32"))]
fn montar_chunk(canais: &[Vec<f32>], start: usize, clen: usize) -> Vec<f32> {
    let mut chunk = vec![0.0f32; N_AMOSTRAS * N_CANAIS];
    for i in 0..clen {
        chunk[i] = canais[0][start + i];
        chunk[N_AMOSTRAS + i] = canais[1].get(start + i).copied().unwrap_or(0.0);
    }
    chunk
}

/// O ambiente do `ort` — **um por processo**.
///
/// A biblioteca proíbe criar dois (`only one environment is allowed per
/// process`); o código criava um a cada separação, então a **segunda** falhava
/// (medido no uso real de 2026-12-02). O ambiente é criado uma vez e reusado
/// pelas sessões.
#[cfg(not(target_arch = "wasm32"))]
fn ambiente_do_ort() -> Result<&'static ort::environment::Environment, String> {
    static AMBIENTE: std::sync::OnceLock<Option<ort::environment::Environment>> =
        std::sync::OnceLock::new();
    AMBIENTE
        .get_or_init(|| ort::init().build().ok())
        .as_ref()
        .ok_or_else(|| "não foi possível inicializar o runtime do ONNX".to_owned())
}

/// Separa o áudio em stems e **escreve cada um em disco**, com memória
/// limitada pela janela do modelo (E-005, medido em 2026-12-01).
///
/// A versão anterior acumulava os **seis stems inteiros** em memória e ainda
/// clonava cada um ao montar o resultado: ~2 MB por segundo de áudio, o que
/// somava ~0,7 GB numa faixa de 3 min — a maior parcela depois do modelo. Aqui
/// o *overlap-add* usa um buffer por stem do tamanho da **janela** (7,8 s) e
/// esvazia o trecho que não recebe mais contribuição a cada segmento, então a
/// memória não cresce com a duração da música.
///
/// Devolve os nomes dos stems escritos, na ordem de [`STEMS`].
///
/// # Errors
///
/// Falha ao carregar o modelo, ao executar a inferência ou ao gravar os stems.
pub fn separar_para_diretorio(
    audio: &Audio,
    model_path: &Path,
    diretorio: &Path,
) -> Result<Vec<String>, String> {
    separar_para_diretorio_estereo(audio, None, model_path, diretorio)
}

/// Como [`separar_para_diretorio`], com os **canais intercalados** opcionais
/// (o `decode::abrir_estereo`) — é o caminho do app.
#[cfg(not(target_arch = "wasm32"))]
pub fn separar_para_diretorio_estereo(
    audio: &Audio,
    estereo: Option<&[f32]>,
    model_path: &Path,
    diretorio: &Path,
) -> Result<Vec<String>, String> {
    let canais = preparar_audio(audio, estereo)?;
    let total = canais[0].len();
    if total == 0 {
        return Err("áudio vazio".to_owned());
    }

    // Carrega o modelo ONNX
    let env = ambiente_do_ort()?;
    use ort::session::{Session, builder::AutoDevicePolicy};
    // `PreferCPU` **não é só determinismo**: medido em 2026-12-01, sem ele o
    // `ort` tenta compilar o modelo no CoreML e o ONNX de 4 stems de
    // `StemSplitio/htdemucs-onnx` **não carrega** (`Espresso exception:
    // generic_general_slice`). Com ele, carrega.
    let mut sess = Session::builder(env)
        .map_err(|e| e.to_string())?
        .with_intra_threads(2)
        .map_err(|e| e.to_string())?
        .with_auto_device(AutoDevicePolicy::PreferCPU)
        .map_err(|e| e.to_string())?
        // Arena **desligado** e sem *memory pattern*: o arena cresce em
        // potências de dois e não devolve entre execuções — medido no host,
        // levava a RSS a ~3,8 GB até num clipe de 30 s.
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

    std::fs::create_dir_all(diretorio)
        .map_err(|erro| format!("erro ao criar {}: {erro}", diretorio.display()))?;
    let mut escritores = Vec::with_capacity(N_STEMS);
    for nome in STEMS {
        escritores.push(crate::wav::EscritorWav::novo(
            &diretorio.join(format!("{nome}.wav")),
            TAXA_MODELO,
            N_CANAIS as u16,
        )?);
    }

    // Um buffer por stem, do tamanho da janela — não do áudio inteiro.
    let n = N_AMOSTRAS * N_CANAIS;
    let mut buffers = vec![vec![0.0f32; n]; N_STEMS];
    let mut pesos = vec![0.0f32; n];
    let mut escritos = 0usize;

    for chunk_idx in 0..n_chunks {
        let start = chunk_idx * stride;
        let end = (start + N_AMOSTRAS).min(total);
        let clen = end - start;
        let ultimo = chunk_idx + 1 == n_chunks;

        let chunk = montar_chunk(&canais, start, clen);

        use ort::value::TensorRef;
        let entrada = TensorRef::from_array_view((
            vec![1i64, N_CANAIS as i64, N_AMOSTRAS as i64],
            chunk.as_slice(),
        ))
        .map_err(|e| e.to_string())?;

        let saida = sess
            .run(ort::inputs!["mix" => entrada])
            .map_err(|e| e.to_string())?;

        let (dims, dados) = saida["stems"]
            .try_extract_tensor::<f32>()
            .map_err(|e| e.to_string())?;

        let n_s = dims[1].min(N_STEMS as i64) as usize;
        let n_c = dims[2].min(N_CANAIS as i64) as usize;
        for (s, buffer) in buffers.iter_mut().take(n_s).enumerate() {
            for c in 0..n_c {
                let off = (s * dims[2] as usize + c) * N_AMOSTRAS;
                for i in 0..clen {
                    buffer[i * N_CANAIS + c] += dados[off + i] * janela[i];
                }
            }
        }
        for i in 0..clen {
            pesos[i * N_CANAIS] += janela[i];
            pesos[i * N_CANAIS + 1] += janela[i];
        }

        // O que não recebe mais contribuição vai para o disco: no último
        // segmento, tudo o que resta; antes dele, exatamente um `stride`.
        let n_flush = if ultimo { total - escritos } else { stride };
        let deslocamento = n_flush * N_CANAIS;
        for (s, escritor) in escritores.iter_mut().enumerate() {
            let buffer = &buffers[s];
            let mut bloco = Vec::with_capacity(deslocamento);
            for i in 0..deslocamento {
                let valor = if pesos[i] > 1e-8 {
                    buffer[i] / pesos[i]
                } else {
                    0.0
                };
                bloco.push(valor);
            }
            escritor.escrever(&bloco)?;
        }
        for buffer in &mut buffers {
            buffer.copy_within(deslocamento.., 0);
            buffer[n - deslocamento..].fill(0.0);
        }
        pesos.copy_within(deslocamento.., 0);
        pesos[n - deslocamento..].fill(0.0);
        escritos += n_flush;
    }

    if escritos != total {
        return Err(format!(
            "separação inconsistente: {escritos} de {total} amostras escritas"
        ));
    }
    for escritor in escritores {
        escritor.finalizar()?;
    }
    Ok(STEMS.iter().map(|n| (*n).to_owned()).collect())
}

/// No web não há ONNX Runtime: a separação local abstém (o app já a desliga
/// por memória; aqui a fronteira devolve erro legível).
#[cfg(target_arch = "wasm32")]
pub fn separar_para_diretorio_estereo(
    _audio: &Audio,
    _estereo: Option<&[f32]>,
    _model_path: &Path,
    _diretorio: &Path,
) -> Result<Vec<String>, String> {
    Err("separação de stems por ONNX indisponível no alvo web".to_owned())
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
        let canais = preparar_audio(&audio, None).expect("preparar");
        assert_eq!(canais.len(), 2);
        assert_eq!(
            canais[0].len(),
            audio.amostras.len(),
            "entrada do modelo saiu pela metade"
        );
        assert_eq!(canais[0], canais[1]);
    }

    #[test]
    fn a_entrada_do_modelo_e_planar_por_canal() {
        // O modelo declara `mix` como (1,2,N): canal 0 inteiro, depois canal 1.
        // Com a entrada intercalada, cada canal recebe metade de L e metade de
        // R e a separação inteira sai trocada (medido em 2026-12-08).
        let l: Vec<f32> = (0..N_AMOSTRAS).map(|i| i as f32).collect();
        let r: Vec<f32> = (0..N_AMOSTRAS).map(|i| -(i as f32)).collect();
        let canais = vec![l.clone(), r.clone()];
        let chunk = montar_chunk(&canais, 0, N_AMOSTRAS);
        assert_eq!(chunk.len(), N_AMOSTRAS * N_CANAIS);
        assert_eq!(&chunk[..N_AMOSTRAS], l.as_slice(), "canal 0 deslocado");
        assert_eq!(&chunk[N_AMOSTRAS..], r.as_slice(), "canal 1 deslocado");

        // Segmento que começa no meio: os canais seguem contínuos e o canal 1
        // começa exatamente em `N_AMOSTRAS`, mesmo com segmento curto.
        let chunk = montar_chunk(&canais, 100, 10);
        assert_eq!(chunk[0], l[100]);
        assert_eq!(chunk[9], l[109]);
        assert_eq!(chunk[N_AMOSTRAS], r[100]);
        assert_eq!(chunk[N_AMOSTRAS + 9], r[109]);
        assert_eq!(
            chunk[10], 0.0,
            "canal 0 não pode transbordar para o canal 1"
        );
    }

    #[test]
    fn taxa_errada_falha() {
        assert!(
            separar_para_diretorio(
                &audio_sint(22_050, 1.0),
                std::path::Path::new("/tmp/x.onnx"),
                std::path::Path::new("/tmp/kentron-stems-teste")
            )
            .is_err()
        );
    }

    #[test]
    fn modelo_ausente_falha() {
        assert!(
            separar_para_diretorio(
                &audio_sint(44_100, 1.0),
                std::path::Path::new("/tmp/none.onnx"),
                std::path::Path::new("/tmp/kentron-stems-teste")
            )
            .is_err()
        );
    }
}
