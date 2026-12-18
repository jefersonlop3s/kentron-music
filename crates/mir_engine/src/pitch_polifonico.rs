//! Transcrição polifônica de notas por modelo ONNX — Basic Pitch (spike).
//!
//! O corte B/C de notação cobre **cifra com grade + linha do baixo monofônica**;
//! uma redução de piano (ou a partitura do *Take Five* real, piano solo) exige
//! transcrever várias notas simultâneas. Este módulo implementa o **spike
//! medido** com o modelo oficial da Spotify, `nmp.onnx` do repositório
//! `spotify/basic-pitch` (ICASSP 2022, Apache-2.0, 230.444 bytes).
//!
//! **Não altera `analisar`, `notacao::transcrever` nem a ponte FFI.** É um
//! instrumento declarado na ADR-0041 (aceita pelo dono em 2026-12-16) e no
//! `models/MANIFEST.toml`; a adoção no produto depende de medir contra
//! gabarito próprio e do gate de abstenção/confiança. Desde 2026-12-16 é
//! consumido pelo caminho diagnóstico [`crate::notacao::transcrever_polifonico`]
//! (`--musicxml-polifonico`), que junta esta transcrição à grade contínua.
//!
//! Pipeline (espelha `basic_pitch.inference` + `note_creation`):
//! 1. reamostra o mono do motor para 22.050 Hz;
//! 2. corta janelas de 43.844 amostras (2 s − 256), com sobreposição de 30
//!    quadros (7.680 amostras), e roda o grafo via `ort` em CPU;
//! 3. do modelo saem ativações `note` (`StatefulPartitionedCall:1`) e `onset`
//!    (`:2`) por quadro (86 quadros/s) e por semitom MIDI 21..=108 (88 bins);
//! 4. o decodificador em Rust (porta de `note_creation`) infere ataques por
//!    diferença de quadros, recorta notas, aplica a "melodia trick" e devolve
//!    eventos `(início_s, fim_s, midi, amplitude)`; por padrão usa o **perfil
//!    medido** ([`Limiares::medido`]: ataque 0,7, sem `melodia_trick`), e
//!    [`Limiares::oficial`] reproduz os defaults do Basic Pitch.
//!
//! **Nomes de saída:** o grafo ONNX exportado não preserva os nomes `note`/
//! `onset`/`contour`; conferido no grafo, `conv2d_3` (produz
//! `StatefulPartitionedCall:1`) é a cabeça `note` (entra no `concat` do onset)
//! e `conv2d_5` (`:2`) é a cabeça `onset`. O `:0` (264 colunas) é o contorno,
//! ignorado por enquanto (pitch bend fora do escopo).

use std::path::{Path, PathBuf};

#[cfg(not(target_arch = "wasm32"))]
use ort::session::Session;
#[cfg(not(target_arch = "wasm32"))]
use ort::value::TensorRef;
use serde::Serialize;

#[cfg(not(target_arch = "wasm32"))]
use crate::resample::reamostrar;
use crate::wav::Audio;

/// Taxa de amostragem do modelo (Basic Pitch `AUDIO_SAMPLE_RATE`).
pub const TAXA_MODELO: u32 = 22_050;
/// Salto interno do CQT/quadros do modelo (`FFT_HOP`).
pub const FFT_HOP: usize = 256;
/// Quadros por segundo inteiros (`AUDIO_SAMPLE_RATE // FFT_HOP` = 86).
pub const QUADROS_POR_S: usize = 86;
/// Amostras por janela do modelo (`2 · 22050 − 256`).
pub const AMOSTRAS_JANELA: usize = TAXA_MODELO as usize * 2 - FFT_HOP;
/// Quadros por janela de saída (`ANNOT_N_FRAMES` = 86 × 2).
pub const QUADROS_POR_JANELA: usize = QUADROS_POR_S * 2;
/// Sobreposição entre janelas, em quadros (`n_overlapping_frames = 30`).
pub const QUADROS_SOBREPOSTOS: usize = 30;
/// Amostras de sobreposição (`30 × 256`).
pub const AMOSTRAS_SOBREPOSTAS: usize = QUADROS_SOBREPOSTOS * FFT_HOP;
/// Notas MIDI por quadro (piano, MIDI 21..=108).
pub const N_FREQS: usize = 88;
/// MIDI da nota mais grave da saída do modelo (`MIDI_OFFSET`).
pub const MIDI_OFFSET: u8 = 21;
/// Maior índice de frequência tratado no decodificador (`MAX_FREQ_IDX = 87`).
pub const MAX_FREQ_IDX: usize = N_FREQS - 1;

/// Limiar de ativação de ataque (default oficial `onset_threshold = 0.5`).
pub const LIMIAR_ATAQUE: f32 = 0.5;
/// Notas com ativação de ataque abaixo deste valor são contadas como baixa
/// confiança (e mantidas na partitura). Medido nos quatro gabaritos (LOO por
/// gabarito): o ataque tem AUC 0,825 e skill Brier +0,273; o limiar 0,75
/// melhora o F1 nas quatro peças, mas não é limiar universal de performance.
pub const ATAQUE_BAIXA_CONFIANCA: f32 = 0.8;
/// Limiar de ativação de quadro (default oficial `frame_threshold = 0.3`).
pub const LIMIAR_QUADRO: f32 = 0.3;
/// Comprimento mínimo de nota, em quadros (≈ 127,7 ms).
pub const QUADROS_MINIMOS_NOTA: usize = 11;
/// Tolerância de energia para encerrar uma nota, em quadros (`energy_tol = 11`).
pub const TOLERANCIA_ENERGIA: usize = 11;

/// URL da origem oficial (commit `dfb20ef5` de `spotify/basic-pitch`, arquivo
/// `nmp.onnx` da ICASSP 2022) — registrada no `models/MANIFEST.toml`.
pub const PESOS_URL: &str = "https://raw.githubusercontent.com/spotify/basic-pitch/dfb20ef559dff1792e11e022f3f0c7008c1dee6d/basic_pitch/saved_models/icassp_2022/nmp.onnx";
/// SHA-256 do arquivo `nmp.onnx` (230.444 bytes).
pub const PESOS_SHA256: &str = "2c3c1d144bfa61ad236e92e169c13535c880469a12a047d4e73451f2c059a0ec";
/// Tamanho exato do arquivo, em bytes.
pub const PESOS_BYTES: u64 = 230_444;

/// Uma nota transcrita: tempo em segundos, altura MIDI e amplitude (0–1).
///
/// Além da amplitude média (o escore histórico), carrega as features medidas
/// para a confiança por nota no gabarito próprio (`medir_polifonia
/// --confianca`): a ativação de **ataque** no início, o **pico** de ativação
/// de nota no trecho e a **taxa de preenchimento** (fração dos quadros acima
/// do limiar de quadro). Nenhuma delas é probabilidade calibrada.
#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct NotaPolifonica {
    pub inicio_s: f32,
    pub fim_s: f32,
    pub midi: u8,
    pub amplitude: f32,
    /// Ativação de ataque inferida no quadro de início (0–1).
    pub ataque: f32,
    /// Maior ativação de nota no trecho da nota (0–1).
    pub pico: f32,
    /// Fração dos quadros do trecho com ativação acima de `quadro` (0–1).
    pub preenchimento: f32,
}

/// Ativações cruas do modelo, alinhadas por quadro (`n_frames × 88`).
#[derive(Debug, Clone)]
pub struct Ativacoes {
    pub note: Vec<f32>,
    pub onset: Vec<f32>,
    pub quadros: usize,
}

/// Nome canônico do arquivo de pesos do Basic Pitch (`models/weights/basic_pitch`).
pub const PESOS_ARQUIVO: &str = "nmp.onnx";

/// Caminho relativo canônico do peso no repositório (baixado por
/// `scripts/baixar-peso-basic-pitch.sh`; fora do git como os demais pesos).
#[must_use]
pub fn caminho_padrao() -> PathBuf {
    Path::new("models")
        .join("weights")
        .join("basic_pitch")
        .join(PESOS_ARQUIVO)
}

#[cfg(not(target_arch = "wasm32"))]
fn abrir_sessao(modelo: &Path) -> Result<Session, String> {
    if !modelo.is_file() {
        return Err(format!(
            "modelo Basic Pitch ausente em {} — baixe com scripts/baixar-peso-basic-pitch.sh",
            modelo.display()
        ));
    }
    let construtor = ort::init();
    let ambiente = construtor.build().map_err(|e| e.to_string())?;
    Session::builder(&ambiente)
        .map_err(|e| e.to_string())?
        .with_intra_threads(2)
        .map_err(|e| e.to_string())?
        .with_auto_device(ort::session::builder::AutoDevicePolicy::PreferCPU)
        .map_err(|e| e.to_string())?
        .with_execution_providers([ort::ep::CPU::default().with_arena_allocator(false).build()])
        .map_err(|e| e.to_string())?
        .with_memory_pattern(false)
        .map_err(|e| e.to_string())?
        .commit_from_file(modelo)
        .map_err(|e| format!("carregar {}: {e}", modelo.display()))
}

/// Roda o modelo e devolve as ativações `note`/`onset` já sem as bordas de
/// sobreposição e cortadas à duração original do áudio.
///
/// # Errors
///
/// Falha alto quando o modelo não existe/não carrega, quando a inferência
/// falha ou quando a saída não tem a forma esperada (`[1, 172, 88]`).
#[cfg(not(target_arch = "wasm32"))]
pub fn inferir(audio: &Audio, modelo: &Path) -> Result<Ativacoes, String> {
    if audio.amostras.is_empty() {
        return Err("áudio vazio".to_owned());
    }
    if audio.taxa == 0 {
        return Err("áudio sem taxa de amostragem".to_owned());
    }
    let mono = reamostrar(&audio.amostras, audio.taxa, TAXA_MODELO);
    if mono.is_empty() {
        return Err("reamostragem para 22050 Hz produziu zero amostras".to_owned());
    }
    let mut sessao = abrir_sessao(modelo)?;
    // Janela deslizante: padding de meia sobreposição no início (como o
    // `get_audio_input` oficial), janela de 43.844 amostras, passo de
    // `AMOSTRAS_JANELA − AMOSTRAS_SOBREPOSTAS` = 36.164 amostras.
    let passo = AMOSTRAS_JANELA - AMOSTRAS_SOBREPOSTAS;
    let mut entrada = vec![0.0f32; AMOSTRAS_SOBREPOSTAS / 2];
    entrada.extend_from_slice(&mono);
    let mut note: Vec<f32> = Vec::new();
    let mut onset: Vec<f32> = Vec::new();
    let mut janela = vec![0.0f32; AMOSTRAS_JANELA];
    let poda = QUADROS_SOBREPOSTOS / 2; // 15 quadros de cada lado
    let mut inicio = 0usize;
    while inicio < entrada.len() {
        janela.fill(0.0);
        let fim = (inicio + AMOSTRAS_JANELA).min(entrada.len());
        janela[..fim - inicio].copy_from_slice(&entrada[inicio..fim]);
        let tensor = TensorRef::from_array_view((
            vec![1i64, AMOSTRAS_JANELA as i64, 1i64],
            janela.as_slice(),
        ))
        .map_err(|e| e.to_string())?;
        let saida = sessao
            .run(ort::inputs!["serving_default_input_2:0" => tensor])
            .map_err(|e| format!("inferência Basic Pitch: {e}"))?;
        for (nome, destino) in [
            ("StatefulPartitionedCall:1", &mut note),
            ("StatefulPartitionedCall:2", &mut onset),
        ] {
            let (dims, dados) = saida[nome]
                .try_extract_tensor::<f32>()
                .map_err(|e| format!("saída {nome}: {e}"))?;
            if dims.len() != 3
                || dims[1] as usize != QUADROS_POR_JANELA
                || dims[2] as usize != N_FREQS
            {
                return Err(format!(
                    "saída {nome} com forma {:?}, esperada [1, {QUADROS_POR_JANELA}, {N_FREQS}]",
                    dims
                ));
            }
            let inicio_quadro = poda * N_FREQS;
            let fim_quadro = (QUADROS_POR_JANELA - poda) * N_FREQS;
            destino.extend_from_slice(&dados[inicio_quadro..fim_quadro]);
        }
        if fim >= entrada.len() {
            break;
        }
        inicio += passo;
    }
    // `unwrap_output`: corta aos quadros equivalentes à duração original.
    let quadros_validos =
        ((mono.len() as f64) * (QUADROS_POR_S as f64) / f64::from(TAXA_MODELO)).floor() as usize;
    let amostras_validas = quadros_validos * N_FREQS;
    note.truncate(note.len().min(amostras_validas));
    onset.truncate(onset.len().min(amostras_validas));
    let quadros = note.len() / N_FREQS;
    if quadros == 0 || onset.len() != note.len() {
        return Err("saída do modelo vazia ou desalinhada".to_owned());
    }
    Ok(Ativacoes {
        note,
        onset,
        quadros,
    })
}

/// No web não há ONNX Runtime: a transcrição polifônica por modelo abstém.
#[cfg(target_arch = "wasm32")]
pub fn inferir(_audio: &Audio, _modelo: &Path) -> Result<Ativacoes, String> {
    Err("transcrição polifônica indisponível no alvo web".to_owned())
}

/// Parâmetros do decodificador; os defaults são os oficiais do Basic Pitch.
#[derive(Debug, Clone, Copy)]
pub struct Limiares {
    /// Ativação mínima de ataque (`onset_threshold`).
    pub ataque: f32,
    /// Ativação mínima de quadro (`frame_threshold`).
    pub quadro: f32,
    /// Duração mínima da nota, em quadros.
    pub minimo_quadros: usize,
    /// Tolerância de energia abaixo do limiar, em quadros (`energy_tol`).
    pub tolerancia_energia: usize,
    /// Incluir a "melodia trick" (notas sustentadas sem ataque explícito).
    pub melodia_trick: bool,
}

impl Default for Limiares {
    /// Perfil **medido** no gabarito próprio (2026-12-16): ataque 0,7, quadro
    /// 0,3, sem a `melodia_trick`. Melhorou precisão e F1 em quatro gabaritos
    /// controlados com amostras reais de piano (F1 médio oficial 0,72 →
    /// medido 0,83; ver [`Limiares::medido`]) sem baixar a revocação abaixo de
    /// 0,84. [`Limiares::oficial`] reproduz os defaults do Basic Pitch.
    fn default() -> Self {
        Self::medido()
    }
}

impl Limiares {
    /// Defaults oficiais do Basic Pitch (`onset 0,5`, `frame 0,3`, mínimo 11
    /// quadros, `energy_tol 11`, com `melodia_trick`).
    #[must_use]
    pub fn oficial() -> Self {
        Self {
            ataque: LIMIAR_ATAQUE,
            quadro: LIMIAR_QUADRO,
            minimo_quadros: QUADROS_MINIMOS_NOTA,
            tolerancia_energia: TOLERANCIA_ENERGIA,
            melodia_trick: true,
        }
    }

    /// Perfil medido no gabarito próprio (2026-12-16, ataque refinado para
    /// 0,75 em 2026-12-17): ataque **0,75**, quadro **0,3**, **sem**
    /// `melodia_trick` (mantém mínimo 11 quadros e `energy_tol 11`). Nos
    /// quatro gabaritos controlados de piano (amostras reais do SampleTank,
    /// partituras conhecidas de 5/4 e 4/4):
    ///
    /// | gabarito | F1 oficial | F1 medido (0,75) | precisão → |
    /// |---|---|---|---|
    /// | A (28 notas, 5/4) | 0,750 | **0,900** | 0,614 → 0,844 |
    /// | B (40 notas, 4/4) | 0,667 | **0,874** | 0,506 → 0,809 |
    /// | C (20 notas isoladas) | 0,826 | **0,837** | 0,731 → 0,783 |
    /// | D (51 notas, 5/4 com ruído) | 0,647 | **0,843** | 0,518 → 0,843 |
    ///
    /// O ganho é sobretudo podar ataques fracos/oitavas falsas (precisão);
    /// a revocação fica em 0,84–0,96 contra 0,86–0,98 do oficial. O ataque
    /// 0,75 foi escolhido por melhorar as quatro peças na mesma direção,
    /// mas o limiar ainda é medido só nesse gabarito de amostras: não é
    /// limiar universal de performance/mix.
    #[must_use]
    pub fn medido() -> Self {
        Self {
            ataque: 0.75,
            quadro: LIMIAR_QUADRO,
            minimo_quadros: QUADROS_MINIMOS_NOTA,
            tolerancia_energia: TOLERANCIA_ENERGIA,
            melodia_trick: false,
        }
    }
}

/// Decodifica ativações em notas, porta fiel de `output_to_notes_polyphonic`.
///
/// Entrada `note` e `onset` com `quadros × 88`. Usa [`Limiares::medido`] (ver
/// [`Limiares`]) e devolve os eventos ordenados por (quadro de início, MIDI).
/// Função pura: não depende do modelo nem de áudio.
#[must_use]
pub fn decodificar(ativacoes: &Ativacoes) -> Vec<NotaPolifonica> {
    decodificar_com(ativacoes, &Limiares::default())
}

/// Como [`decodificar`], com limiares explícitos (medição de gabarito).
#[must_use]
pub fn decodificar_com(ativacoes: &Ativacoes, limiares: &Limiares) -> Vec<NotaPolifonica> {
    let n = ativacoes.quadros;
    if n == 0 || ativacoes.note.len() != n * N_FREQS || ativacoes.onset.len() != n * N_FREQS {
        return Vec::new();
    }
    let onsets = get_infered_onsets(&ativacoes.onset, &ativacoes.note, n);
    // Picos locais (interior estrito; as bordas não têm máximo, como o
    // `argrelmax` com `mode='clip'`): guardados em ordem (tempo, freq) e
    // consumidos em ordem reversa, como no original.
    let mut picos: Vec<(usize, usize)> = Vec::new();
    for t in 1..n.saturating_sub(1) {
        let base = t * N_FREQS;
        for f in 0..N_FREQS {
            let v = onsets[base + f];
            if v >= limiares.ataque
                && v > onsets[base - N_FREQS + f]
                && v > onsets[base + N_FREQS + f]
            {
                picos.push((t, f));
            }
        }
    }
    let mut restante = ativacoes.note.clone();
    struct Evento {
        inicio: usize,
        fim: usize,
        midi: u8,
        amplitude: f32,
        ataque: f32,
        pico: f32,
        preenchimento: f32,
    }
    let features_da_nota = |inicio: usize, fim: usize, freq: usize| -> (f32, f32, f32) {
        let ataque = onsets[inicio * N_FREQS + freq];
        let mut pico = 0.0f32;
        let mut acima = 0usize;
        for t in inicio..fim {
            let v = ativacoes.note[t * N_FREQS + freq];
            if v > pico {
                pico = v;
            }
            if v >= limiares.quadro {
                acima += 1;
            }
        }
        let preenchimento = if fim > inicio {
            acima as f32 / (fim - inicio) as f32
        } else {
            0.0
        };
        (ataque, pico, preenchimento)
    };
    let mut eventos: Vec<Evento> = Vec::new();
    for &(inicio, freq) in picos.iter().rev() {
        if inicio >= n - 1 {
            continue;
        }
        let mut i = inicio + 1;
        let mut k = 0usize;
        while i < n - 1 && k < limiares.tolerancia_energia {
            if restante[i * N_FREQS + freq] < limiares.quadro {
                k += 1;
            } else {
                k = 0;
            }
            i += 1;
        }
        i -= k;
        if i - inicio <= limiares.minimo_quadros {
            continue;
        }
        for t in inicio..i {
            let base = t * N_FREQS;
            restante[base + freq] = 0.0;
            if freq < MAX_FREQ_IDX {
                restante[base + freq + 1] = 0.0;
            }
            if freq > 0 {
                restante[base + freq - 1] = 0.0;
            }
        }
        let amplitude = ativacoes.note[inicio * N_FREQS + freq..i * N_FREQS + freq]
            .iter()
            .step_by(N_FREQS)
            .sum::<f32>()
            / (i - inicio) as f32;
        let (ataque, pico, preenchimento) = features_da_nota(inicio, i, freq);
        eventos.push(Evento {
            inicio,
            fim: i,
            midi: freq as u8 + MIDI_OFFSET,
            amplitude,
            ataque,
            pico,
            preenchimento,
        });
    }
    // "Melodia trick": encontra notas sustentadas que sobraram sem ataque
    // explícito. O máximo global é mantido por coluna (frequência) para não
    // varrer os 3 milhões de valores a cada nota; a cada nota zerada,
    // recalculamos só as 3 colunas tocadas.
    let mut coluna_max = vec![0.0f32; N_FREQS];
    let mut coluna_quadro = vec![0usize; N_FREQS];
    let mut melhor_restante = 0.0f32;
    for freq in 0..N_FREQS {
        let (v, t) = max_da_coluna(&restante, n, freq);
        coluna_max[freq] = v;
        coluna_quadro[freq] = t;
        if v > melhor_restante {
            melhor_restante = v;
        }
    }
    if limiares.melodia_trick {
        while melhor_restante > limiares.quadro {
            let mut freq = 0usize;
            let mut val = coluna_max[0];
            for (f, &v) in coluna_max.iter().enumerate().skip(1) {
                if v > val {
                    val = v;
                    freq = f;
                }
            }
            if val <= limiares.quadro {
                break;
            }
            let i_mid = coluna_quadro[freq];
            restante[i_mid * N_FREQS + freq] = 0.0;
            // Passada para frente (zera a cauda da nota).
            let mut i = i_mid + 1;
            let mut k = 0usize;
            while i < n - 1 && k < limiares.tolerancia_energia {
                let base = i * N_FREQS;
                if restante[base + freq] < limiares.quadro {
                    k += 1;
                } else {
                    k = 0;
                }
                restante[base + freq] = 0.0;
                if freq < MAX_FREQ_IDX {
                    restante[base + freq + 1] = 0.0;
                }
                if freq > 0 {
                    restante[base + freq - 1] = 0.0;
                }
                i += 1;
            }
            let i_fim = i - 1 - k;
            // Passada para trás (zera o começo da nota).
            let mut i_tras = i_mid as isize - 1;
            let mut k_tras = 0usize;
            while i_tras > 0 && k_tras < limiares.tolerancia_energia {
                let base = i_tras as usize * N_FREQS;
                if restante[base + freq] < limiares.quadro {
                    k_tras += 1;
                } else {
                    k_tras = 0;
                }
                restante[base + freq] = 0.0;
                if freq < MAX_FREQ_IDX {
                    restante[base + freq + 1] = 0.0;
                }
                if freq > 0 {
                    restante[base + freq - 1] = 0.0;
                }
                i_tras -= 1;
            }
            let i_inicio = (i_tras + 1 + k_tras as isize).max(0) as usize;
            let fim = i_fim.min(n);
            if fim > i_inicio && fim - i_inicio > limiares.minimo_quadros {
                let amplitude = ativacoes.note[i_inicio * N_FREQS + freq..fim * N_FREQS + freq]
                    .iter()
                    .step_by(N_FREQS)
                    .sum::<f32>()
                    / (fim - i_inicio) as f32;
                let (ataque, pico, preenchimento) = features_da_nota(i_inicio, fim, freq);
                eventos.push(Evento {
                    inicio: i_inicio,
                    fim,
                    midi: freq as u8 + MIDI_OFFSET,
                    amplitude,
                    ataque,
                    pico,
                    preenchimento,
                });
            }
            // Atualiza as colunas tocadas e o máximo global restante.
            melhor_restante = 0.0;
            for f in freq.saturating_sub(1)..=(freq + 1).min(N_FREQS - 1) {
                let (v, t) = max_da_coluna(&restante, n, f);
                coluna_max[f] = v;
                coluna_quadro[f] = t;
            }
            for &v in &coluna_max {
                if v > melhor_restante {
                    melhor_restante = v;
                }
            }
        }
    }
    eventos.sort_by_key(|a| (a.inicio, a.midi));
    let tempos = tempos_dos_quadros(n);
    eventos
        .into_iter()
        .filter_map(|e| {
            let (t0, t1) = (*tempos.get(e.inicio)?, *tempos.get(e.fim)?);
            Some(NotaPolifonica {
                inicio_s: t0,
                fim_s: t1,
                midi: e.midi,
                amplitude: e.amplitude,
                ataque: e.ataque,
                pico: e.pico,
                preenchimento: e.preenchimento,
            })
        })
        .collect()
}

fn max_da_coluna(restante: &[f32], n: usize, freq: usize) -> (f32, usize) {
    let mut melhor = 0.0f32;
    let mut quadro = 0usize;
    for t in 0..n {
        let v = restante[t * N_FREQS + freq];
        if v > melhor {
            melhor = v;
            quadro = t;
        }
    }
    (melhor, quadro)
}

/// Ataques inferidos por diferença de quadros (`get_infered_onsets`).
fn get_infered_onsets(onsets: &[f32], frames: &[f32], n: usize) -> Vec<f32> {
    let mut frame_diff = vec![f32::MAX; n * N_FREQS];
    for diff in 1..=2usize {
        for t in 0..n {
            let base = t * N_FREQS;
            let base_prev = t.checked_sub(diff).map(|p| p * N_FREQS);
            for f in 0..N_FREQS {
                let atual = frames[base + f];
                let anterior = base_prev.map_or(0.0, |b| frames[b + f]);
                let d = atual - anterior;
                let idx = base + f;
                if d < frame_diff[idx] {
                    frame_diff[idx] = d;
                }
            }
        }
    }
    for v in &mut frame_diff {
        if *v < 0.0 {
            *v = 0.0;
        }
    }
    for t in 0..2.min(n) {
        for f in 0..N_FREQS {
            frame_diff[t * N_FREQS + f] = 0.0;
        }
    }
    let max_onset = onsets.iter().copied().fold(0.0f32, f32::max);
    let max_diff = frame_diff.iter().copied().fold(0.0f32, f32::max);
    let escala = if max_diff > f32::EPSILON {
        max_onset / max_diff
    } else {
        0.0
    };
    onsets
        .iter()
        .zip(&frame_diff)
        .map(|(&o, &d)| o.max(d * escala))
        .collect()
}

/// Converte o índice de quadro no instante em segundos
/// (`model_frames_to_time`, incluindo o offset entre janelas do modelo).
fn tempos_dos_quadros(n: usize) -> Vec<f32> {
    let offset_janela = (FFT_HOP as f64 / f64::from(TAXA_MODELO))
        * (QUADROS_POR_JANELA as f64 - (AMOSTRAS_JANELA as f64 / FFT_HOP as f64))
        + 0.0018;
    (0..n)
        .map(|i| {
            let original = i as f64 * FFT_HOP as f64 / f64::from(TAXA_MODELO);
            let janela = (i / QUADROS_POR_JANELA) as f64;
            (original - offset_janela * janela) as f32
        })
        .collect()
}

/// Transcreve o áudio em notas polifônicas (inferência + decodificação).
///
/// # Errors
///
/// Repassa o erro de [`inferir`] (modelo ausente, falha de inferência).
pub fn transcrever_polifonico(audio: &Audio, modelo: &Path) -> Result<Vec<NotaPolifonica>, String> {
    let ativacoes = inferir(audio, modelo)?;
    Ok(decodificar(&ativacoes))
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::collections::HashMap;

    fn ativacoes_de(quadros: usize) -> Ativacoes {
        Ativacoes {
            note: vec![0.0; quadros * N_FREQS],
            onset: vec![0.0; quadros * N_FREQS],
            quadros,
        }
    }

    #[test]
    fn silencio_nao_produz_notas() {
        let ativ = ativacoes_de(100);
        assert!(decodificar(&ativ).is_empty());
    }

    #[test]
    fn um_acorde_de_tres_notas_sai_como_tres_notas() {
        // Tríade de Dó maior (MIDI 60, 64, 67 → índices 39, 43, 46) por 40
        // quadros com ataque no quadro 10: três notas simultâneas.
        let mut ativ = ativacoes_de(80);
        for (f, midi) in [(39usize, 60u8), (43, 64), (46, 67)] {
            for t in 10..50 {
                ativ.note[t * N_FREQS + f] = 0.9;
            }
            ativ.onset[10 * N_FREQS + f] = 0.8;
            assert_eq!(f as u8 + MIDI_OFFSET, midi);
        }
        let notas = decodificar(&ativ);
        let alturas: Vec<u8> = notas.iter().map(|n| n.midi).collect();
        assert_eq!(alturas, vec![60, 64, 67], "notas: {notas:?}");
        for n in &notas {
            assert!((n.inicio_s - 10.0 * 256.0 / 22050.0).abs() < 0.02, "{n:?}");
            assert!(n.fim_s > n.inicio_s);
            assert!((n.amplitude - 0.9).abs() < 0.01, "{n:?}");
            assert!((n.ataque - 0.8).abs() < 0.01, "ataque: {n:?}");
            assert!((n.pico - 0.9).abs() < 0.01, "pico: {n:?}");
            assert!(n.preenchimento > 0.8 && n.preenchimento <= 1.0, "{n:?}");
        }
    }

    #[test]
    fn duas_notas_seguidas_na_mesma_altura_separam_no_ataque() {
        let mut ativ = ativacoes_de(120);
        let f = 39usize; // MIDI 60
        for t in 10..40 {
            ativ.note[t * N_FREQS + f] = 0.8;
        }
        ativ.onset[10 * N_FREQS + f] = 0.9;
        for t in 60..100 {
            ativ.note[t * N_FREQS + f] = 0.85;
        }
        ativ.onset[60 * N_FREQS + f] = 0.9;
        let notas = decodificar(&ativ);
        assert_eq!(notas.len(), 2, "{notas:?}");
        assert_eq!(notas[0].midi, 60);
        assert!(notas[0].fim_s < notas[1].inicio_s, "{notas:?}");
        assert!(notas[1].inicio_s > 0.6, "{notas:?}");
    }

    #[test]
    fn ativacao_curta_demais_e_descartada() {
        // 8 quadros < QUADROS_MINIMOS_NOTA (11): não é nota.
        let mut ativ = ativacoes_de(40);
        let f = 40usize;
        for t in 10..18 {
            ativ.note[t * N_FREQS + f] = 0.9;
        }
        ativ.onset[10 * N_FREQS + f] = 0.9;
        assert!(decodificar(&ativ).is_empty());
    }

    #[test]
    fn tempos_dos_quadros_crescem_e_respeitam_o_offset_de_janela() {
        let t = tempos_dos_quadros(400);
        assert!(t.windows(2).all(|w| w[1] > w[0]), "tempos não crescentes");
        // O primeiro quadro é o tempo 0; o quadro 172 (início da 2ª janela)
        // é corrigido pelo offset de janela (~0,0103 s).
        assert!(t[0].abs() < 1e-6);
        let esperado = 172.0 * 256.0 / 22050.0 - 0.010325;
        assert!(
            (t[172] - esperado).abs() < 0.001,
            "{} vs {esperado}",
            t[172]
        );
    }

    #[test]
    fn pesos_do_manifest_concordam_com_as_constantes() {
        let manifesto = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../models/MANIFEST.toml");
        let texto = std::fs::read_to_string(&manifesto)
            .unwrap_or_else(|erro| panic!("ler {}: {erro}", manifesto.display()));
        assert!(texto.contains(PESOS_SHA256), "MANIFEST sem o sha256");
        assert!(texto.contains(PESOS_URL), "MANIFEST sem a URL");
        assert!(
            texto.contains(&format!("bytes           = {PESOS_BYTES}")),
            "MANIFEST sem o `bytes`"
        );
    }

    #[test]
    fn perfil_medido_poda_ataque_fraco_que_o_oficial_aceita() {
        // Ataque em 0,6 (abaixo de 0,7): o oficial (0,5) decodifica, o medido
        // não. Os dois continuam decodificando um ataque forte (0,9).
        let mut ativ = ativacoes_de(80);
        let f = 39usize; // MIDI 60
        for t in 10..50 {
            ativ.note[t * N_FREQS + f] = 0.9;
        }
        ativ.onset[10 * N_FREQS + f] = 0.6;
        assert_eq!(decodificar_com(&ativ, &Limiares::oficial()).len(), 1);
        assert!(decodificar_com(&ativ, &Limiares::medido()).is_empty());
        ativ.onset[10 * N_FREQS + f] = 0.9;
        assert_eq!(decodificar_com(&ativ, &Limiares::medido()).len(), 1);
    }

    #[test]
    fn modelo_ausente_falha_alto() {
        let audio = Audio {
            metadados: HashMap::new(),
            amostras: vec![0.0; 1000],
            taxa: TAXA_MODELO,
            canais: 1,
        };
        let erro = transcrever_polifonico(&audio, Path::new("/nao/existe/nmp.onnx"))
            .expect_err("modelo ausente deve falhar");
        assert!(erro.contains("ausente"), "{erro}");
    }

    #[test]
    fn modelo_basic_pitch_transcreve_triade_sintetica() {
        let modelo =
            Path::new(env!("CARGO_MANIFEST_DIR")).join("../../models/weights/basic_pitch/nmp.onnx");
        if !modelo.is_file() {
            eprintln!(
                "peso Basic Pitch ausente em {} — baixe com scripts/baixar-peso-basic-pitch.sh",
                modelo.display()
            );
            return;
        }
        // Tríade de Dó maior (C4-E4-G4) por 2 s a 44.100 Hz; o modelo espera
        // 22.050 Hz e o motor reamostra.
        let taxa = 44_100u32;
        let dur = 2.0f32;
        let n = (taxa as f32 * dur) as usize;
        let mut amostras = vec![0.0f32; n];
        for (i, amostra) in amostras.iter_mut().enumerate() {
            let t = i as f32 / taxa as f32;
            let env = if t < 0.02 {
                t / 0.02
            } else {
                (-0.4 * (t - 0.02)).exp()
            };
            *amostra = env
                * 0.2
                * ((2.0 * std::f32::consts::PI * 261.63 * t).sin()
                    + (2.0 * std::f32::consts::PI * 329.63 * t).sin()
                    + (2.0 * std::f32::consts::PI * 392.00 * t).sin());
        }
        let audio = Audio {
            metadados: HashMap::new(),
            amostras,
            taxa,
            canais: 1,
        };
        // O perfil medido (ataque 0,7) rejeita a senoide pura (ataque previsto
        // < 0,7 neste sintético); o teste exercita o modelo/mapeamento com o
        // perfil oficial, e o medido é conferido à parte nos bancos de amostras
        // reais.
        let ativacoes = inferir(&audio, &modelo).expect("inferir");
        let notas = decodificar_com(&ativacoes, &Limiares::oficial());
        let alturas: Vec<u8> = notas.iter().map(|n| n.midi).collect();
        for esperado in [60u8, 64, 67] {
            assert!(
                alturas.contains(&esperado),
                "faltou MIDI {esperado} em {alturas:?}"
            );
        }
    }
}
