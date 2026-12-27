//! A partitura da banda, lida dos stems (ADR-0074): voz, guitarra, solo,
//! arranjo, harmonia, baixo e bateria, em MusicXML.
//!
//! Quem chama já separou os stems e traz o peso do leitor de notas. Sem certeza
//! do compasso e sem escolha do músico, devolve [`Falha::CompassoIncerto`].

mod agudo;
mod bateria;
mod escrita;
mod leitura;
mod trechos;

use std::path::Path;

pub use trechos::Origem;

use crate::cifra_harmonica::{self as harmonia, Entrada, Ouvido, primeiro_tempo};
use crate::pitch_polifonico::{Limiares, NotaPolifonica, decodificar_com, inferir};
use crate::wav::Audio;
use crate::{Opts, decode, wav};
use trechos::Candidato;

/// Ticks por semínima: a grade é de semicolcheias.
const POR_SEMINIMA: u32 = 4;

/// Os stems que a leitura abre.
pub const STEMS_LIDOS: [&str; 6] = ["vocals", "guitar", "bass", "other", "piano", "drums"];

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
    percussao: bool,
    notas: Vec<Nota>,
}

#[derive(Clone, Copy)]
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

    fn compasso_s(&self) -> f32 {
        self.tick_s * self.ticks_compasso as f32
    }
}

/// O que se pede.
pub struct Pedido<'a> {
    pub musica: &'a Path,
    /// A pasta com um WAV por stem ([`STEMS_LIDOS`]).
    pub stems: &'a Path,
    /// O peso do Basic Pitch.
    pub peso_notas: &'a Path,
    /// Numerador e denominador escolhidos pelo músico.
    pub compasso: Option<(u8, u8)>,
    pub bpm: Option<f32>,
    /// Onde gravar os WAVs de conferência (stem à esquerda, o lido à direita).
    pub conferir: Option<&'a Path>,
}

/// Um trecho sem canto e quem o conduz.
#[derive(Debug, Clone)]
pub struct Secao {
    /// O primeiro compasso, contado de 1.
    pub compasso: u32,
    pub compassos: u32,
    pub rotulo: &'static str,
    pub solo: Option<Origem>,
    pub arranjo: Option<Origem>,
}

/// A partitura pronta.
#[derive(Debug)]
pub struct Saida {
    pub musicxml: String,
    pub compasso: (u8, u8),
    pub bpm: f32,
    /// O segundo da gravação em que o primeiro compasso começa.
    pub inicio_s: f32,
    pub tom: Option<String>,
    /// Nome de cada parte e quantas notas ou acordes ela tem.
    pub partes: Vec<(&'static str, usize)>,
    pub secoes: Vec<Secao>,
}

/// Por que não há partitura.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Falha {
    /// O motor não tem certeza do compasso: o músico escolhe.
    CompassoIncerto,
    Outra(String),
}

impl From<String> for Falha {
    fn from(erro: String) -> Self {
        Self::Outra(erro)
    }
}

impl std::fmt::Display for Falha {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Self::CompassoIncerto => f.write_str("o motor não tem certeza do compasso"),
            Self::Outra(erro) => f.write_str(erro),
        }
    }
}

/// Grava o WAV de conferência: o stem à esquerda, as notas lidas à direita.
fn gravar_conferencia(
    audio: &Audio,
    lidas: &[NotaPolifonica],
    destino: &Path,
) -> Result<(), String> {
    let taxa = audio.taxa as f32;
    let mut sintese = vec![0.0f32; audio.amostras.len()];
    for n in lidas {
        let f = 440.0 * 2f32.powf((f32::from(n.midi) - 69.0) / 12.0);
        let i0 = (n.inicio_s * taxa) as usize;
        let i1 = ((n.fim_s * taxa) as usize).min(sintese.len());
        for (i, amostra) in sintese.iter_mut().enumerate().take(i1).skip(i0) {
            let rampa = (i - i0).min(i1 - i) as f32 / (0.01 * taxa);
            let fase = std::f32::consts::TAU * f * (i - i0) as f32 / taxa;
            *amostra = 0.25 * rampa.min(1.0) * fase.sin();
        }
    }
    let mut par = audio.clone();
    par.amostras = audio
        .amostras
        .iter()
        .zip(&sintese)
        .flat_map(|(o, s)| [*o, *s])
        .collect();
    par.canais = 2;
    wav::escrever(&par, destino)
}

/// O volume (RMS) do stem em cada compasso.
fn volume_por_compasso(audio: &Audio, grade: &Grade) -> Vec<f32> {
    let amostra = |c: u32| {
        let t = grade.inicio_s + c as f32 * grade.compasso_s();
        ((t.max(0.0) * audio.taxa as f32) as usize).min(audio.amostras.len())
    };
    (0..grade.compassos)
        .map(|c| {
            let trecho = &audio.amostras[amostra(c)..amostra(c + 1)];
            (trecho.iter().map(|v| v * v).sum::<f32>() / trecho.len().max(1) as f32).sqrt()
        })
        .collect()
}

/// Lê os stems e escreve a partitura.
///
/// # Errors
///
/// [`Falha::CompassoIncerto`] quando é preciso escolher o compasso; as demais
/// dizem o que faltou (stem, peso, andamento ou áudio ilegível).
pub fn gerar(pedido: &Pedido, progresso: &dyn Fn(&str)) -> Result<Saida, Falha> {
    let stem = |nome: &str| pedido.stems.join(format!("{nome}.wav"));
    if let Some(falta) = STEMS_LIDOS.iter().find(|n| !stem(n).is_file()) {
        return Err(Falha::Outra(format!("falta o stem {falta}")));
    }
    let peso = pedido.peso_notas;
    if !peso.is_file() {
        return Err(Falha::Outra("falta o peso do leitor de notas".to_owned()));
    }

    progresso("analisando a mixagem");
    let audio = decode::abrir(pedido.musica)?;
    let relatorio = crate::analyze(&audio, &Opts::default());
    let lido = &relatorio.compasso;
    let metro = match pedido.compasso {
        Some(metro) => metro,
        None if lido.grade_confiavel() && lido.batidas_por_compasso > 0 => {
            (lido.batidas_por_compasso, 4)
        }
        None => return Err(Falha::CompassoIncerto),
    };
    let duracao = audio.amostras.len() as f32 / audio.taxa as f32;

    progresso("lendo o baixo");
    let grave = decode::abrir(&stem("bass"))?;
    let baixo = leitura::dividir_nos_ataques(
        &leitura::linha_do_baixo(&stem("bass"))?,
        &leitura::ataques(&grave.amostras, grave.taxa),
    );

    // Andamento: o período do compasso é mais preciso que o `tempo.bpm`.
    let bpm = match pedido.bpm {
        Some(bpm) => bpm,
        None if metro.1 == 4 && lido.periodo_s > 0.0 => 60.0 / lido.periodo_s,
        None => relatorio.tempo.bpm,
    };
    if !(bpm.is_finite() && bpm > 0.0) {
        return Err(Falha::Outra("sem andamento: informe o BPM".to_owned()));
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
        // Sem decisão do baixo, vale o primeiro tempo do motor.
        primeiro = primeiro_tempo(primeiro, batida_s, metro.0, &trocas).unwrap_or(primeiro);
    }
    let entradas: Vec<f32> = baixo.iter().map(|n| n.inicio_s).collect();
    primeiro += leitura::ajuste_de_fase(primeiro, tick_s, &entradas);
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
    let tom = relatorio.tonalidade.nome.clone();
    let quintas = escrita::armadura(tom.as_deref());

    progresso("lendo teclados, violão e guitarra");
    let mut soltas = Vec::new();
    for nome in ["other", "piano", "guitar"] {
        soltas.extend(harmonia::notas_do_audio(
            &decode::abrir(&stem(nome))?,
            peso,
        )?);
    }

    // O acorde de cada compasso é a regra do motor, a mesma da cifra do app.
    let graves: Vec<harmonia::Nota> = baixo
        .iter()
        .map(|n| harmonia::Nota {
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
    let tom_fundido = relatorio
        .fundida
        .as_ref()
        .map(|f| f.nome.as_str())
        .or(tom.as_deref());
    let revisao = harmonia::rever(&Entrada {
        soltas: &soltas,
        baixo: &graves,
        ouvidos: &ouvidos,
        tom: tom_fundido,
        grade: harmonia::Grade {
            inicio_s: grade.inicio_s,
            compasso_s,
            batidas: metro.0,
        },
        duracao_s: duracao,
    });
    let grafia_do_tom = harmonia::grafia(tom_fundido, Default::default());
    let mut acordes: Vec<Nota> = Vec::new();
    let mut cifras = Vec::new();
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
        if let Some(midis) = leitura::notas_do_acorde(&acorde) {
            acordes.push(Nota {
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

    let conferir = |audio: &Audio, lidas: &[NotaPolifonica], nome: &str| match pedido.conferir {
        Some(pasta) => {
            gravar_conferencia(audio, lidas, &pasta.join(format!("conferir-{nome}.wav")))
        }
        None => Ok(()),
    };

    // Cada stem melódico: a linha (uma nota por vez) e tudo o que soa.
    let mut candidatos = Vec::new();
    let mut guitarra = Vec::new();
    for (nome, origem) in [
        ("guitar", Origem::Guitarra),
        ("piano", Origem::Piano),
        ("other", Origem::Outros),
    ] {
        progresso(&format!("lendo {}", origem.nome()));
        let som = decode::abrir(&stem(nome))?;
        let lidas = decodificar_com(&inferir(&som, peso)?, &Limiares::medido());
        let linha = leitura::uma_por_vez(lidas.clone());
        let volume = volume_por_compasso(&som, &grade);
        if origem == Origem::Guitarra {
            conferir(&som, &linha, "guitarra")?;
            guitarra = leitura::na_grade(&linha, &grade);
        }
        candidatos.push(Candidato {
            origem,
            linha: leitura::na_grade(&linha, &grade),
            lidas,
            volume: volume.clone(),
        });
        if origem == Origem::Outros {
            let agudo = agudo::solo_agudo(&stem(nome))?;
            conferir(&som, &agudo, "solo")?;
            candidatos.push(Candidato {
                origem: Origem::OutrosAgudo,
                linha: leitura::na_grade(&agudo, &grade),
                lidas: agudo,
                volume,
            });
        }
    }
    conferir(&grave, &baixo, "baixo")?;
    let linha_grave = leitura::na_grade(&baixo, &grade);
    candidatos.push(Candidato {
        origem: Origem::Baixo,
        linha: linha_grave.clone(),
        lidas: baixo.clone(),
        volume: volume_por_compasso(&grave, &grade),
    });

    progresso("lendo a voz");
    let vocais = decode::abrir(&stem("vocals"))?;
    let cantados = leitura::compassos_cantados(&vocais.amostras, vocais.taxa, &grade);
    let lidas = leitura::uma_por_vez(decodificar_com(
        &inferir(&vocais, peso)?,
        &Limiares::medido(),
    ));
    conferir(&vocais, &lidas, "voz")?;
    // Onde ninguém canta, o que o stem vocal traz é vazamento.
    let voz: Vec<Nota> = leitura::na_grade(&lidas, &grade)
        .into_iter()
        .filter(|n| cantados.get((n.inicio / ticks_compasso) as usize) == Some(&true))
        .collect();

    progresso("separando introdução e solos");
    let golpes = bateria::golpes(&decode::abrir(&stem("drums"))?, &grade);
    let (mut solo, mut arranjo, mut percussao) = (Vec::new(), Vec::new(), Vec::new());
    let mut secoes = Vec::new();
    let mut marcas: Vec<(u32, String)> = Vec::new();
    for trecho in trechos::sem_canto(&cantados) {
        let rotulo = trechos::rotulo(trecho, grade.compassos);
        // Frases vizinhas com o mesmo solista e o mesmo arranjo são uma seção.
        let mut partes_do_trecho: Vec<Secao> = Vec::new();
        let de = trechos::entrada(&candidatos, trecho, ticks_compasso);
        if de > trecho.de {
            partes_do_trecho.push(Secao {
                compasso: trecho.de + 1,
                compassos: de - trecho.de,
                rotulo,
                solo: None,
                arranjo: None,
            });
        }
        for frase in trechos::frases(trechos::Trecho { de, ..trecho }) {
            let (primeiro, segundo) = trechos::escolher(&candidatos, frase, &grade, quintas);
            let origem = |i: Option<usize>, linha: &mut Vec<Nota>| {
                let i = i?;
                linha.extend(trechos::dentro(&candidatos[i].linha, frase, ticks_compasso));
                Some(candidatos[i].origem)
            };
            let secao = Secao {
                compasso: frase.de + 1,
                compassos: frase.ate - frase.de,
                rotulo,
                solo: origem(primeiro, &mut solo),
                arranjo: origem(segundo, &mut arranjo),
            };
            match partes_do_trecho.last_mut() {
                Some(anterior)
                    if anterior.solo == secao.solo && anterior.arranjo == secao.arranjo =>
                {
                    anterior.compassos += secao.compassos;
                }
                _ => partes_do_trecho.push(secao),
            }
        }
        for secao in &partes_do_trecho {
            let marca = match secao.solo {
                Some(quem) => format!("{rotulo} · solo: {}", quem.nome()),
                None => rotulo.to_owned(),
            };
            marcas.push(((secao.compasso - 1) * ticks_compasso, marca));
        }
        secoes.append(&mut partes_do_trecho);
        percussao.extend(trechos::dentro(&golpes, trecho, ticks_compasso));
        if trecho.ate < grade.compassos {
            marcas.push((trecho.ate * ticks_compasso, "Canto".to_owned()));
        }
    }

    let melodica = |nome, timbre, oitava_abaixo, notas| Parte {
        nome,
        clave: ("G", 2),
        oitava_abaixo,
        timbre,
        sustenta: false,
        percussao: false,
        notas,
    };
    let partes = [
        melodica("Voz", 54, escrita::pede_oitava_abaixo(&voz), voz),
        melodica("Guitarra", 28, true, guitarra),
        melodica("Solo", 74, false, solo),
        melodica("Arranjo", 49, false, arranjo),
        Parte {
            sustenta: true,
            ..melodica("Harmonia", 90, false, acordes)
        },
        Parte {
            clave: ("F", 4),
            ..melodica("Baixo", 34, true, linha_grave)
        },
        Parte {
            clave: ("percussion", 0),
            percussao: true,
            ..melodica("Bateria", 1, false, percussao)
        },
    ];
    Ok(Saida {
        musicxml: escrita::musicxml(&partes, &cifras, &grade, metro, bpm, quintas, &marcas),
        compasso: metro,
        bpm,
        inicio_s,
        tom,
        partes: partes.iter().map(|p| (p.nome, p.notas.len())).collect(),
        secoes,
    })
}

#[cfg(test)]
mod testes;
