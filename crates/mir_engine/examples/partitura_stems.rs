//! **Teste** (não é produto): música → stems → partitura de quatro partes.
//!
//! Voz e guitarra (melodia, uma nota por vez), harmonia (as notas dos acordes
//! que o motor lê na mixagem, com a cifra em cima) e baixo, em MusicXML. Junto
//! saem WAVs para conferir de ouvido: stem à esquerda, o que foi lido à direita.
//!
//! ```text
//! cargo run --release -p mir_engine --example partitura_stems -- \
//!     "musica.mp3" saida/ [--compasso 4/4] [--bpm 72]
//! ```
//!
//! Sem `--compasso`, vale o do motor quando a grade é confiável; senão ele
//! pergunta. Os stems já gravados em `saida/stems/` são reaproveitados.

use std::fmt::Write as _;
use std::path::Path;

use mir_engine::pitch_polifonico::{self, decodificar_com, inferir, Limiares, NotaPolifonica};
use mir_engine::{decode, stems_onnx, wav, Opts};

/// Ticks por semínima: a grade é de semicolcheias.
const POR_SEMINIMA: u32 = 4;

/// Nota já na grade, em ticks contados do primeiro compasso.
#[derive(Clone)]
struct Nota {
    inicio: u32,
    fim: u32,
    midis: Vec<u8>,
}

struct Parte {
    nome: &'static str,
    clave: (&'static str, u8),
    /// Voz de homem, guitarra e baixo se escrevem uma oitava acima do que soam.
    oitava_abaixo: bool,
    notas: Vec<Nota>,
}

struct Grade {
    inicio_s: f32,
    tick_s: f32,
    ticks_compasso: u32,
    compassos: u32,
}

impl Grade {
    fn tick(&self, segundos: f32) -> u32 {
        let t = ((segundos - self.inicio_s) / self.tick_s).round().max(0.0) as u32;
        t.min(self.ticks_compasso * self.compassos)
    }
}

/// Nas sobreposições fica a nota de maior amplitude; a outra é aparada.
fn uma_por_vez(mut notas: Vec<NotaPolifonica>) -> Vec<NotaPolifonica> {
    notas.sort_by(|a, b| b.amplitude.total_cmp(&a.amplitude));
    let mut ficam: Vec<NotaPolifonica> = Vec::new();
    for mut nota in notas {
        for k in &ficam {
            if nota.inicio_s < k.fim_s && k.inicio_s < nota.fim_s {
                if nota.inicio_s < k.inicio_s {
                    nota.fim_s = k.inicio_s;
                } else {
                    nota.inicio_s = k.fim_s;
                }
            }
        }
        if nota.fim_s - nota.inicio_s >= 0.08 {
            ficam.push(nota);
        }
    }
    ficam.sort_by(|a, b| a.inicio_s.total_cmp(&b.inicio_s));
    ficam
}

/// Voz e guitarra: Basic Pitch, uma nota por vez.
fn melodia(stem: &Path, peso: &Path) -> Result<Vec<NotaPolifonica>, String> {
    let audio = decode::abrir(stem)?;
    let ativacoes = inferir(&audio, peso)?;
    Ok(uma_por_vez(decodificar_com(
        &ativacoes,
        &Limiares::medido(),
    )))
}

/// Baixo: o leitor de linha do próprio motor, que já é o da partitura do app.
fn linha_do_baixo(stem: &Path) -> Result<Vec<NotaPolifonica>, String> {
    let relatorio = mir_engine::analyze(&decode::abrir(stem)?, &Opts::default());
    Ok(relatorio
        .linha_baixo
        .iter()
        .map(|n| NotaPolifonica {
            inicio_s: n.inicio_s,
            fim_s: n.fim_s,
            midi: n.midi,
            amplitude: n.confianca,
            ataque: 0.0,
            pico: 0.0,
            preenchimento: 0.0,
        })
        .collect())
}

/// Grava o WAV de conferência e põe as notas lidas na grade.
fn na_grade(
    stem: &Path,
    lidas: Vec<NotaPolifonica>,
    grade: &Grade,
    conferir: &Path,
) -> Result<Vec<Nota>, String> {
    let mut audio = decode::abrir(stem)?;
    let taxa = audio.taxa as f32;
    let mut sintese = vec![0.0f32; audio.amostras.len()];
    for n in &lidas {
        let f = 440.0 * 2f32.powf((f32::from(n.midi) - 69.0) / 12.0);
        let i0 = (n.inicio_s * taxa) as usize;
        let i1 = ((n.fim_s * taxa) as usize).min(sintese.len());
        for (i, amostra) in sintese.iter_mut().enumerate().take(i1).skip(i0) {
            let rampa = (i - i0).min(i1 - i) as f32 / (0.01 * taxa);
            let fase = std::f32::consts::TAU * f * (i - i0) as f32 / taxa;
            *amostra = 0.25 * rampa.min(1.0) * fase.sin();
        }
    }
    audio.amostras = audio
        .amostras
        .iter()
        .zip(&sintese)
        .flat_map(|(o, s)| [*o, *s])
        .collect();
    audio.canais = 2;
    wav::escrever(&audio, conferir)?;

    let mut notas: Vec<Nota> = Vec::new();
    for n in lidas {
        let inicio = grade
            .tick(n.inicio_s)
            .max(notas.last().map_or(0, |a| a.fim));
        let fim = grade.tick(n.fim_s);
        if fim > inicio {
            notas.push(Nota {
                inicio,
                fim,
                midis: vec![n.midi],
            });
        }
    }
    Ok(notas)
}

/// As notas de um acorde em posição fechada a partir do Dó central.
fn notas_do_acorde(nome: &str) -> Option<Vec<u8>> {
    let corpo = nome.split('/').next()?;
    let mut letras = corpo.chars();
    let base: i8 = match letras.next()? {
        'C' => 0,
        'D' => 2,
        'E' => 4,
        'F' => 5,
        'G' => 7,
        'A' => 9,
        'B' => 11,
        _ => return None,
    };
    let resto = letras.as_str();
    let (alteracao, sufixo) = match resto.chars().next() {
        Some('#') => (1, &resto[1..]),
        Some('b') => (-1, &resto[1..]),
        _ => (0, resto),
    };
    let intervalos: &[u8] = match sufixo {
        "" => &[0, 4, 7],
        "m" => &[0, 3, 7],
        "7" => &[0, 4, 7, 10],
        "m7" => &[0, 3, 7, 10],
        "maj7" | "7M" => &[0, 4, 7, 11],
        "sus4" => &[0, 5, 7],
        "sus2" => &[0, 2, 7],
        "dim" => &[0, 3, 6],
        "5" => &[0, 7],
        "6" => &[0, 4, 7, 9],
        "9" => &[0, 4, 7, 14],
        "m9" => &[0, 3, 7, 14],
        "7(9)" => &[0, 4, 7, 10, 14],
        _ => return None,
    };
    let raiz = (60 + base + alteracao) as u8;
    Some(intervalos.iter().map(|i| raiz + i).collect())
}

/// Quebra uma duração em figuras que existem (com ponto onde cabe).
fn figuras(mut ticks: u32) -> Vec<(u32, &'static str, bool)> {
    const FIGURAS: [(u32, &str, bool); 8] = [
        (16, "whole", false),
        (12, "half", true),
        (8, "half", false),
        (6, "quarter", true),
        (4, "quarter", false),
        (3, "eighth", true),
        (2, "eighth", false),
        (1, "16th", false),
    ];
    let mut saida = Vec::new();
    while ticks > 0 {
        let figura = FIGURAS
            .iter()
            .find(|f| f.0 <= ticks)
            .copied()
            .unwrap_or(FIGURAS[7]);
        ticks -= figura.0;
        saida.push(figura);
    }
    saida
}

fn escrever_notas(x: &mut String, midis: &[u8], oitava: u8, ticks: u32, antes: bool, depois: bool) {
    const PASSOS: [(&str, i8); 12] = [
        ("C", 0),
        ("C", 1),
        ("D", 0),
        ("E", -1),
        ("E", 0),
        ("F", 0),
        ("F", 1),
        ("G", 0),
        ("A", -1),
        ("A", 0),
        ("B", -1),
        ("B", 0),
    ];
    let figuras = figuras(ticks);
    let ultima = figuras.len() - 1;
    for (i, (duracao, tipo, ponto)) in figuras.into_iter().enumerate() {
        let pausa = midis.is_empty();
        let chega = !pausa && (antes || i > 0);
        let sai = !pausa && (depois || i < ultima);
        for k in 0..midis.len().max(1) {
            x.push_str("<note>");
            if k > 0 {
                x.push_str("<chord/>");
            }
            if let Some(&midi) = midis.get(k) {
                let (passo, alter) = PASSOS[usize::from(midi % 12)];
                let _ = write!(x, "<pitch><step>{passo}</step>");
                if alter != 0 {
                    let _ = write!(x, "<alter>{alter}</alter>");
                }
                let _ = write!(x, "<octave>{}</octave></pitch>", midi / 12 - 1 + oitava);
            } else {
                x.push_str("<rest/>");
            }
            let _ = write!(x, "<duration>{duracao}</duration>");
            if chega {
                x.push_str("<tie type=\"stop\"/>");
            }
            if sai {
                x.push_str("<tie type=\"start\"/>");
            }
            let _ = write!(x, "<type>{tipo}</type>");
            if ponto {
                x.push_str("<dot/>");
            }
            if chega || sai {
                x.push_str("<notations>");
                if chega {
                    x.push_str("<tied type=\"stop\"/>");
                }
                if sai {
                    x.push_str("<tied type=\"start\"/>");
                }
                x.push_str("</notations>");
            }
            x.push_str("</note>\n");
        }
    }
}

fn musicxml(
    partes: &[Parte],
    cifras: &[(u32, String)],
    grade: &Grade,
    metro: (u8, u8),
    bpm: f32,
) -> String {
    let mut x = String::from(
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<score-partwise version=\"3.1\">\n<part-list>\n",
    );
    for (i, p) in partes.iter().enumerate() {
        let _ = writeln!(
            x,
            "<score-part id=\"P{}\"><part-name>{}</part-name></score-part>",
            i + 1,
            p.nome
        );
    }
    x.push_str("</part-list>\n");
    for (i, p) in partes.iter().enumerate() {
        let _ = writeln!(x, "<part id=\"P{}\">", i + 1);
        for c in 0..grade.compassos {
            let (de, ate) = (c * grade.ticks_compasso, (c + 1) * grade.ticks_compasso);
            let _ = writeln!(x, "<measure number=\"{}\">", c + 1);
            if c == 0 {
                let _ = write!(
                    x,
                    "<attributes><divisions>{POR_SEMINIMA}</divisions><time><beats>{}</beats><beat-type>{}</beat-type></time><clef><sign>{}</sign><line>{}</line>",
                    metro.0, metro.1, p.clave.0, p.clave.1
                );
                if p.oitava_abaixo {
                    x.push_str("<clef-octave-change>-1</clef-octave-change>");
                }
                x.push_str("</clef></attributes>\n");
                if i == 0 {
                    let _ = writeln!(x, "<direction><sound tempo=\"{bpm:.0}\"/></direction>");
                }
            }
            if p.nome == "Harmonia" {
                for (tick, nome) in cifras.iter().filter(|(t, _)| (de..ate).contains(t)) {
                    let _ = writeln!(
                        x,
                        "<direction placement=\"above\"><direction-type><words>{nome}</words></direction-type><offset>{}</offset></direction>",
                        tick - de
                    );
                }
            }
            let mut cursor = de;
            for n in p.notas.iter().filter(|n| n.inicio < ate && n.fim > de) {
                let (a, b) = (n.inicio.max(de), n.fim.min(ate));
                if a > cursor {
                    escrever_notas(&mut x, &[], 0, a - cursor, false, false);
                }
                let oitava = u8::from(p.oitava_abaixo);
                escrever_notas(&mut x, &n.midis, oitava, b - a, n.inicio < a, n.fim > b);
                cursor = b;
            }
            if cursor < ate {
                escrever_notas(&mut x, &[], 0, ate - cursor, false, false);
            }
            x.push_str("</measure>\n");
        }
        x.push_str("</part>\n");
    }
    x.push_str("</score-partwise>\n");
    x
}

fn perguntar_compasso() -> Result<(u8, u8), String> {
    eprint!("O motor não tem certeza do compasso. Qual é (ex.: 4/4, 3/4, 6/8)? ");
    let mut linha = String::new();
    std::io::stdin()
        .read_line(&mut linha)
        .map_err(|e| e.to_string())?;
    notation_bundle::chordpro::metro_valido(linha.trim())
}

fn main() -> Result<(), String> {
    const USO: &str = "uso: partitura_stems <musica> <pasta-de-saida> [--compasso 4/4] [--bpm 72]";
    let args: Vec<String> = std::env::args().skip(1).collect();
    let [musica, saida, ..] = args.as_slice() else {
        return Err(USO.to_owned());
    };
    let valor = |nome: &str| {
        args.iter()
            .position(|a| a == nome)
            .and_then(|i| args.get(i + 1))
    };
    let (musica, saida) = (Path::new(musica), Path::new(saida));
    let peso_stems = stems_onnx::caminho_padrao();
    let peso_notas = Path::new("models/weights/basic_pitch").join(pitch_polifonico::PESOS_ARQUIVO);
    if !peso_notas.is_file() {
        return Err("falta o peso das notas: rode scripts/baixar-peso-basic-pitch.sh".to_owned());
    }

    let (audio, estereo) = decode::abrir_estereo(musica)?;
    eprintln!("analisando a mixagem…");
    let relatorio = mir_engine::analyze(&audio, &Opts::default());
    let lido = &relatorio.compasso;
    let metro = match valor("--compasso") {
        Some(texto) => notation_bundle::chordpro::metro_valido(texto)?,
        None if lido.grade_confiavel() && lido.batidas_por_compasso > 0 => {
            (lido.batidas_por_compasso, 4)
        }
        None => perguntar_compasso()?,
    };
    let bpm = match valor("--bpm") {
        Some(texto) => texto.parse::<f32>().map_err(|e| format!("--bpm: {e}"))?,
        None => relatorio.tempo.bpm,
    };
    if !(bpm.is_finite() && bpm > 0.0) {
        return Err("sem andamento: informe --bpm".to_owned());
    }
    let ticks_compasso = u32::from(metro.0) * 4 * POR_SEMINIMA / u32::from(metro.1);
    let tick_s = 60.0 / bpm / POR_SEMINIMA as f32;
    let inicio_s = lido.inicio_s.max(0.0);
    let duracao = audio.amostras.len() as f32 / audio.taxa as f32;
    let grade = Grade {
        inicio_s,
        tick_s,
        ticks_compasso,
        compassos: (((duracao - inicio_s) / (tick_s * ticks_compasso as f32)).ceil() as u32).max(1),
    };
    eprintln!(
        "compasso {}/{}, {bpm:.0} BPM, início em {inicio_s:.2} s",
        metro.0, metro.1
    );

    let stems = saida.join("stems");
    if !["vocals", "guitar", "bass"]
        .iter()
        .all(|n| stems.join(format!("{n}.wav")).is_file())
    {
        if !peso_stems.is_file() {
            return Err("falta o peso do separador: rode scripts/baixar-pesos.sh".to_owned());
        }
        eprintln!("separando os stems (demora alguns minutos)…");
        std::fs::create_dir_all(&stems).map_err(|e| e.to_string())?;
        stems_onnx::separar_para_diretorio_estereo(
            &audio,
            estereo.as_deref(),
            &peso_stems,
            &stems,
        )?;
    }

    let mut harmonia: Vec<Nota> = Vec::new();
    let mut cifras = Vec::new();
    for trecho in &relatorio.chords {
        let inicio = grade
            .tick(trecho.inicio_s)
            .max(harmonia.last().map_or(0, |a| a.fim));
        let fim = grade.tick(trecho.fim_s);
        if let (true, Some(midis)) = (fim > inicio, notas_do_acorde(&trecho.acorde)) {
            cifras.push((inicio, trecho.acorde.clone()));
            harmonia.push(Nota { inicio, fim, midis });
        }
    }

    let ler = |stem: &str, nome: &str| {
        eprintln!("lendo {nome}…");
        let arquivo = stems.join(format!("{stem}.wav"));
        let lidas = if stem == "bass" {
            linha_do_baixo(&arquivo)?
        } else {
            melodia(&arquivo, &peso_notas)?
        };
        let conferir = saida.join(format!("conferir-{nome}.wav"));
        na_grade(&arquivo, lidas, &grade, &conferir)
    };
    let partes = [
        Parte {
            nome: "Voz",
            clave: ("G", 2),
            oitava_abaixo: false,
            notas: ler("vocals", "voz")?,
        },
        Parte {
            nome: "Guitarra",
            clave: ("G", 2),
            oitava_abaixo: true,
            notas: ler("guitar", "guitarra")?,
        },
        Parte {
            nome: "Harmonia",
            clave: ("G", 2),
            oitava_abaixo: false,
            notas: harmonia,
        },
        Parte {
            nome: "Baixo",
            clave: ("F", 4),
            oitava_abaixo: true,
            notas: ler("bass", "baixo")?,
        },
    ];
    let arquivo = saida.join("partitura.musicxml");
    std::fs::write(&arquivo, musicxml(&partes, &cifras, &grade, metro, bpm))
        .map_err(|e| e.to_string())?;
    for p in &partes {
        println!("{}: {} notas/acordes", p.nome, p.notas.len());
    }
    println!("partitura: {}", arquivo.display());
    Ok(())
}
