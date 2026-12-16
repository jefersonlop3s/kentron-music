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
pub mod cadencia;
pub mod cauda;
pub mod chords;
pub mod ciclo;
pub mod click;
pub mod compasso;
pub mod confronto;
pub mod decode;
pub mod dynamics;
pub mod fichas;
pub mod fonte;
pub mod fusao;
pub mod hash;
pub mod identidade;
pub mod identidade_descritor;
pub mod invariantes;
pub mod lyrics;
pub mod melody;
pub mod memoria;
pub mod mixdown;
pub mod motivo;
pub mod notacao;
pub mod onda;
pub mod onset;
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
}

impl Default for Opts {
    fn default() -> Self {
        Self {
            janela: 4096,
            salto: 1024,
            trecho_minimo_s: 8.0,
            manter_cauda: false,
            acidentes: crate::chords::Acidentes::Bemois,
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
    // Com tom confiante, a cifra é decidida entre as **tríades diatônicas** com
    // Viterbi (validação contra cifras de uso real, 2026-12-16): é o que evita
    // `G5/Gsus2/Asus2/Dsus4/Bm7` onde o músico lê `G/D/Em/C/Am`. Sem tom
    // confiante, mantém o detector genérico (com extensões e cromatismos).
    let mut chords = match tom_confiante(&tonalidade) {
        Some((tonica, menor)) => {
            let triades = chords::detect_triades(&chroma, tonica, menor);
            if triades.is_empty() {
                chords::detect_com_melodia(&chroma, Some(&melodia))
            } else {
                triades
            }
        }
        None => chords::detect_com_melodia(&chroma, Some(&melodia)),
    };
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
    // O tempo vem antes do baixo: o compasso usa a novidade de croma, e o baixo
    // usa o compasso só para a leitura por trecho.
    let tempo = structure::estimate_tempo(spectro, audio.taxa);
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
    let sections = structure::segment(spectro, &chroma, audio.taxa, opts.trecho_minimo_s);
    // O baixo é lido **fora** do croma: o croma dobrou o registro, e é o
    // registro que separa `C` de `C/E` (ADR-0014, bloco 4). Os trechos usam
    // os mesmos limites dos acordes, para a inversão ser comparável.
    let baixo = baixo::extrair(spectro, audio.taxa, Some(audio));
    // Energia da banda do baixo, relativa à mediana da música: é o que separa
    // "não há baixo tocando" de "há baixo e não consegui resolver". Nem toda
    // introdução tem grave, e nem sempre o baixo fala — abster ali é acerto.
    let banda_baixo = spectro.energia_banda(audio.taxa, 40.0, 250.0);
    let mut ordenada = banda_baixo.clone();
    ordenada.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
    let mediana_banda = ordenada.get(ordenada.len() / 2).copied().unwrap_or(0.0);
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
    let linha_baixo = baixo.linha_com_espectro(Some((spectro, audio.taxa)));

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
    if let Some(tom) = fundida.as_ref() {
        let grafia = chords::Grafia {
            tom: tom.tom.tonica,
            menor: tom.tom.menor,
            pratica: true,
            acidentes: opts.acidentes,
        };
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
