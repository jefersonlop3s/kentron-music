//! **Teste** (não é produto): música → stems → partitura de quatro partes.
//!
//! Voz e guitarra (melodia, uma nota por vez), solo (a linha aguda que sobra
//! no stem `other`), harmonia (um acorde por compasso, das notas de teclados e
//! violão e da nota do baixo) e baixo, em MusicXML. Junto saem WAVs para conferir
//! de ouvido: stem à esquerda, o que foi lido à direita.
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

use mir_engine::cifra_harmonica::{self as harmonia_do_motor, Entrada, Ouvido, primeiro_tempo};
use mir_engine::pitch_polifonico::{self, Limiares, NotaPolifonica, decodificar_com, inferir};
use mir_engine::{Opts, decode, stems_onnx, wav};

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
    /// Guitarra e baixo usam clave com o 8 embaixo: escrevem-se uma oitava acima
    /// do que soam. O `<pitch>` do MusicXML continua sendo a altura que soa.
    oitava_abaixo: bool,
    /// Instrumento General MIDI (1 a 128) com que o editor toca a parte.
    timbre: u8,
    /// Altura repetida em notas encostadas é ligada, e não tocada de novo.
    sustenta: bool,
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

/// Alturas que o leitor do solo observa: de Sol 5 a Dó 7.
const SOLO_GRAVE: u8 = 79;
const SOLO_ALTURAS: usize = 18;

/// Melodia aguda e fraca por cima de um acorde parado (a "flauta" do teclado).
/// Mede a força de cada altura a cada 60 ms. O registro e os limiares foram
/// ajustados em uma música.
fn solo_agudo(stem: &Path) -> Result<Vec<NotaPolifonica>, String> {
    let audio = decode::abrir(stem)?;
    let taxa = audio.taxa as f32;
    let passo = (0.06 * taxa) as usize;
    let janela: Vec<f32> = (0..(0.16 * taxa) as usize)
        .map(|i| 0.5 - 0.5 * (std::f32::consts::TAU * i as f32 / (0.16 * taxa)).cos())
        .collect();
    let mut quadros: Vec<[f32; SOLO_ALTURAS]> = Vec::new();
    let mut trecho = vec![0.0f32; janela.len()];
    for inicio in (0..audio.amostras.len().saturating_sub(janela.len())).step_by(passo) {
        for (i, v) in trecho.iter_mut().enumerate() {
            *v = audio.amostras[inicio + i] * janela[i];
        }
        let mut quadro = [0.0f32; SOLO_ALTURAS];
        for (altura, forca) in quadro.iter_mut().enumerate() {
            // Goertzel na frequência da nota.
            let midi = f32::from(SOLO_GRAVE) + altura as f32;
            let f = 440.0 * 2f32.powf((midi - 69.0) / 12.0);
            let k = 2.0 * (std::f64::consts::TAU * f64::from(f / taxa)).cos();
            let (mut s1, mut s2) = (0.0f64, 0.0f64);
            for &v in &trecho {
                (s1, s2) = (f64::from(v) + k * s1 - s2, s1);
            }
            *forca = (s1 * s1 + s2 * s2 - k * s1 * s2).max(0.0).sqrt() as f32;
        }
        quadros.push(quadro);
    }
    Ok(notas_do_solo(&quadros, passo as f32 / taxa, 0.08))
}

/// Uma nota por ataque: as anteriores continuam soando por baixo, então vale a
/// altura que acabou de subir, e não a mais forte.
fn notas_do_solo(
    quadros: &[[f32; SOLO_ALTURAS]],
    passo_s: f32,
    atraso_s: f32,
) -> Vec<NotaPolifonica> {
    let maximo = quadros.iter().flatten().copied().fold(0.0, f32::max);
    let piso = 0.1 * maximo;
    // (quadro, força, altura)
    let mut ataques: Vec<(usize, f32, usize)> = Vec::new();
    for altura in 0..SOLO_ALTURAS {
        for f in 3..quadros.len().saturating_sub(1) {
            let v = quadros[f][altura];
            let antes = (f - 3..f)
                .map(|g| quadros[g][altura])
                .fold(f32::MAX, f32::min);
            // Pico no tempo e na altura: o semitom vizinho é vazamento.
            let pico = v >= quadros[f - 1][altura]
                && v >= quadros[f + 1][altura]
                && (altura == 0 || v >= quadros[f][altura - 1])
                && (altura + 1 == SOLO_ALTURAS || v >= quadros[f][altura + 1]);
            if pico && v >= piso && v >= 2.0 * antes {
                let mut inicio = f;
                while inicio > f - 3 && quadros[inicio - 1][altura] > 0.5 * v {
                    inicio -= 1;
                }
                ataques.push((inicio, v, altura));
            }
        }
    }
    ataques.sort_by_key(|a| a.0);
    let mut unicos: Vec<(usize, f32, usize)> = Vec::new();
    for a in ataques {
        match unicos.last_mut() {
            Some(u) if a.0 - u.0 <= 1 => {
                if a.1 > u.1 {
                    *u = a;
                }
            }
            Some(u) if u.2 == a.2 && a.0 - u.0 < 4 => {}
            _ => unicos.push(a),
        }
    }
    unicos
        .iter()
        .enumerate()
        .map(|(i, &(inicio, forca, altura))| {
            let limite = unicos.get(i + 1).map_or(quadros.len(), |u| u.0);
            // A nota acaba no ataque seguinte ou quando some.
            let fim = (inicio + 4..limite)
                .find(|&g| quadros[g][altura] < 0.25 * forca)
                .unwrap_or(limite);
            NotaPolifonica {
                inicio_s: inicio as f32 * passo_s + atraso_s,
                fim_s: fim as f32 * passo_s + atraso_s,
                midi: SOLO_GRAVE + altura as u8,
                amplitude: forca,
                ataque: 0.0,
                pico: 0.0,
                preenchimento: 0.0,
            }
        })
        .collect()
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

/// Ataques de dedo ou palheta: saltos da energia do sinal derivado, que
/// realça o transiente. Limiar e espaçamento foram ajustados em uma música.
fn ataques(amostras: &[f32], taxa: u32) -> Vec<f32> {
    let passo = (taxa as usize / 200).max(1); // 5 ms
    let quadros: Vec<f32> = amostras
        .windows(2)
        .map(|w| (w[1] - w[0]) * (w[1] - w[0]))
        .collect::<Vec<_>>()
        .chunks(passo)
        .map(|c| c.iter().sum())
        .collect();
    let energia: Vec<f32> = (0..quadros.len())
        .map(|i| {
            let janela = &quadros[i.saturating_sub(2)..(i + 3).min(quadros.len())];
            (1e-6 + janela.iter().sum::<f32>()).ln()
        })
        .collect();
    let salto: Vec<f32> = (0..energia.len())
        .map(|i| {
            if i < 4 {
                0.0
            } else {
                (energia[i] - energia[i - 4]).max(0.0)
            }
        })
        .collect();
    let mut saida: Vec<f32> = Vec::new();
    for i in 3..salto.len().saturating_sub(3) {
        let pico = salto[i - 3..=i + 3].iter().all(|&v| v <= salto[i]);
        let t = ((i - 2) * passo) as f32 / taxa as f32;
        if pico && salto[i] > 0.4 && saida.last().is_none_or(|&a| t - a >= 0.17) {
            saida.push(t);
        }
    }
    saida
}

/// Parte cada nota nos ataques que caem dentro dela: o leitor de linha junta
/// numa só as notas repetidas.
fn dividir_nos_ataques(notas: &[NotaPolifonica], ataques: &[f32]) -> Vec<NotaPolifonica> {
    let mut saida = Vec::new();
    for n in notas {
        let mut cortes = vec![n.inicio_s];
        for &a in ataques {
            if a > cortes[cortes.len() - 1] + 0.15 && a < n.fim_s - 0.08 {
                cortes.push(a);
            }
        }
        for (i, &inicio_s) in cortes.iter().enumerate() {
            let mut parte = n.clone();
            parte.inicio_s = inicio_s;
            parte.fim_s = cortes.get(i + 1).copied().unwrap_or(n.fim_s);
            saida.push(parte);
        }
    }
    saida
}

/// Quanto deslocar a grade para os ataques caírem nas semicolcheias (média
/// circular, menos de meia semicolcheia).
fn ajuste_de_fase(inicio_s: f32, tick_s: f32, ataques: &[f32]) -> f32 {
    let (mut x, mut y) = (0.0f32, 0.0f32);
    for &t in ataques {
        let angulo = std::f32::consts::TAU * (t - inicio_s) / tick_s;
        x += angulo.cos();
        y += angulo.sin();
    }
    if ataques.len() < 8 {
        return 0.0;
    }
    y.atan2(x) / std::f32::consts::TAU * tick_s
}

/// Classe de altura da fundamental e o sufixo de um nome de acorde.
fn raiz_e_sufixo(nome: &str) -> Option<(u8, &str)> {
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
    Some(((base + alteracao).rem_euclid(12) as u8, sufixo))
}

/// Em quais compassos há canto: o volume do stem vocal abaixo de 500 Hz (acima
/// disso o próprio solo vaza para ele) a menos de 10 dB dos trechos fortes.
fn compassos_cantados(voz: &[f32], taxa: u32, grade: &Grade) -> Vec<bool> {
    let a = 1.0 - (-std::f32::consts::TAU * 500.0 / taxa as f32).exp();
    let (mut y1, mut y2) = (0.0f32, 0.0f32);
    let graves: Vec<f32> = voz
        .iter()
        .map(|&v| {
            y1 += a * (v - y1);
            y2 += a * (y1 - y2);
            y2 * y2
        })
        .collect();
    let compasso_s = grade.tick_s * grade.ticks_compasso as f32;
    let amostra = |c: u32| {
        let t = grade.inicio_s + c as f32 * compasso_s;
        ((t.max(0.0) * taxa as f32) as usize).min(graves.len())
    };
    let energia: Vec<f32> = (0..grade.compassos)
        .map(|c| {
            let trecho = &graves[amostra(c)..amostra(c + 1)];
            trecho.iter().sum::<f32>() / trecho.len().max(1) as f32
        })
        .collect();
    let mut ordem = energia.clone();
    ordem.sort_by(f32::total_cmp);
    let forte = ordem.get(ordem.len() * 9 / 10).copied().unwrap_or(0.0);
    energia.iter().map(|&e| e > 0.1 * forte).collect()
}

/// O solo só é escrito onde ninguém canta, em trechos de dois compassos ou
/// mais, e dentro das notas do tom: sob a voz, o `other` é um pad espalhado que
/// o leitor confunde com melodia.
fn so_onde_nao_se_canta(
    solo: Vec<Nota>,
    cantados: &[bool],
    ticks_compasso: u32,
    quintas: i8,
) -> Vec<Nota> {
    let canta = |c: usize| cantados.get(c).copied().unwrap_or(true);
    let tonica = i32::from(quintas) * 7;
    solo.into_iter()
        .filter(|n| {
            let c = (n.inicio / ticks_compasso) as usize;
            let vizinho_calado = !canta(c + 1) || c > 0 && !canta(c - 1);
            let no_tom = n
                .midis
                .iter()
                .all(|&m| [0, 2, 4, 5, 7, 9, 11].contains(&(i32::from(m) - tonica).rem_euclid(12)));
            !canta(c) && vizinho_calado && no_tom
        })
        .collect()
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

/// As notas de um acorde dentro de uma oitava fixa (Si bemol 3 a Lá 4): o que
/// dois acordes têm em comum fica na mesma altura e se sustenta.
fn notas_do_acorde(nome: &str) -> Option<Vec<u8>> {
    let (classe, sufixo) = raiz_e_sufixo(nome)?;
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
    let mut notas: Vec<u8> = intervalos
        .iter()
        .map(|i| 58 + (classe + i + 12 - 58 % 12) % 12)
        .collect();
    notas.sort_unstable();
    Some(notas)
}

/// Armadura (quintas) do tom lido pelo motor; sem tom, nenhuma.
fn armadura(nome: Option<&str>) -> i8 {
    let Some(nome) = nome else { return 0 };
    let mut letras = nome.chars();
    let base: i8 = match letras.next() {
        Some('F') => -1,
        Some('G') => 1,
        Some('D') => 2,
        Some('A') => 3,
        Some('E') => 4,
        Some('B') => 5,
        _ => 0,
    };
    let resto = letras.as_str();
    let alteracao = match resto.chars().next() {
        Some('#') => 7,
        Some('b') => -7,
        _ => 0,
    };
    let menor = if resto.ends_with('m') { -3 } else { 0 };
    match base + alteracao + menor {
        q if q > 7 => q - 12,
        q if q < -7 => q + 12,
        q => q,
    }
}

/// Passo, alteração e oitava de uma nota na grafia da armadura: das doze
/// posições no ciclo de quintas, as mais próximas do tom.
fn grafia(midi: u8, quintas: i8) -> (char, i8, i8) {
    let grave = i32::from(quintas) - 4;
    let mut posicao = grave + (i32::from(midi % 12) * 7 - grave).rem_euclid(12);
    // Dobrado bemol ou sustenido atrapalha a leitura: vale o nome simples.
    match (posicao + 1).div_euclid(7) {
        ..=-2 => posicao += 12,
        2.. => posicao -= 12,
        _ => {}
    }
    let passo = b"FCGDAEB"[(posicao + 1).rem_euclid(7) as usize] as char;
    let alteracao = (posicao + 1).div_euclid(7);
    // A oitava é a da letra: Dó bemol 5 soa como Si 4.
    let oitava = (i32::from(midi) - alteracao).div_euclid(12) - 1;
    (passo, alteracao as i8, oitava as i8)
}

/// Clave de Sol com o 8 embaixo quando deixa a voz mais dentro da pauta.
fn pede_oitava_abaixo(notas: &[Nota]) -> bool {
    let fora = |sobe: i32| -> i32 {
        notas
            .iter()
            .flat_map(|n| &n.midis)
            .map(|&m| {
                let escrita = i32::from(m) + sobe;
                (64 - escrita).max(0) + (escrita - 77).max(0)
            })
            .sum()
    };
    fora(12) < fora(0)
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

fn escrever_notas(
    x: &mut String,
    midis: &[u8],
    quintas: i8,
    ticks: u32,
    antes: &[u8],
    depois: &[u8],
) {
    let figuras = figuras(ticks);
    let ultima = figuras.len() - 1;
    for (i, (duracao, tipo, ponto)) in figuras.into_iter().enumerate() {
        let pausa = midis.is_empty();
        for k in 0..midis.len().max(1) {
            let ligada = |lado: &[u8]| midis.get(k).is_some_and(|m| lado.contains(m));
            let chega = !pausa && (i > 0 || ligada(antes));
            let sai = !pausa && (i < ultima || ligada(depois));
            x.push_str("<note>");
            if k > 0 {
                x.push_str("<chord/>");
            }
            if let Some(&midi) = midis.get(k) {
                let (passo, alter, oitava) = grafia(midi, quintas);
                let _ = write!(x, "<pitch><step>{passo}</step>");
                if alter != 0 {
                    let _ = write!(x, "<alter>{alter}</alter>");
                }
                let _ = write!(x, "<octave>{oitava}</octave></pitch>");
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
    quintas: i8,
) -> String {
    let mut x = String::from(
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<score-partwise version=\"3.1\">\n<part-list>\n",
    );
    for (i, p) in partes.iter().enumerate() {
        let _ = writeln!(
            x,
            "<score-part id=\"P{n}\"><part-name>{nome}</part-name><score-instrument id=\"P{n}-I1\"><instrument-name>{nome}</instrument-name></score-instrument><midi-instrument id=\"P{n}-I1\"><midi-program>{}</midi-program></midi-instrument></score-part>",
            p.timbre,
            n = i + 1,
            nome = p.nome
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
                    "<attributes><divisions>{POR_SEMINIMA}</divisions><key><fifths>{quintas}</fifths></key><time><beats>{}</beats><beat-type>{}</beat-type></time><clef><sign>{}</sign><line>{}</line>",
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
            for (k, n) in p.notas.iter().enumerate() {
                if n.inicio >= ate || n.fim <= de {
                    continue;
                }
                let (a, b) = (n.inicio.max(de), n.fim.min(ate));
                if a > cursor {
                    escrever_notas(&mut x, &[], quintas, a - cursor, &[], &[]);
                }
                // Liga o que foi partido pela barra e, na parte sustentada, a
                // altura que a nota encostada repete.
                let vizinha = |v: Option<&Nota>| match v {
                    Some(v) if p.sustenta && (v.fim == n.inicio || v.inicio == n.fim) => {
                        v.midis.clone()
                    }
                    _ => Vec::new(),
                };
                let antes = if n.inicio < a {
                    n.midis.clone()
                } else {
                    vizinha(k.checked_sub(1).and_then(|i| p.notas.get(i)))
                };
                let depois = if n.fim > b {
                    n.midis.clone()
                } else {
                    vizinha(p.notas.get(k + 1))
                };
                escrever_notas(&mut x, &n.midis, quintas, b - a, &antes, &depois);
                cursor = b;
            }
            if cursor < ate {
                escrever_notas(&mut x, &[], quintas, ate - cursor, &[], &[]);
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
    let duracao = audio.amostras.len() as f32 / audio.taxa as f32;

    let stems = saida.join("stems");
    if !["vocals", "guitar", "bass", "other", "piano"]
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

    eprintln!("lendo baixo…");
    let arquivo_baixo = stems.join("bass.wav");
    let grave = decode::abrir(&arquivo_baixo)?;
    let baixo = dividir_nos_ataques(
        &linha_do_baixo(&arquivo_baixo)?,
        &ataques(&grave.amostras, grave.taxa),
    );

    // Andamento: o período do compasso é mais preciso que o `tempo.bpm`.
    let bpm = match valor("--bpm") {
        Some(texto) => texto.parse::<f32>().map_err(|e| format!("--bpm: {e}"))?,
        None if metro.1 == 4 && lido.periodo_s > 0.0 => 60.0 / lido.periodo_s,
        None => relatorio.tempo.bpm,
    };
    if !(bpm.is_finite() && bpm > 0.0) {
        return Err("sem andamento: informe --bpm".to_owned());
    }
    let ticks_compasso = u32::from(metro.0) * 4 * POR_SEMINIMA / u32::from(metro.1);
    let batida_s = 60.0 / bpm;
    let tick_s = batida_s / POR_SEMINIMA as f32;

    let mut primeiro = lido.inicio_s.max(0.0);
    if metro.1 == 4 {
        let mut trocas: Vec<f32> = baixo
            .windows(2)
            .filter(|w| w[0].midi != w[1].midi)
            .map(|w| w[1].inicio_s)
            .collect();
        if trocas.len() < 8 {
            trocas = relatorio.chords.iter().map(|c| c.inicio_s).collect();
        }
        match primeiro_tempo(primeiro, batida_s, metro.0, &trocas) {
            Some(novo) => primeiro = novo,
            None => eprintln!("o baixo não decide o primeiro tempo: vale o do motor"),
        }
    }
    let entradas: Vec<f32> = baixo.iter().map(|n| n.inicio_s).collect();
    primeiro += ajuste_de_fase(primeiro, tick_s, &entradas);
    // Recua compassos inteiros até onde o som começa: a introdução entra, e o
    // compasso 1 não é um compasso de silêncio antes da música.
    let compasso_s = tick_s * ticks_compasso as f32;
    let som_s = audio
        .amostras
        .iter()
        .position(|a| a.abs() > 0.01)
        .map_or(0.0, |i| i as f32 / audio.taxa as f32);
    let inicio_s = primeiro - ((primeiro - som_s) / compasso_s).ceil().max(0.0) * compasso_s;
    let grade = Grade {
        inicio_s,
        tick_s,
        ticks_compasso,
        compassos: (((duracao - inicio_s) / compasso_s).ceil() as u32).max(1),
    };
    let tom = relatorio.tonalidade.nome.as_deref();
    eprintln!(
        "compasso {}/{}, {bpm:.2} BPM, primeiro compasso em {:.2} s, tom {}",
        metro.0,
        metro.1,
        inicio_s,
        tom.unwrap_or("indeterminado")
    );

    eprintln!("lendo os teclados e o violão…");
    let mut soltas = Vec::new();
    for stem in ["other", "piano", "guitar"] {
        let arquivo = stems.join(format!("{stem}.wav"));
        soltas.extend(harmonia_do_motor::notas_do_audio(
            &decode::abrir(&arquivo)?,
            &peso_notas,
        )?);
    }

    let quintas = armadura(tom);
    let mut harmonia: Vec<Nota> = Vec::new();
    let mut cifras = Vec::new();
    // O acorde de cada compasso é a regra do motor, a mesma da cifra do app.
    let graves: Vec<harmonia_do_motor::Nota> = baixo
        .iter()
        .map(|n| harmonia_do_motor::Nota {
            inicio_s: n.inicio_s,
            fim_s: n.fim_s,
            midi: n.midi,
            forca: n.amplitude,
        })
        .collect();
    let ouvidos: Vec<Ouvido> = relatorio
        .chords
        .iter()
        .map(|c| Ouvido {
            inicio_s: c.inicio_s,
            fim_s: c.fim_s,
            nome: &c.acorde,
        })
        .collect();
    let tom_fundido = relatorio.fundida.as_ref().map(|f| f.nome.as_str()).or(tom);
    let revisao = harmonia_do_motor::rever(&Entrada {
        soltas: &soltas,
        baixo: &graves,
        ouvidos: &ouvidos,
        tom: tom_fundido,
        grade: harmonia_do_motor::Grade {
            inicio_s: grade.inicio_s,
            compasso_s,
            batidas: metro.0,
        },
        duracao_s: duracao,
    });
    let grafia_do_tom = harmonia_do_motor::grafia(tom_fundido, Default::default());
    for c in 0..grade.compassos {
        // O primeiro compasso pode começar antes do áudio: vale o trecho que soa.
        let de = grade.inicio_s + c as f32 * compasso_s;
        let meio = (de.max(0.0) + de + compasso_s) / 2.0;
        let Some(acorde) = revisao
            .acordes
            .iter()
            .find(|a| meio >= a.inicio_s && meio < a.fim_s)
            .map(|a| a.nome(grafia_do_tom))
        else {
            continue;
        };
        let inicio = c * ticks_compasso;
        if let Some(midis) = notas_do_acorde(&acorde) {
            harmonia.push(Nota {
                inicio,
                fim: inicio + ticks_compasso,
                midis,
            });
        }
        // A cifra aparece onde o acorde muda.
        if cifras.last().is_none_or(|(_, a)| *a != acorde) {
            cifras.push((inicio, acorde));
        }
    }

    let ler = |stem: &str, nome: &str| {
        if stem != "bass" {
            eprintln!("lendo {nome}…");
        }
        let arquivo = stems.join(format!("{stem}.wav"));
        let lidas = match stem {
            "bass" => baixo.clone(),
            "other" => solo_agudo(&arquivo)?,
            _ => melodia(&arquivo, &peso_notas)?,
        };
        let conferir = saida.join(format!("conferir-{nome}.wav"));
        na_grade(&arquivo, lidas, &grade, &conferir)
    };
    let voz = ler("vocals", "voz")?;
    let vocais = decode::abrir(&stems.join("vocals.wav"))?;
    let cantados = compassos_cantados(&vocais.amostras, vocais.taxa, &grade);
    let flauta = so_onde_nao_se_canta(ler("other", "solo")?, &cantados, ticks_compasso, quintas);
    let partes = [
        Parte {
            nome: "Voz",
            clave: ("G", 2),
            oitava_abaixo: pede_oitava_abaixo(&voz),
            timbre: 54,
            sustenta: false,
            notas: voz,
        },
        Parte {
            nome: "Guitarra",
            clave: ("G", 2),
            oitava_abaixo: true,
            timbre: 28,
            sustenta: false,
            notas: ler("guitar", "guitarra")?,
        },
        Parte {
            nome: "Solo",
            clave: ("G", 2),
            oitava_abaixo: false,
            timbre: 74,
            sustenta: false,
            notas: flauta,
        },
        Parte {
            nome: "Harmonia",
            clave: ("G", 2),
            oitava_abaixo: false,
            timbre: 90,
            sustenta: true,
            notas: harmonia,
        },
        Parte {
            nome: "Baixo",
            clave: ("F", 4),
            oitava_abaixo: true,
            timbre: 34,
            sustenta: false,
            notas: ler("bass", "baixo")?,
        },
    ];
    let arquivo = saida.join("partitura.musicxml");
    std::fs::write(
        &arquivo,
        musicxml(&partes, &cifras, &grade, metro, bpm, quintas),
    )
    .map_err(|e| e.to_string())?;
    for p in &partes {
        println!("{}: {} notas/acordes", p.nome, p.notas.len());
    }
    println!("partitura: {}", arquivo.display());
    Ok(())
}

#[cfg(test)]
mod testes {
    use super::{
        Nota, NotaPolifonica, SOLO_ALTURAS, armadura, ataques, dividir_nos_ataques, grafia,
        notas_do_acorde, notas_do_solo, so_onde_nao_se_canta,
    };

    fn nota(inicio_s: f32, fim_s: f32, midi: u8) -> NotaPolifonica {
        NotaPolifonica {
            inicio_s,
            fim_s,
            midi,
            amplitude: 1.0,
            ataque: 0.0,
            pico: 0.0,
            preenchimento: 0.0,
        }
    }

    #[test]
    fn a_nota_repetida_e_partida_nos_ataques() {
        let taxa = 8_000u32;
        // Duas palhetadas: silêncio, tom, cai, tom de novo.
        let sinal: Vec<f32> = (0..taxa)
            .map(|i| {
                let t = i as f32 / taxa as f32;
                let forte = (0.2..0.45).contains(&t) || t >= 0.6;
                let volume = if forte { 0.5 } else { 0.001 };
                volume * (std::f32::consts::TAU * 220.0 * t).sin()
            })
            .collect();
        let achados = ataques(&sinal, taxa);
        assert_eq!(achados.len(), 2, "{achados:?}");
        let partes = dividir_nos_ataques(&[nota(0.2, 0.9, 34)], &achados);
        assert_eq!(partes.len(), 2);
        assert!((partes[1].inicio_s - 0.6).abs() < 0.03);
    }

    #[test]
    fn o_que_dois_acordes_tem_em_comum_fica_na_mesma_altura() {
        let db = notas_do_acorde("Db").unwrap();
        let bbm = notas_do_acorde("Bbm").unwrap();
        assert_eq!(db.iter().filter(|m| bbm.contains(m)).count(), 2);
    }

    #[test]
    fn no_solo_vale_a_altura_que_acabou_de_subir() {
        // A primeira nota continua forte quando a segunda ataca.
        let mut quadros = vec![[0.0f32; SOLO_ALTURAS]; 16];
        for (f, q) in quadros.iter_mut().enumerate() {
            if f >= 4 {
                q[6] = if f == 4 { 1.0 } else { 0.9 };
            }
            if f >= 9 {
                q[8] = if f == 9 { 0.6 } else { 0.5 };
            }
        }
        let alturas: Vec<u8> = notas_do_solo(&quadros, 0.06, 0.0)
            .iter()
            .map(|n| n.midi)
            .collect();
        assert_eq!(alturas, [85, 87]);
    }

    #[test]
    fn o_solo_so_entra_onde_ninguem_canta() {
        let em = |compasso: u32, midi: u8| Nota {
            inicio: compasso * 16,
            fim: compasso * 16 + 8,
            midis: vec![midi],
        };
        let cantados = [false, false, true, false, false, true, false, true];
        let solo = vec![
            em(0, 85),
            em(1, 87),
            em(2, 85),
            em(3, 85),
            em(4, 83),
            em(6, 85),
        ];
        let ficam: Vec<u32> = so_onde_nao_se_canta(solo, &cantados, 16, -5)
            .iter()
            .map(|n| n.inicio / 16)
            .collect();
        // Saem o compasso cantado (2), a nota fora do tom (4) e o respiro de um
        // compasso só (6).
        assert_eq!(ficam, [0, 1, 3]);
    }

    #[test]
    fn a_grafia_segue_a_armadura() {
        assert_eq!(armadura(Some("Gb")), -6);
        assert_eq!(armadura(Some("Bbm")), -5);
        assert_eq!(armadura(Some("F#m")), 3);
        assert_eq!(armadura(None), 0);
        // Si em Sol bemol é Dó bemol, na oitava de cima.
        assert_eq!(grafia(71, -6), ('C', -1, 5));
        assert_eq!(grafia(61, -6), ('D', -1, 4));
        assert_eq!(grafia(61, 2), ('C', 1, 4));
        assert_eq!(grafia(60, 0), ('C', 0, 4));
        assert_eq!(grafia(69, -5), ('A', 0, 4));
    }
}
