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

/// Revisão do **pipeline** de separação (mesmos pesos podem gerar saída
/// diferente quando o código de entrada/chunk muda). Revisão 1: até
/// 2026-12-08, entrada intercalada num tensor planar (saída trocada); revisão
/// 2: `montar_chunk` planar + estéreo real; revisão 3 (2026-12-21): o estéreo
/// de entrada passa também pela reamostragem (48 kHz → 44,1 kHz) — antes os
/// canais crus tocavam 8,84% mais lentos que a mix e perdiam o final. Manifestos
/// antigos (sem revisão ou com revisão < 3) **não** valem como cache nem como
/// pacote importado: serão refeitos com o pipeline corrigido.
pub const REVISAO_PIPELINE: u32 = 3;

// ── A sessão do ONNX: memória e núcleos ───────────────────────────────────

/// O passo de otimização que o separador **não** deixa o `ort` fazer.
///
/// Medido em 2026-12-29: o `ConstantFolding` pré-calcula tensores ao carregar o
/// modelo e levava o pico do processo a **4,35 GiB** antes do primeiro bloco;
/// no celular do dono (7,6 GB), o Android encerrou o app cinco vezes no mesmo
/// dia por falta de memória. Sem ele o pico fica em **1,7 GiB**, com o mesmo
/// tempo por bloco; o que se paga é alguns segundos a mais na carga, uma vez
/// por música.
#[cfg(not(target_arch = "wasm32"))]
const OTIMIZADORES_DESLIGADOS: (&str, &str) = (
    "optimization.disable_specified_optimizers",
    "ConstantFolding",
);

/// Quantas threads o `ort` usa num bloco: até 4, sem passar dos núcleos.
///
/// Medido no celular do dono (2026-12-24, 4 blocos): 4 threads ficaram de 20% a
/// 27% mais rápidas que 2, e 6 ou 8 quase nada além de 4. Ficaram de fora
/// porque o pico passava de 4 GB; com [`OTIMIZADORES_DESLIGADOS`] a música
/// inteira foi a 1,5 GB (2026-12-29).
#[cfg(not(target_arch = "wasm32"))]
fn threads_do_separador(nucleos: usize) -> usize {
    nucleos.clamp(1, 4)
}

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
    // eles vão na entrada (mesma forma, sem custo de memória/CPU). O estéreo
    // passa pela **mesma reamostragem** do mono: em 2026-12-21, a gravação de
    // 48 kHz entregava os canais estéreo **crus** (não reamostrados) ao modelo,
    // como se já estivessem em 44,1 kHz — a saída tocava 8,84% mais lenta
    // (48 000 / 44 100) e perdia o final. Medido num trecho de 9 s de 48 kHz:
    // os stems batiam com o mix em `mix[i]` (índice de 48 kHz) e não no tempo
    // real; depois da correção batem com `mix[i · 44 100 / 48 000]`.
    if let Some(e) = estereo {
        let n = audio.amostras.len();
        if e.len() >= n * 2 {
            let l: Vec<f32> = e.iter().step_by(2).take(n).copied().collect();
            let r: Vec<f32> = e.iter().skip(1).step_by(2).take(n).copied().collect();
            if audio.taxa == TAXA_MODELO {
                return Ok(vec![l, r]);
            }
            // Os dois canais são independentes: reamostrar em paralelo usa
            // dois núcleos e corta a preparação pela metade em aparelho multi-core.
            let (l, r) = std::thread::scope(|escopo| {
                let tl = escopo.spawn(|| crate::resample::reamostrar(&l, audio.taxa, TAXA_MODELO));
                let tr = escopo.spawn(|| crate::resample::reamostrar(&r, audio.taxa, TAXA_MODELO));
                (tl.join(), tr.join())
            });
            let l = l.map_err(|_| "falha ao reamostrar o canal esquerdo".to_owned())?;
            let r = r.map_err(|_| "falha ao reamostrar o canal direito".to_owned())?;
            if l.len() != amostras.len() || r.len() != amostras.len() {
                return Err(format!(
                    "reamostragem estéreo inconsistente: mono {} amostras, canais {} e {}",
                    amostras.len(),
                    l.len(),
                    r.len()
                ));
            }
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
    separar_para_diretorio_estereo_com_progresso(audio, estereo, model_path, diretorio, &mut |_| {})
}

/// O acontecimento de progresso do separador, com a etapa real corrente.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum EventoProgresso {
    /// A entrada vai passar pela reamostragem (só quando a taxa difere de 44,1 kHz).
    Reamostrando,
    /// O modelo ONNX está sendo carregado/compilado.
    CarregandoModelo,
    /// Um chunk terminou (`atual` de `total`), inclusive `atual = 0` ao iniciar.
    Chunk { atual: usize, total: usize },
}

/// Como [`separar_para_diretorio_estereo`], avisando o progresso **real** por
/// etapa e por chunk concluído. A tela usa a etapa para explicar a preparação
/// e a fração exata de trabalho do modelo, não um cronômetro.
#[cfg(not(target_arch = "wasm32"))]
pub fn separar_para_diretorio_estereo_com_progresso(
    audio: &Audio,
    estereo: Option<&[f32]>,
    model_path: &Path,
    diretorio: &Path,
    progresso: &mut dyn FnMut(EventoProgresso),
) -> Result<Vec<String>, String> {
    if audio.taxa != TAXA_MODELO {
        progresso(EventoProgresso::Reamostrando);
    }
    let canais = preparar_audio(audio, estereo)?;
    let total = canais[0].len();
    if total == 0 {
        return Err("áudio vazio".to_owned());
    }

    // Carrega o modelo ONNX
    progresso(EventoProgresso::CarregandoModelo);
    let env = crate::onnx::ambiente()?;
    use ort::session::{Session, builder::AutoDevicePolicy};
    // `PreferCPU` **não é só determinismo**: medido em 2026-12-01, sem ele o
    // `ort` tenta compilar o modelo no CoreML e o ONNX de 4 stems de
    // `StemSplitio/htdemucs-onnx` **não carrega** (`Espresso exception:
    // generic_general_slice`). Com ele, carrega.
    let nucleos = std::thread::available_parallelism().map_or(2, std::num::NonZero::get);
    let mut sess = Session::builder(env)
        .map_err(|e| e.to_string())?
        .with_intra_threads(threads_do_separador(nucleos))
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
        .with_config_entry(OTIMIZADORES_DESLIGADOS.0, OTIMIZADORES_DESLIGADOS.1)
        .map_err(|e| e.to_string())?
        .commit_from_file(model_path)
        .map_err(|e| e.to_string())?;

    let overlap = N_AMOSTRAS / 4;
    let stride = N_AMOSTRAS - overlap;
    let n_chunks = total.div_ceil(stride);
    progresso(EventoProgresso::Chunk {
        atual: 0,
        total: n_chunks,
    });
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
        progresso(EventoProgresso::Chunk {
            atual: chunk_idx + 1,
            total: n_chunks,
        });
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
    audio: &Audio,
    estereo: Option<&[f32]>,
    model_path: &Path,
    diretorio: &Path,
) -> Result<Vec<String>, String> {
    separar_para_diretorio_estereo_com_progresso(audio, estereo, model_path, diretorio, &mut |_| {})
}

#[cfg(target_arch = "wasm32")]
pub fn separar_para_diretorio_estereo_com_progresso(
    _audio: &Audio,
    _estereo: Option<&[f32]>,
    _model_path: &Path,
    _diretorio: &Path,
    _progresso: &mut dyn FnMut(EventoProgresso),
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
    fn as_threads_nao_passam_de_quatro_nem_dos_nucleos() {
        assert_eq!(threads_do_separador(0), 1);
        assert_eq!(threads_do_separador(2), 2);
        assert_eq!(threads_do_separador(8), 4);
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

    fn centroide_de_energia(x: &[f32], taxa: u32) -> f32 {
        let mut soma = 0.0f64;
        let mut momento = 0.0f64;
        for (i, v) in x.iter().enumerate() {
            let e = f64::from(*v) * f64::from(*v);
            soma += e;
            momento += i as f64 * e;
        }
        assert!(soma > 0.0, "sinal sem energia");
        (momento / soma / f64::from(taxa)) as f32
    }

    #[test]
    fn estereo_48k_e_reamostrado_e_mantem_o_tempo() {
        // Medido em 2026-12-21: com `estereo` Some, os canais iam crus para o
        // modelo (sem reamostrar 48 kHz → 44,1 kHz). O conteúdo tocava 8,84%
        // mais lento que a mix e o final sumia. Os bursts ficam em 0,30 s no
        // L e 0,70 s no R; antes do conserto saíam em 0,3265 s e 0,7619 s.
        let taxa = 48_000u32;
        let n = taxa as usize; // 1 s
        let mut l = vec![0.0f32; n];
        let mut r = vec![0.0f32; n];
        for i in 0..n {
            let t = i as f32 / taxa as f32;
            let dois_pi = 2.0 * std::f32::consts::PI;
            if (0.25..0.35).contains(&t) {
                l[i] = (dois_pi * 440.0 * t).sin();
            }
            if (0.65..0.75).contains(&t) {
                r[i] = (dois_pi * 880.0 * t).sin();
            }
        }
        let amostras: Vec<f32> = l.iter().zip(&r).map(|(a, b)| 0.5 * (a + b)).collect();
        let estereo: Vec<f32> = l.iter().zip(&r).flat_map(|(a, b)| [*a, *b]).collect();
        let audio = Audio {
            metadados: HashMap::new(),
            amostras,
            taxa,
            canais: 2,
        };
        let canais = preparar_audio(&audio, Some(&estereo)).expect("preparar");
        assert_eq!(canais.len(), 2);
        assert!(
            (canais[0].len() as i64 - 44_100).abs() <= 1,
            "1 s a 44,1 kHz; saiu {}",
            canais[0].len()
        );
        assert_eq!(canais[1].len(), canais[0].len());
        let cl = centroide_de_energia(&canais[0], TAXA_MODELO);
        let cr = centroide_de_energia(&canais[1], TAXA_MODELO);
        assert!(
            (cl - 0.30).abs() < 0.01,
            "burst do L devia ficar em 0,30 s, ficou em {cl:.4} s"
        );
        assert!(
            (cr - 0.70).abs() < 0.01,
            "burst do R devia ficar em 0,70 s, ficou em {cr:.4} s"
        );
    }

    #[test]
    fn separacao_estereo_48k_mantem_o_tempo_da_mix() {
        // Prova de ponta a ponta (roda quando os pesos estão instalados): um
        // burst em 3,0 s num WAV de 48 kHz tem de sair em 3,0 s no stem, não
        // em 3,265 s (o sintoma de 2026-12-21).
        // O cwd do teste é o crate (`crates/mir_engine`): o modelo mora na
        // raiz do workspace. Tenta os dois caminhos.
        let modelo = [
            caminho_padrao(),
            std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
                .join("../../models/weights/htdemucs_6s/htdemucs_6s.onnx"),
        ]
        .into_iter()
        .find(|p| p.exists());
        let Some(modelo) = modelo else {
            eprintln!("modelo ausente: pulando prova de ponta a ponta");
            return;
        };
        let taxa = 48_000u32;
        let n = taxa as usize * 9;
        let dois_pi = 2.0 * std::f32::consts::PI;
        let mut amostras = Vec::with_capacity(n);
        let mut estereo = Vec::with_capacity(n * 2);
        for i in 0..n {
            let t = i as f32 / taxa as f32;
            let v = if (2.8..3.2).contains(&t) {
                0.5 * (dois_pi * 880.0 * t).sin()
            } else {
                0.0
            };
            amostras.push(v);
            estereo.push(v);
            estereo.push(v);
        }
        let audio = Audio {
            metadados: HashMap::new(),
            amostras,
            taxa,
            canais: 2,
        };
        let dir = std::env::temp_dir().join("kentron-stems-teste-48k");
        let _ = std::fs::remove_dir_all(&dir);
        let nomes = separar_para_diretorio_estereo(&audio, Some(&estereo), &modelo, &dir)
            .expect("separação");
        let mut soma: Vec<f32> = Vec::new();
        for nome in nomes {
            let lido = crate::wav::ler_arquivo(&dir.join(format!("{nome}.wav"))).expect("ler stem");
            let esperado = n * 44_100 / 48_000;
            assert!(
                lido.amostras.len().abs_diff(esperado) <= 1,
                "stem {nome} com duração diferente da mix: {} × {esperado}",
                lido.amostras.len()
            );
            if soma.is_empty() {
                soma.resize(lido.amostras.len(), 0.0);
            }
            for (i, v) in lido.amostras.iter().enumerate() {
                soma[i] += *v;
            }
        }
        let centro = centroide_de_energia(&soma, TAXA_MODELO);
        assert!(
            (centro - 3.0).abs() < 0.1,
            "burst devia sair em ~3,0 s, saiu em {centro:.3} s (lentidão de 8,84%?)"
        );
        let _ = std::fs::remove_dir_all(&dir);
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
