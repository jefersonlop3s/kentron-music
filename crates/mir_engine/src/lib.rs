//! Motor MIR: do áudio para o relatório musical (ADR-0011).
//!
//! Este incremento é **DSP puro** — nenhum modelo, nenhum peso, nada de rede no
//! momento da análise. A cadeia é: ler WAV → dinâmica (EBU R128) → espectro e
//! croma → acordes → onsets, andamento e estrutura → relatório.
//!
//! O que ele **não** faz, por decisão registrada: letra (ASR de canto) e
//! tablatura de solo (pitch tracking + casamento de corda). Cada um exige peso
//! declarado no `models/MANIFEST.toml` e incremento próprio.
//!
//! Acurácia é **candidata**, não verdade: em mixagem real o acorde detectado
//! pode errar, e o relatório carrega a confiança por trecho para o músico
//! confirmar.

pub mod aderencia;
pub mod afinacao;
pub mod ataque;
pub mod baixo;
pub mod batidas;
pub mod cadencia;
pub mod cauda;
pub mod chords;
pub mod ciclo;
pub mod cifra_harmonica;
pub mod click;
pub mod cohere;
pub mod compasso;
pub mod confronto;
pub mod decode;
pub mod dynamics;
pub mod ficha_direitos;
pub mod fichas;
pub mod fonte;
pub mod fusao;
pub mod hash;
pub mod identidade;
pub mod identidade_descritor;
pub mod invariantes;
pub mod letra_batida;
pub mod lyrics;
pub mod melody;
pub mod memoria;
pub mod mixdown;
pub mod motivo;
pub mod notacao;
pub mod onda;
pub mod onnx;
pub mod onset;
pub mod partitura_banda;
pub mod pecas;
pub mod percussao;
pub mod pitch_polifonico;
pub mod presenca;
pub mod report;
pub mod resample;
pub mod shapes;
pub mod sheet;
pub mod spectrum;
pub mod stems;
pub mod stems_onnx;
pub mod structure;
pub mod textura;
pub mod tonality;
pub mod uso;
pub mod wav;
pub mod whisper;

use std::path::Path;

use wav::Audio;

/// Perfil de repertório do motor (ADR-0042).
///
/// `Popular` é o padrão do produto (secular/gospel): usa `GradeRitmica` e o
/// detector expressivo. `Classico` é um caminho explícito **sem priors
/// populares** — mantém o detector de tríades por template/tom, o compasso
/// legado e não aplica a grade expressiva nem o portão de abstenção por grave.
/// Não é um analisador de partitura erudita: essa verdade (partitura como
/// autoridade, compasso formal, rubato alinhado à notação) segue fora de escopo
/// até um perfil próprio.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, serde::Serialize, serde::Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum PerfilRepertorio {
    #[default]
    Popular,
    Classico,
}

impl PerfilRepertorio {
    /// `true` quando o perfil usa os priors expressivos do repertório popular.
    #[must_use]
    pub fn usa_priors_populares(self) -> bool {
        matches!(self, Self::Popular)
    }
}

/// Parâmetros da análise. O default é o que a CLI usa.
#[derive(Debug, Clone)]
pub struct Opts {
    /// Tamanho da janela da STFT, em amostras.
    pub janela: usize,
    /// Salto entre janelas, em amostras (75% de sobreposição no default).
    pub salto: usize,
    /// Duração mínima de um trecho na segmentação, em segundos.
    ///
    /// 15 s porque trecho de música é assim: com 4 s, o detector cortava a cada
    /// troca de acorde e devolvia 30+ "trechos" — medido no primeiro áudio real.
    pub trecho_minimo_s: f32,
    /// **Não** cortar a cauda do download (vinheta do canal + prévia de outra
    /// música, medida em 2026-11-29 em 263 arquivos do repertório).
    ///
    /// `false` (default) é o comportamento que o dono pediu: a análise para de
    /// ler a vinheta e a prévia como música. O **medley** é protegido dentro de
    /// `cauda::detectar` — vão + trecho longo é marcado, não cortado.
    pub manter_cauda: bool,
    /// Grafia das notas **fora** da escala do tom (`Eb` × `D#`). Dentro da
    /// escala a armadura manda.
    pub acidentes: crate::chords::Acidentes,
    /// Perfil de repertório (ADR-0042). `Popular` é o default do produto;
    /// `Classico` é o caminho explícito sem priors populares (sem grade
    /// expressiva, sem posição/offset de tatum e sem o portão de abstenção).
    pub perfil_repertorio: PerfilRepertorio,
    /// Peso do rastreador de batidas (ADR-0075). Sem ele, andamento e compasso
    /// saem só do DSP.
    pub batidas: Option<batidas::PesoDeBatidas>,
    /// A pasta dos stems da gravação. Com eles, o detector de acordes ouve a
    /// soma sem a bateria; sem eles, a mixagem.
    pub stems: Option<std::path::PathBuf>,
}

impl Default for Opts {
    fn default() -> Self {
        Self {
            janela: 4096,
            salto: 1024,
            trecho_minimo_s: 8.0,
            manter_cauda: false,
            acidentes: crate::chords::Acidentes::Bemois,
            perfil_repertorio: PerfilRepertorio::Popular,
            batidas: None,
            stems: None,
        }
    }
}

/// Chave tonal de confiança suficiente para entrar o detector diatônico.
///
/// Fonte independente dos acordes (perfil de Krumhansl–Schmuckler): exigimos
/// correlação ≥ 0,72 e margem ≥ 0,08 sobre a segunda tônica. Tom frágil/ambíguo
/// não restringe a cifra ao vocabulário diatônico.
fn tom_confiante(tonalidade: &tonality::Tonalidade) -> Option<(usize, bool)> {
    if tonalidade.correlacao < 0.72 || tonalidade.margem < 0.08 {
        return None;
    }
    let nome = tonalidade.nome.as_deref()?;
    if let Some(base) = nome.strip_suffix('m') {
        if let Some(classe) = chords::classe_do_nome(base) {
            return Some((classe, true));
        }
    }
    chords::classe_do_nome(nome).map(|classe| (classe, false))
}

/// RMS da banda do baixo num trecho, dividido pela mediana da música.
///
/// Devolve 0 quando não há mediana (música sem grave nenhum) — e aí a abstenção
/// do detector está certa por definição.
fn energia_do_trecho(banda: &[f32], mediana: f32, fps: f32, inicio_s: f32, fim_s: f32) -> f32 {
    if mediana <= f32::EPSILON || banda.is_empty() {
        return 0.0;
    }
    let inicio = ((inicio_s * fps) as usize).min(banda.len());
    let fim = ((fim_s * fps) as usize).min(banda.len());
    if inicio >= fim {
        return 0.0;
    }
    banda[inicio..fim].iter().sum::<f32>() / (fim - inicio) as f32 / mediana
}

/// Aplica a **inversão medida** ao nome do acorde e ao avançado (`C` + baixo
/// firme em E → `C/E`), com a grafia do tom quando há uma. A cifra lê
/// `ChordSegment::acorde`; sem isto a barra existia só em `BaixoSegment::cifra`
/// e não chegava ao músico. Só age quando o baixo é firme (`>= CONFIANCA_MINIMA`).
fn aplicar_inversoes(
    chords: &mut [chords::ChordSegment],
    baixo_trechos: &[report::BaixoSegment],
    grafia: Option<chords::Grafia>,
) {
    let grafia = grafia.unwrap_or_default();
    for segmento in baixo_trechos {
        if segmento.confianca < baixo::CONFIANCA_MINIMA {
            continue;
        }
        if let Some(trecho) = chords
            .iter_mut()
            .find(|t| (t.inicio_s - segmento.inicio_s).abs() < 1e-3)
        {
            trecho.acorde = chords::nome_com_baixo(
                trecho.tonica,
                trecho.qualidade_simplificada,
                segmento.midi,
                grafia,
            );
            trecho.acorde_avancado =
                chords::nome_com_baixo(trecho.tonica, trecho.qualidade, segmento.midi, grafia);
        }
    }
}

/// Corta trechos de acorde onde não há suporte harmônico no grave (solo/
/// breakdown) — o relógio continua; o acorde abstém (ADR-0042).
///
/// A energia da banda do baixo (40–250 Hz) é comparada com a mediana da
/// música; abaixo de `0.18` por mais de ~0,2 s não há acompanhamento harmônico
/// sustentando um nome de acorde. O trecho é cortado no limite do suporte, sem
/// quantizar nem mudar o nome do resto.
fn aplicar_portao_harmonico(
    chords: Vec<chords::ChordSegment>,
    banda: &[f32],
    mediana: f32,
    fps: f32,
) -> (Vec<chords::ChordSegment>, Vec<report::AbstencaoSegment>) {
    const LIMIAR: f32 = 0.18;
    const MINIMO_S: f32 = 0.20;
    if mediana <= f32::EPSILON || banda.is_empty() || fps <= 0.0 {
        return (chords, Vec::new());
    }
    // Suporte suavizado (~0,35 s) para não cortar em um vale de bumbo.
    let raio = ((0.18 * fps).round() as usize).max(1);
    let mut suporte = vec![false; banda.len()];
    for (i, ativo) in suporte.iter_mut().enumerate() {
        let lo = i.saturating_sub(raio);
        let hi = (i + raio + 1).min(banda.len());
        let media = banda[lo..hi].iter().sum::<f32>() / (hi - lo).max(1) as f32;
        *ativo = media / mediana >= LIMIAR;
    }
    let mut saida = Vec::with_capacity(chords.len());
    let mut abstencoes: Vec<report::AbstencaoSegment> = Vec::new();
    let original = chords.clone();
    for trecho in chords {
        let i0 = ((trecho.inicio_s * fps).floor() as usize).min(banda.len());
        let i1 = ((trecho.fim_s * fps).ceil() as usize).min(banda.len());
        if i0 >= i1 {
            continue;
        }
        let mut inicio_ativo: Option<usize> = None;
        let mut inicio_inativo: Option<usize> = None;
        for (i, &ativo) in suporte
            .iter()
            .enumerate()
            .skip(i0)
            .take(i1.saturating_sub(i0))
        {
            if ativo {
                if let Some(ini) = inicio_inativo.take() {
                    let ini_s = (ini as f32 / fps).max(trecho.inicio_s);
                    let fim_s = (i as f32 / fps).min(trecho.fim_s);
                    if fim_s - ini_s >= MINIMO_S {
                        abstencoes.push(report::AbstencaoSegment {
                            inicio_s: ini_s,
                            fim_s,
                            motivo: "sem suporte harmônico no grave (solo/breakdown)".to_owned(),
                        });
                    }
                }
                if inicio_ativo.is_none() {
                    inicio_ativo = Some(i);
                }
            } else {
                if let Some(ini) = inicio_ativo.take() {
                    let ini_s = (ini as f32 / fps).max(trecho.inicio_s);
                    let fim_s = (i as f32 / fps).min(trecho.fim_s);
                    if fim_s - ini_s >= MINIMO_S {
                        let mut parte = trecho.clone();
                        parte.inicio_s = ini_s;
                        parte.fim_s = fim_s;
                        saida.push(parte);
                    }
                }
                if inicio_inativo.is_none() {
                    inicio_inativo = Some(i);
                }
            }
        }
        for (inicio, ativo) in [(inicio_ativo, true), (inicio_inativo, false)] {
            if let Some(ini) = inicio {
                let ini_s = (ini as f32 / fps).max(trecho.inicio_s);
                let fim_s = trecho.fim_s;
                if fim_s - ini_s >= MINIMO_S {
                    if ativo {
                        let mut parte = trecho.clone();
                        parte.inicio_s = ini_s;
                        parte.fim_s = fim_s;
                        saida.push(parte);
                    } else {
                        abstencoes.push(report::AbstencaoSegment {
                            inicio_s: ini_s,
                            fim_s,
                            motivo: "sem suporte harmônico no grave (solo/breakdown)".to_owned(),
                        });
                    }
                }
            }
        }
    }
    if saida.is_empty() {
        return (original, Vec::new());
    }
    // Junta abstenções contíguas/sobrepostas de trechos de acorde vizinhos.
    abstencoes.sort_by(|a, b| {
        a.inicio_s
            .partial_cmp(&b.inicio_s)
            .unwrap_or(std::cmp::Ordering::Equal)
    });
    let mut juntas: Vec<report::AbstencaoSegment> = Vec::new();
    for a in abstencoes {
        match juntas.last_mut() {
            Some(ultimo) if a.inicio_s <= ultimo.fim_s + 0.05 => {
                ultimo.fim_s = ultimo.fim_s.max(a.fim_s);
            }
            _ => juntas.push(a),
        }
    }
    (saida, juntas)
}

/// Só a linha do baixo que [`analyze`] devolveria para esta gravação sozinha
/// (sem stems), sem pagar acordes, melodia, estrutura e andamento.
#[must_use]
pub fn linha_do_baixo(audio: &Audio, opts: &Opts) -> Vec<baixo::NotaBaixo> {
    let spectro = spectrum::Spectrogram::new(audio, opts.janela, opts.salto);
    let cauda = cauda::detectar(audio, &spectro);
    if !opts.manter_cauda && cauda.cortada {
        let inicio = cauda.inicio_s.expect("cortada implica início medido");
        let sem_corte = Opts {
            manter_cauda: true,
            ..opts.clone()
        };
        return linha_do_baixo(&cauda::cortar(audio, inicio), &sem_corte);
    }
    baixo::extrair(&spectro, audio.taxa, Some(audio))
        .linha_com_espectro(Some((&spectro, audio.taxa)))
}

/// Analisa o áudio e devolve o relatório completo.
#[must_use]
pub fn analyze(audio: &Audio, opts: &Opts) -> report::Report {
    let spectro = spectrum::Spectrogram::new(audio, opts.janela, opts.salto);
    analyze_com(audio, opts, &spectro, None)
}

/// Analisa reaproveitando uma STFT já calculada.
///
/// O alinhamento da letra olha o mesmo espectro, e recalcular a STFT para ele
/// seria pagar duas vezes pelo mesmo trabalho num arquivo de seis minutos.
///
/// `drums_path` é um diretório opcional contendo `drums.wav` para análise
/// comparativa de percussão entre o mix completo e o stem de bateria isolado.
#[must_use]
pub fn analyze_com(
    audio: &Audio,
    opts: &Opts,
    spectro: &spectrum::Spectrogram,
    drums_path: Option<&Path>,
) -> report::Report {
    analyze_com_com_audio(audio, opts, spectro, drums_path, None)
}

/// Como [`analyze_com`], mas também aceita `audio_path` para geração
/// automática de stems via Demucs quando `drums_path` é especificado
/// mas `drums.wav` ainda não existe.
#[must_use]
pub fn analyze_com_com_audio(
    audio: &Audio,
    opts: &Opts,
    spectro: &spectrum::Spectrogram,
    drums_path: Option<&Path>,
    audio_path: Option<&Path>,
) -> report::Report {
    // CAUDA primeiro: se houver vinheta/prévia no fim do arquivo, a análise
    // inteira (duração, seções, tonalidade) tem de ser da MÚSICA. `manter_cauda`
    // evita a recursão infinita e é o jeito de pedir o relatório com a cauda.
    let cauda = cauda::detectar(audio, spectro);
    if !opts.manter_cauda && cauda.cortada {
        let inicio = cauda.inicio_s.expect("cortada implica início medido");
        let cortado = cauda::cortar(audio, inicio);
        let spectro_cortado = spectrum::Spectrogram::new(&cortado, opts.janela, opts.salto);
        let sem_corte = Opts {
            manter_cauda: true,
            ..opts.clone()
        };
        let mut relatorio = analyze_com_com_audio(
            &cortado,
            &sem_corte,
            &spectro_cortado,
            drums_path,
            audio_path,
        );
        relatorio.cauda = cauda;
        return relatorio;
    }
    let chroma = spectro.chroma(audio.taxa);
    let tonalidade = tonality::analisar(&chroma);
    // A melodia é extraída antes dos acordes: ela arbitra a terça que o croma
    // perdeu na mixagem (ADR-0014, bloco 3).
    // HPSS calculado **uma vez**: a melodia e a textura por trecho usam a mesma
    // matriz 9×17 (medido: 13,2 s → ~8 s por arquivo de 393 s).
    let harmonico = spectro.harmonico(9, 17);
    let melodia = melody::extrair_com_harmonico(spectro, audio.taxa, &harmonico);
    // O tempo vem antes dos acordes: a `GradeRitmica` (ADR-0042) usa o BPM só
    // como referência inicial e é ancorada na cozinha; o detector expressivo
    // usa batida/tatum/compasso como prior suave de fronteira, não como regra.
    let mut tempo = structure::estimate_tempo(spectro, audio.taxa);
    // Com o peso, as batidas do rastreador treinado mandam no andamento e no
    // compasso; sem ele, ou se ele falhar, segue o DSP.
    let rastreio = opts.batidas.as_ref().and_then(|peso| {
        let ouvido = batidas::rastrear(audio, peso)
            .map_err(|erro| eprintln!("⚠ aviso: {erro}"))
            .ok()?;
        let medida = batidas::medir(&ouvido)?;
        Some((ouvido, medida))
    });
    if let Some((ouvido, medida)) = &rastreio {
        tempo.bpm = medida.bpm();
        tempo.batidas_s.clone_from(&ouvido.batidas_s);
    }
    let popular = opts.perfil_repertorio.usa_priors_populares();
    let grade_ritmica = match &rastreio {
        _ if !popular => None,
        Some((ouvido, medida)) => compasso::GradeRitmica::do_rastreio(ouvido, medida),
        None => compasso::grade_ritmica(audio, tempo.bpm, drums_path),
    };
    // O detector de acordes não ouve a bateria: um tambor afinado soa como nota
    // e trocava a terça (`Bm` numa introdução em si maior). Com os stems, a
    // harmonia é lida na soma dos outros; sem eles, na mixagem.
    let sem_bateria = opts.stems.as_deref().and_then(|pasta| {
        cifra_harmonica::sem_bateria(pasta)
            .map_err(|erro| eprintln!("⚠ aviso: acordes ouvidos com a bateria ({erro})"))
            .ok()
            .flatten()
    });
    let sem_bateria = sem_bateria.map(|mut lido| {
        // A cauda cortada da análise também sai daqui.
        let fim = audio.amostras.len() as u64 * u64::from(lido.taxa) / u64::from(audio.taxa.max(1));
        lido.amostras.truncate(fim as usize);
        lido
    });
    let espectro_da_harmonia = sem_bateria
        .as_ref()
        .map(|lido| spectrum::Spectrogram::new(lido, opts.janela, opts.salto));
    let (ouvido, espectro_ouvido) = match (&sem_bateria, &espectro_da_harmonia) {
        (Some(lido), Some(espectro)) => (lido, espectro),
        _ => (audio, spectro),
    };
    let croma_dos_acordes = espectro_da_harmonia
        .as_ref()
        .map(|espectro| espectro.chroma(ouvido.taxa));
    let croma_dos_acordes = croma_dos_acordes.as_ref().unwrap_or(&chroma);
    // Quando a terça é arbitrada pela melodia, ela também não vem da bateria.
    let pela_melodia = || match &sem_bateria {
        Some(lido) => chords::detect_com_melodia(
            croma_dos_acordes,
            Some(&melody::extrair(espectro_ouvido, lido.taxa)),
        ),
        None => chords::detect_com_melodia(&chroma, Some(&melodia)),
    };
    // O baixo é lido **fora** do croma, antes dos acordes: o croma dobrou o
    // registro, e é o registro que separa `C` de `C/E` (ADR-0014, bloco 4).
    let baixo = baixo::extrair(espectro_ouvido, ouvido.taxa, Some(ouvido));
    // Com tom confiante no perfil popular, a cifra usa o detector expressivo
    // (ADR-0042: grade da cozinha, prior métrico suave, duração em tatum e
    // rejeição de passagem); sem grade ele cai no detector anterior. No perfil
    // clássico (sem priors populares), ou sem tom confiante, mantém o caminho
    // anterior (template + tom).
    let mut chords = match (popular, tom_confiante(&tonalidade)) {
        (true, Some((tonica, menor))) => {
            let triades = chords::detect_triades_expressivo(
                croma_dos_acordes,
                tonica,
                menor,
                grade_ritmica.as_ref(),
                Some(&baixo),
            );
            if triades.is_empty() {
                pela_melodia()
            } else {
                triades
            }
        }
        (_, Some((tonica, menor))) => {
            let triades = chords::detect_triades(croma_dos_acordes, tonica, menor);
            if triades.is_empty() {
                pela_melodia()
            } else {
                triades
            }
        }
        (_, None) => pela_melodia(),
    };
    // O compasso de notação continua sendo medido no espectro/novidade; a
    // `GradeRitmica` acima é o relógio expressivo do caminho popular.
    //
    // O compasso é medido **no espectro**, não nos trechos de acorde: a âncora é a
    // mudança de harmonia medida no croma, e assim o compasso não depende do
    // detector de acorde — sem circularidade entre os dois (ADR-0014, bloco 5).
    // A leitura do compasso usa a **relação bumbo×caixa** quando ela decide:
    // medido no gabarito independente, ela acerta **6 de 6** e a dobra do envelope
    // acerta **1 de 8**. A reconciliação fica registrada na `fonte` da leitura.
    //
    // A **escala** da barra vem do ritmo harmônico — as fronteiras de acorde são o
    // relógio da harmonia, e sem elas o ciclo da percussão fica no hipercompasso
    // (medido: barra mediana de 5,08 s no corpus de 40, contra 1,90 s de troca de
    // acorde). A bateria dá a **fase**; a harmonia dá a **escala**.
    let cortes_harmonicos: Vec<f32> = chords.iter().skip(1).map(|t| t.inicio_s).collect();
    // Stems de bateria: análise comparativa entre mix e stem isolado.
    // Precisamos dela ANTES da reconciliação do compasso: quando o stem
    // está disponível, seu `BumboCaixa` tem período e caixa limpos (sem
    // contaminação do baixo na banda do bumbo). Usamos o stem para
    // reconciliar o compasso, não o mix (medido 2026-11-24: período do
    // mix 0.76s vs stem 3.08s — diferença de 4x que muda a dobra).
    //
    // O motor funciona sem o stem (ADR-0017, escopo 1) — o relatório DSP sai
    // igual —, mas **não em silêncio**: aqui havia um `.unwrap_or_else(|_| …)`
    // que sumia com o erro. Foi ele que escondeu, até 2026-11-26, um WAV
    // escrito inválido pelo próprio motor: o `com_stems` voltava `null` sem
    // ninguém saber por quê. Agora o motivo sai no stderr.
    let bumbo_caixa = percussao::medir(spectro, audio.taxa, &cortes_harmonicos);
    let stems = match stems::analisar_com_stems(
        spectro,
        audio.taxa,
        &cortes_harmonicos,
        drums_path,
        audio_path,
    ) {
        Ok(stems) => stems,
        Err(erro) => {
            eprintln!("⚠ aviso: comparação com stems indisponível ({erro})");
            stems::ComparativoStems {
                mix: bumbo_caixa.clone(),
                com_stems: None,
                pecas: None,
                dinamica: Vec::new(),
                caminho_stems: drums_path.map(|p| p.to_path_buf()),
            }
        }
    };
    // Reconciliação: usa o stem de bateria quando disponível (período e
    // caixa limpos), senão usa o mix. O `ComparativoStems` guarda ambos
    // para o relatório — o mix continua visível para comparação.
    let bumbo_para_reconciliar = stems.com_stems.as_ref().unwrap_or(&bumbo_caixa);
    let mut compasso = compasso::analisar(spectro, audio.taxa, &tempo);
    compasso.leitura.reconciliar(bumbo_para_reconciliar);
    if let Some((_, medida)) = &rastreio {
        compasso.adotar_rastreio(medida);
    }
    let sections = structure::segment(spectro, &chroma, audio.taxa, opts.trecho_minimo_s);
    // Energia da banda do baixo, relativa à mediana da música: é o que separa
    // "não há baixo tocando" de "há baixo e não consegui resolver". Nem toda
    // introdução tem grave, e nem sempre o baixo fala — abster ali é acerto.
    let banda_baixo = spectro.energia_banda(audio.taxa, 40.0, 250.0);
    let mut ordenada = banda_baixo.clone();
    ordenada.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
    let mediana_banda = ordenada.get(ordenada.len() / 2).copied().unwrap_or(0.0);
    // ADR-0042: em solo/breakdown sem suporte harmônico (o grave some), o motor
    // abstém do acorde preservando o relógio — não inventa `Bm` a partir da
    // linha do solo. O portão corta o trecho sem suporte e mantém o resto.
    let fps_espectro = spectro.quadros_por_segundo(audio.taxa).max(1.0);
    let mut abstencoes: Vec<report::AbstencaoSegment> = Vec::new();
    if popular {
        let (novos, abst) =
            aplicar_portao_harmonico(chords, &banda_baixo, mediana_banda, fps_espectro);
        chords = novos;
        abstencoes = abst;
    }
    // Preserva o onset expressivo na grade (posição no compasso e offset em
    // fração de tatum) — a cifra pode arredondar para a sílaba, mas o dado não é
    // quantizado nem perdido (ADR-0042).
    if let Some(grade) = grade_ritmica.as_ref() {
        for trecho in &mut chords {
            if let Some(pos) = grade.posicao(trecho.inicio_s) {
                trecho.posicao_compasso = Some(pos.batida_no_compasso);
                trecho.deslocamento_tatum = Some(pos.distancia_tatum_s / pos.tatum_s.max(1.0e-4));
            }
        }
    }
    // A melodia por trecho é calculada **depois** do portão/expressão para os
    // limites acompanharem os acordes finais (solo cortado não deixa melodia
    // órfã).
    let melodia_trechos: Vec<report::MelodiaSegment> = chords
        .iter()
        .map(|trecho| {
            let contagem = melodia.contagem(trecho.inicio_s, trecho.fim_s);
            let com_f0 = melodia.quadros_com_f0(trecho.inicio_s, trecho.fim_s);
            let dominante = melodia.dominante(trecho.inicio_s, trecho.fim_s);
            report::MelodiaSegment {
                inicio_s: trecho.inicio_s,
                fim_s: trecho.fim_s,
                quadros_com_f0: com_f0,
                dominante: dominante
                    .map(|(classe, _, _)| chords::nome(classe, chords::Qualidade::Maior)),
                fracao_dominante: dominante.map_or(0.0, |(_, vezes, total_f0)| {
                    vezes as f32 / total_f0.max(1) as f32
                }),
                contagem,
                // A testemunha independente da terça do croma: se o croma devolveu
                // o acorde inteiro (`Croma`), a melodia mostra a mesma terça? O
                // critério é o mesmo que `com_a_melodia` usa para promover — não
                // há dois limiares para a mesma pergunta.
                terca_confirmada: (trecho.origem_terca == chords::OrigemDaTerca::Croma).then(
                    || {
                        if com_f0 < chords::MINIMO_DE_QUADROS {
                            return false;
                        }
                        let terca = if trecho.qualidade == chords::Qualidade::Menor {
                            contagem[(trecho.tonica + 3) % 12]
                        } else {
                            contagem[(trecho.tonica + 4) % 12]
                        };
                        terca as f32 >= chords::FRACAO_DA_TERCA * com_f0 as f32
                    },
                ),
            }
        })
        .collect();
    let mut baixo_trechos: Vec<report::BaixoSegment> = Vec::new();
    for trecho in &mut chords {
        if let Some((midi, confianca)) = baixo.do_trecho(trecho.inicio_s, trecho.fim_s) {
            let firme = confianca >= baixo::CONFIANCA_MINIMA;
            // O baixo decide o nome quando o conjunto tem **dois nomes
            // legítimos** — `Dm7`/`F6`, `sus4`/`sus2`. O croma não pode
            // decidir: as classes de altura são as mesmas e a correlação
            // empata. Medido no repertório: 39,5% das inversões eram isso.
            if firme {
                if let Some((t, q)) = chords::nome_pelo_baixo(trecho.tonica, trecho.qualidade, midi)
                {
                    trecho.tonica = t;
                    trecho.qualidade = q;
                }
            }
            // A evidência da extensão depende do **baixo final**: a extensão no
            // baixo sobrevive à simplificação (`C9/D`) mesmo que sustente pouco.
            let baixo_classe = firme.then(|| usize::from(midi) % 12);
            trecho.extensoes = chords::extensoes(
                trecho.tonica,
                trecho.qualidade,
                &trecho.sustentacao,
                baixo_classe,
            );
            trecho.qualidade_simplificada =
                chords::qualidade_simplificada(trecho.tonica, trecho.qualidade, &trecho.extensoes);
            trecho.acorde = chords::nome(trecho.tonica, trecho.qualidade_simplificada);
            trecho.acorde_avancado = chords::nome(trecho.tonica, trecho.qualidade);
            baixo_trechos.push(report::BaixoSegment {
                inicio_s: trecho.inicio_s,
                fim_s: trecho.fim_s,
                midi,
                nota: baixo::nome(midi),
                confianca,
                cifra: if firme {
                    chords::com_baixo(trecho.tonica, trecho.qualidade_simplificada, midi)
                } else {
                    // Sem evidência estável o motor não escreve a barra:
                    // inversão inventada é pior que inversão omitida.
                    None
                },
                energia: energia_do_trecho(
                    &banda_baixo,
                    mediana_banda,
                    baixo.fps,
                    trecho.inicio_s,
                    trecho.fim_s,
                ),
                tonalidade: baixo.tonalidade_do_trecho(trecho.inicio_s, trecho.fim_s),
            });
        }
    }

    // A **linha do baixo** (por quadro, com o gate de timbre), separada do
    // trecho de acorde: a inversão precisa da nota, não da maioria do segmento.
    let linha_baixo = baixo.linha_com_espectro(Some((espectro_ouvido, ouvido.taxa)));

    // F2b (2026-11-29): a melodia que VOLTA no instrumental e NOTA (musica, nao
    // palavra) -- o dono: "repito a melodia do canto, mas na guitarra".
    let motivos = motivo::repetidos(&melodia_trechos);

    // O micro-acorde é subordinado ao acorde do compasso: não decide o tom.
    let para_tom: Vec<chords::ChordSegment> = chords
        .iter()
        .filter(|trecho| !trecho.micro)
        .cloned()
        .collect();
    let estimativa_ciclo = ciclo::estimar(&para_tom);
    let estimativa_cadencia = cadencia::estimar(&para_tom, &sections);
    let fundida = fusao::fundir(
        estimativa_ciclo.as_ref(),
        estimativa_cadencia.as_ref(),
        &para_tom,
    );
    // **Grafia pelo tom** (dono, 2026-12-04): em B a terça é `F#`, não `Gb`; em Bb
    // é `Eb`, não `D#`. A escala do tom manda na fundamental e na barra — sem
    // isso sairia `Gbm/C#`, mistura pior que o erro.
    let grafia_do_tom = fundida.as_ref().map(|tom| chords::Grafia {
        tom: tom.tom.tonica,
        menor: tom.tom.menor,
        pratica: true,
        acidentes: opts.acidentes,
    });
    if let Some(grafia) = grafia_do_tom {
        for trecho in &mut chords {
            trecho.acorde = chords::nome_com(trecho.tonica, trecho.qualidade_simplificada, grafia);
            trecho.acorde_avancado = chords::nome_com(trecho.tonica, trecho.qualidade, grafia);
        }
        for segmento in &mut baixo_trechos {
            if let Some(trecho) = chords
                .iter()
                .find(|t| (t.inicio_s - segmento.inicio_s).abs() < 1e-3)
            {
                let firme = segmento.confianca >= baixo::CONFIANCA_MINIMA;
                segmento.cifra = if firme {
                    chords::com_baixo_com(
                        trecho.tonica,
                        trecho.qualidade_simplificada,
                        segmento.midi,
                        grafia,
                    )
                } else {
                    None
                };
            }
        }
    }
    aplicar_inversoes(&mut chords, &baixo_trechos, grafia_do_tom);
    // Estrutura em **graus** (ADR-0030): cada acorde ganha o grau no tom fundido
    // e a marca de diatônico × empréstimo. A grafia absoluta passa a ser
    // derivada — transpor vira troca de tom, não reanálise.
    if let Some(f) = &fundida {
        for trecho in &mut chords {
            let (grau, diatonico) = confronto::grau_e_diatonico(
                trecho.tonica,
                trecho.qualidade,
                f.tom.tonica,
                f.tom.menor,
            );
            trecho.grau = Some(grau);
            trecho.diatonico = Some(diatonico);
        }
    }

    // Quanto do tempo de acorde **tem terça** — o teto do que os acordes podem
    // decidir. Potência/sus confirma a raiz, não a qualidade (medido: 25–27%
    // no repertório do dono).
    let terca_cobertura = {
        let total: f32 = chords.iter().map(|t| (t.fim_s - t.inicio_s).max(0.0)).sum();
        let com_terca: f32 = chords
            .iter()
            .filter(|t| chords::tem_terca(t.qualidade))
            .map(|t| (t.fim_s - t.inicio_s).max(0.0))
            .sum();
        if total > 0.0 { com_terca / total } else { 0.0 }
    };

    let textura = textura::medir_com_harmonico(spectro, audio.taxa, &sections, &harmonico);
    report::Report {
        audio: report::AudioInfo {
            taxa: audio.taxa,
            canais: audio.canais,
            duracao_s: audio.duracao(),
            afinacao_cents: spectro.desvio_de_afinacao(audio.taxa) * 100.0,
        },
        dynamics: dynamics::analyze(&audio.amostras, audio.taxa),
        tempo,
        tonalidade,
        ciclo: estimativa_ciclo,
        cadencia: estimativa_cadencia,
        fundida: fundida.as_ref().map(|f| f.tom.clone()),
        consenso: fundida.as_ref().is_some_and(|f| f.consenso),
        confronto: fundida.as_ref().and_then(|f| f.confronto.clone()),
        terca_cobertura,
        chords,
        baixo: baixo_trechos,
        linha_baixo,
        motivos,
        melodia: melodia_trechos,
        percussao: bumbo_caixa,
        stems,
        compasso,
        perfil: opts.perfil_repertorio,
        grade_ritmica,
        abstencoes,
        textura,
        sections,
        cauda,
    }
}

/// Análise + alinhamento da letra, com uma STFT só.
///
/// Sem letra, devolve o alinhamento vazio — não inventa linha nenhuma.
///
/// `drums_path` é um diretório opcional contendo `drums.wav` para análise
/// comparativa de percussão (ADR-0017). Quando `Some`, o relatório inclui
/// `stems` com a análise separada da bateria.
#[must_use]
pub fn analyze_com_letra(
    audio: &Audio,
    opts: &Opts,
    letra: Option<&lyrics::Letra>,
    drums_path: Option<&Path>,
    audio_path: Option<&Path>,
) -> (report::Report, Vec<lyrics::LinhaAlinhada>) {
    analyze_com_letra_impl(audio, opts, letra, None, drums_path, audio_path)
}

/// Como [`analyze_com_letra`], mas com o **tempo das palavras transcritas**.
///
/// A transcrição (whisper) diz quando cada palavra foi cantada; a linha da
/// letra herda esse tempo e cai no trecho certo. Sem palavra casada, a linha
/// mantém o alinhamento por energia — o comportamento antigo, nunca um vazio.
#[must_use]
pub fn analyze_com_letra_e_tempos(
    audio: &Audio,
    opts: &Opts,
    letra: &lyrics::Letra,
    palavras: &[aderencia::PalavraAsr],
    drums_path: Option<&Path>,
    audio_path: Option<&Path>,
) -> (report::Report, Vec<lyrics::LinhaAlinhada>) {
    analyze_com_letra_impl(
        audio,
        opts,
        Some(letra),
        Some(palavras),
        drums_path,
        audio_path,
    )
}

fn analyze_com_letra_impl(
    audio: &Audio,
    opts: &Opts,
    letra: Option<&lyrics::Letra>,
    palavras: Option<&[aderencia::PalavraAsr]>,
    drums_path: Option<&Path>,
    audio_path: Option<&Path>,
) -> (report::Report, Vec<lyrics::LinhaAlinhada>) {
    let spectro = spectrum::Spectrogram::new(audio, opts.janela, opts.salto);
    let relatorio = analyze_com_com_audio(audio, opts, &spectro, drums_path, audio_path);
    let alinhadas = letra.map_or_else(Vec::new, |letra| {
        let base = lyrics::alinhar(&relatorio, letra, &spectro, audio.taxa);
        match palavras {
            Some(palavras) if !palavras.is_empty() => {
                aderencia::alinhar_por_tempos(letra, palavras, &relatorio.sections, &base)
            }
            _ => base,
        }
    });
    (relatorio, alinhadas)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn trecho_simples(ini: f32, fim: f32) -> chords::ChordSegment {
        chords::ChordSegment {
            inicio_s: ini,
            fim_s: fim,
            acorde: "C".into(),
            acorde_avancado: "C".into(),
            confianca: 0.2,
            tonica: 0,
            qualidade: chords::Qualidade::Maior,
            origem_terca: chords::OrigemDaTerca::Template,
            terca_razao: 0.0,
            potencia_no_croma: false,
            grau: None,
            diatonico: None,
            extensoes: Vec::new(),
            qualidade_simplificada: chords::Qualidade::Maior,
            sustentacao: [0.0; 12],
            micro: false,
            posicao_compasso: None,
            deslocamento_tatum: None,
        }
    }

    /// Notas graves com harmônicos, meio segundo cada.
    fn baixo_sintetico(segundos: f32, notas_hz: &[f32]) -> Vec<f32> {
        (0..(segundos * 8000.0) as usize)
            .map(|i| {
                let t = i as f32 / 8000.0;
                let hz = notas_hz[(t / 0.5) as usize % notas_hz.len()];
                let soma: f32 = [1.0f32, 0.5, 0.25]
                    .iter()
                    .enumerate()
                    .map(|(k, a)| a * (std::f32::consts::TAU * hz * (k as f32 + 1.0) * t).sin())
                    .sum();
                0.2 * soma
            })
            .collect()
    }

    #[test]
    fn a_linha_do_baixo_sozinha_e_a_mesma_da_analise_inteira() {
        // Com e sem cauda cortada: a segunda tem vão e outra música no fim.
        let inteira = baixo_sintetico(70.0, &[55.0, 82.41, 73.42]);
        let mut com_cauda = inteira.clone();
        com_cauda.extend(std::iter::repeat_n(0.0, 4000));
        com_cauda.extend(baixo_sintetico(20.0, &[155.56]));
        for (amostras, cortada) in [(inteira, false), (com_cauda, true)] {
            let audio = Audio {
                taxa: 8000,
                canais: 1,
                amostras,
                metadados: std::collections::HashMap::new(),
            };
            // STFT menor que a do app: a igualdade vale para qualquer uma.
            let opts = Opts {
                janela: 2048,
                salto: 2048,
                ..Opts::default()
            };
            let relatorio = analyze(&audio, &opts);
            assert_eq!(relatorio.cauda.cortada, cortada);
            let linha = linha_do_baixo(&audio, &opts);
            assert!(!linha.is_empty());
            assert_eq!(format!("{linha:?}"), format!("{:?}", relatorio.linha_baixo));
        }
    }

    #[test]
    fn o_perfil_padrao_e_popular() {
        assert_eq!(PerfilRepertorio::default(), PerfilRepertorio::Popular);
        assert_eq!(Opts::default().perfil_repertorio, PerfilRepertorio::Popular);
    }

    #[test]
    fn o_portao_harmonico_corta_solo_sem_suporte_e_preserva_o_resto() {
        // 4 s a 100 quadros/s: suporte alto até 1 s, solo seco (1–3 s), volta
        // em 3 s. O acorde único C 0–4 s deve ser cortado no solo e preservado
        // antes/depois — o relógio (grade) não é tocado.
        let mut banda = vec![1.0f32; 400];
        for v in &mut banda[100..300] {
            *v = 0.01;
        }
        let (saida, abstencoes) =
            aplicar_portao_harmonico(vec![trecho_simples(0.0, 4.0)], &banda, 1.0, 100.0);
        assert!(
            !saida.is_empty(),
            "precisa preservar os trechos com suporte"
        );
        assert!(
            saida.iter().all(|t| !(t.inicio_s < 2.0 && t.fim_s > 2.0)),
            "nenhum acorde pode atravessar o solo: {saida:?}"
        );
        assert!(saida.iter().any(|t| t.inicio_s < 0.1));
        assert!(saida.iter().any(|t| t.fim_s > 3.9));
        assert!(
            abstencoes
                .iter()
                .any(|a| a.inicio_s <= 1.5 && a.fim_s >= 2.5),
            "o solo tem de virar abstenção explícita: {abstencoes:?}"
        );
    }

    #[test]
    fn a_inversao_firme_entra_no_nome_do_acorde_da_cifra() {
        let mut acorde = trecho_simples(0.0, 2.0);
        acorde.tonica = 0;
        acorde.qualidade = chords::Qualidade::Maior;
        acorde.qualidade_simplificada = chords::Qualidade::Maior;
        acorde.acorde = "C".into();
        acorde.acorde_avancado = "C".into();
        let mut chords_vec = vec![acorde];
        let segmento = report::BaixoSegment {
            inicio_s: 0.0,
            fim_s: 2.0,
            midi: 40, // E2: terça de C
            nota: "E2".into(),
            confianca: 0.9,
            cifra: Some("C/E".into()),
            energia: 1.0,
            tonalidade: 0.8,
        };
        aplicar_inversoes(&mut chords_vec, &[segmento], None);
        assert_eq!(chords_vec[0].acorde, "C/E");
        assert_eq!(chords_vec[0].acorde_avancado, "C/E");

        // Baixo fraco não vira barra.
        let mut acorde = trecho_simples(0.0, 2.0);
        acorde.tonica = 0;
        acorde.qualidade = chords::Qualidade::Maior;
        acorde.qualidade_simplificada = chords::Qualidade::Maior;
        acorde.acorde = "C".into();
        acorde.acorde_avancado = "C".into();
        let mut chords_vec = vec![acorde];
        let fraco = report::BaixoSegment {
            inicio_s: 0.0,
            fim_s: 2.0,
            midi: 40,
            nota: "E2".into(),
            confianca: 0.1,
            cifra: None,
            energia: 1.0,
            tonalidade: 0.1,
        };
        aplicar_inversoes(&mut chords_vec, &[fraco], None);
        assert_eq!(chords_vec[0].acorde, "C");
    }
}

#[cfg(test)]
mod testes_sem_bateria {
    use super::{Opts, analyze, wav};

    const TAXA: u32 = 44_100;

    fn som(parciais: &[(f32, f32)]) -> Vec<f32> {
        (0..TAXA * 24)
            .map(|i| {
                let t = i as f32 / TAXA as f32;
                parciais
                    .iter()
                    .map(|(hz, a)| a * (std::f32::consts::TAU * hz * t).sin())
                    .sum()
            })
            .collect()
    }

    fn audio(amostras: Vec<f32>) -> wav::Audio {
        wav::Audio {
            taxa: TAXA,
            canais: 1,
            amostras,
            metadados: Default::default(),
        }
    }

    /// Um teclado em si sem a terça e um tambor afinado em ré, mais alto que ele.
    #[test]
    fn o_tambor_afinado_nao_vira_a_terca_do_acorde() {
        let teclado = som(&[(246.94, 0.08), (369.99, 0.08), (493.88, 0.06)]);
        let tambor = som(&[(73.42, 0.3), (146.83, 0.3)]);
        let mix = audio(teclado.iter().zip(&tambor).map(|(a, b)| a + b).collect());

        let pasta =
            std::env::temp_dir().join(format!("kentron-sem-bateria-{}", std::process::id()));
        std::fs::create_dir_all(&pasta).unwrap();
        let silencio = vec![0.0; teclado.len()];
        for (nome, amostras) in [
            ("drums", &tambor),
            ("other", &teclado),
            ("bass", &silencio),
            ("vocals", &silencio),
            ("guitar", &silencio),
            ("piano", &silencio),
        ] {
            let caminho = pasta.join(format!("{nome}.wav"));
            wav::escrever(&audio(amostras.clone()), &caminho).unwrap();
        }
        std::fs::write(pasta.join("manifest.json"), "{}").unwrap();

        let nomes = |opts: &Opts| -> Vec<String> {
            analyze(&mix, opts)
                .chords
                .into_iter()
                .map(|c| c.acorde)
                .collect()
        };
        let com_a_bateria = nomes(&Opts::default());
        let sem_ela = nomes(&Opts {
            stems: Some(pasta.clone()),
            ..Opts::default()
        });
        std::fs::remove_dir_all(&pasta).unwrap();

        assert!(
            com_a_bateria
                .iter()
                .any(|c| c.starts_with("Bm") || c.ends_with("/D")),
            "o caso não reproduz o defeito: {com_a_bateria:?}"
        );
        assert!(
            !sem_ela.is_empty()
                && sem_ela
                    .iter()
                    .all(|c| c.starts_with('B') && !c.starts_with("Bm") && !c.ends_with("/D")),
            "a bateria ainda decide o acorde: {sem_ela:?}"
        );
    }
}
