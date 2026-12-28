//! A partitura da banda, lida dos stems (ADR-0074): voz, guitarra, solo,
//! arranjo, harmonia, baixo e bateria, em MusicXML.
//!
//! Quem chama já separou os stems e traz o peso do leitor de notas. Sem certeza
//! do compasso e sem escolha do músico, devolve [`Falha::CompassoIncerto`].

mod agudo;
mod barras;
mod bateria;
mod bend;
mod eco;
mod escrita;
mod fala;
mod leitura;
mod pad;
mod ritmo;
mod trechos;
pub(crate) mod voz;

use std::path::Path;

pub use trechos::Origem;

use crate::cifra_harmonica::{self as harmonia, Entrada, Ouvido, primeiro_tempo};
use crate::pitch_polifonico::{NotaPolifonica, decodificar_com, inferir};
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
    /// O nome curto, que o editor repete em cada sistema.
    sigla: &'static str,
    /// O instrumento no vocabulário do MusicXML (`instrument-sound`).
    som: &'static str,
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
    /// A intensidade em cada ponto em que muda.
    dinamicas: Vec<(u32, &'static str)>,
}

#[derive(Clone, Copy)]
struct Grade<'a> {
    inicio_s: f32,
    tick_s: f32,
    ticks_compasso: u32,
    compassos: u32,
    /// O instante de cada batida a partir do tick zero, quando o rastreador a
    /// ouviu: a grade acompanha o andamento da gravação. Vazio é grade regular.
    tempos: &'a [f32],
    ticks_batida: u32,
}

impl Grade<'_> {
    fn tick(&self, segundos: f32) -> u32 {
        let t = if self.tempos.len() < 2 {
            (segundos - self.inicio_s) / self.tick_s
        } else {
            let depois = self.tempos.partition_point(|&t| t <= segundos);
            match depois {
                0 => (segundos - self.tempos[0]) / self.tick_s,
                d if d == self.tempos.len() => {
                    ((d - 1) as u32 * self.ticks_batida) as f32
                        + (segundos - self.tempos[d - 1]) / self.tick_s
                }
                d => {
                    let (a, b) = (self.tempos[d - 1], self.tempos[d]);
                    let fracao = (segundos - a) / (b - a).max(1.0e-4);
                    ((d - 1) as f32 + fracao) * self.ticks_batida as f32
                }
            }
        };
        (t.round().max(0.0) as u32).min(self.ticks_compasso * self.compassos)
    }

    /// O instante da gravação em que o tick soa.
    fn segundo(&self, tick: u32) -> f32 {
        if self.tempos.len() < 2 {
            return self.inicio_s + tick as f32 * self.tick_s;
        }
        let batida = i64::from(tick / self.ticks_batida);
        let resto = (tick % self.ticks_batida) as f32 / self.ticks_batida as f32;
        let periodo = self.tick_s * self.ticks_batida as f32;
        let a = crate::batidas::instante(self.tempos, periodo, batida);
        let b = crate::batidas::instante(self.tempos, periodo, batida + 1);
        a + resto * (b - a)
    }

    fn compasso_s(&self) -> f32 {
        self.tick_s * self.ticks_compasso as f32
    }
}

/// O que se pede.
pub struct Pedido<'a> {
    pub musica: &'a Path,
    /// O nome da música que a partitura leva; vazio não escreve nenhum.
    pub titulo: &'a str,
    /// A pasta com um WAV por stem ([`STEMS_LIDOS`]).
    pub stems: &'a Path,
    /// O peso do Basic Pitch.
    pub peso_notas: &'a Path,
    /// O peso do rastreador de batidas; sem ele, vale o DSP.
    pub batidas: Option<crate::batidas::PesoDeBatidas>,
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

/// Tira o que começa de `ate` em diante e encurta o que passa dele.
fn parar_em(notas: &mut Vec<Nota>, ate: u32) {
    notas.retain(|n| n.inicio < ate);
    for nota in notas {
        nota.fim = nota.fim.min(ate);
    }
}

/// O volume (RMS) do stem em cada compasso.
fn volume_por_compasso(audio: &Audio, grade: &Grade) -> Vec<f32> {
    let amostra = |c: u32| {
        let t = grade.segundo(c * grade.ticks_compasso);
        ((t.max(0.0) * audio.taxa as f32) as usize).min(audio.amostras.len())
    };
    (0..grade.compassos)
        .map(|c| {
            let trecho = &audio.amostras[amostra(c)..amostra(c + 1)];
            (trecho.iter().map(|v| v * v).sum::<f32>() / trecho.len().max(1) as f32).sqrt()
        })
        .collect()
}

/// No solo, a nota curta fora do tom é vazamento de uma vizinha, e não passagem.
fn do_tom(lidas: Vec<NotaPolifonica>, quintas: i8, curta_s: f32) -> Vec<NotaPolifonica> {
    let tonica = (i32::from(quintas) * 7).rem_euclid(12);
    lidas
        .into_iter()
        .filter(|n| {
            let grau = (i32::from(n.midi) - tonica).rem_euclid(12);
            [0, 2, 4, 5, 7, 9, 11].contains(&grau) || n.fim_s - n.inicio_s > curta_s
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
    let opts = Opts {
        batidas: pedido.batidas.clone(),
        stems: Some(pedido.stems.to_path_buf()),
        ..Opts::default()
    };
    let mut relatorio = crate::analyze(&audio, &opts);
    // O dobro ou a metade do medido é a contagem do músico sobre as mesmas
    // batidas; outro número é uma grade regular nele.
    let bpm_pedido = pedido.bpm.filter(|&bpm| !relatorio.escolher_andamento(bpm));
    let lido = &relatorio.compasso;
    let metro = match pedido.compasso {
        Some(metro) => metro,
        None if lido.grade_confiavel() && lido.batidas_por_compasso > 0 => {
            (lido.batidas_por_compasso, 4)
        }
        None => return Err(Falha::CompassoIncerto),
    };
    // A vinheta do canal depois do fim da música não entra na partitura, nem
    // nas batidas que contam os compassos.
    let fim_da_musica = relatorio.cauda.fim_da_musica().map(|s| s as f32);
    let duracao = fim_da_musica.unwrap_or(audio.amostras.len() as f32 / audio.taxa as f32);

    progresso("lendo o baixo");
    let grave = decode::abrir(&stem("bass"))?;
    let baixo = leitura::dividir_nos_ataques(
        &leitura::linha_do_baixo(&stem("bass"))?,
        &leitura::ataques(&grave.amostras, grave.taxa),
    );

    // Andamento: o período do compasso é mais preciso que o `tempo.bpm`.
    let bpm = match bpm_pedido {
        Some(bpm) => bpm,
        None if metro.1 == 4 && lido.periodo_s > 0.0 => 60.0 / lido.periodo_s,
        None => relatorio.tempo.bpm,
    };
    if !(bpm.is_finite() && bpm > 0.0) {
        return Err(Falha::Outra("sem andamento: informe o BPM".to_owned()));
    }
    // O rastreador treinado já diz onde é o tempo 1 (ADR-0075), quando conta o
    // compasso como o pedido.
    let ouvido =
        !lido.tempos_s.is_empty() && lido.batidas_por_compasso == metro.0 && bpm_pedido.is_none();
    let ticks_compasso = u32::from(metro.0) * 4 * POR_SEMINIMA / u32::from(metro.1);
    let batida_s = 60.0 / bpm;
    let tick_s = batida_s / POR_SEMINIMA as f32;

    let mut primeiro = lido.inicio_s.max(0.0);
    if metro.1 == 4 && !ouvido {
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
    let kit = decode::abrir(&stem("drums"))?;
    if !ouvido {
        let entradas: Vec<f32> = baixo.iter().map(|n| n.inicio_s).collect();
        primeiro += leitura::ajuste_de_fase(primeiro, tick_s, &entradas);
        // Quem marca o lugar das colcheias é a bateria; o baixo sozinho já deixou
        // uma música inteira uma semicolcheia fora.
        primeiro += leitura::ajuste_de_fase(primeiro, 2.0 * tick_s, &bateria::batidas(&kit));
    }
    // Recua compassos inteiros até onde o som começa: a introdução entra, e o
    // compasso 1 não é um compasso de silêncio antes da música.
    let som_s = audio
        .amostras
        .iter()
        .position(|a| a.abs() > 0.01)
        .map_or(0.0, |i| i as f32 / audio.taxa as f32);
    let ticks_batida = ticks_compasso / u32::from(metro.0);
    // O mapa de batidas, completado para trás em compassos inteiros até o som
    // começar, a partir da batida `desvio`.
    let periodo_s = lido.periodo_s;
    let mapa_de = |desvio: i64| -> Vec<f32> {
        if !ouvido {
            return Vec::new();
        }
        let tempo_um = crate::batidas::instante(&lido.tempos_s, periodo_s, desvio);
        let antes = ((tempo_um - som_s) / (periodo_s * f32::from(metro.0)))
            .ceil()
            .max(0.0) as i64;
        let de = desvio - antes * i64::from(metro.0);
        crate::batidas::a_partir_de(&lido.tempos_s, periodo_s, de)
    };
    fn grade_de<'a>(
        primeiro: f32,
        tempos: &'a [f32],
        (tick_s, ticks_compasso, ticks_batida): (f32, u32, u32),
        (som_s, duracao): (f32, f32),
    ) -> Grade<'a> {
        let compasso_s = tick_s * ticks_compasso as f32;
        let tempos = &tempos[..tempos.partition_point(|&t| t < duracao)];
        let (inicio_s, compassos) = match (tempos.first(), tempos.last()) {
            (Some(&de), Some(&ate)) => {
                let periodo = tick_s * ticks_batida as f32;
                let batidas = tempos.len() as f32 - 1.0 + ((duracao - ate) / periodo).max(0.0);
                let por_compasso = (ticks_compasso / ticks_batida) as f32;
                (de, (batidas / por_compasso).ceil() as u32)
            }
            _ => {
                let inicio_s =
                    primeiro - ((primeiro - som_s) / compasso_s).ceil().max(0.0) * compasso_s;
                (inicio_s, ((duracao - inicio_s) / compasso_s).ceil() as u32)
            }
        };
        Grade {
            inicio_s,
            tick_s,
            ticks_compasso,
            compassos: compassos.max(1),
            tempos,
            ticks_batida,
        }
    }
    let medidas = (tick_s, ticks_compasso, ticks_batida);
    let trecho = (som_s, duracao);
    let mut tempos = mapa_de(0);
    // A caixa diz onde é o tempo 1 melhor que as trocas de acorde: em quatro
    // tempos ela bate no 2 e no 4. Com o rastreador seguro, vale o dele.
    if metro == (4, 4) && !(ouvido && lido.tempo_um_ouvido()) {
        let provisoria = grade_de(primeiro, &tempos, medidas, trecho);
        let trocas: Vec<f32> = baixo
            .windows(2)
            .filter(|w| w[0].midi != w[1].midi)
            .map(|w| w[1].inicio_s)
            .collect();
        let golpes = bateria::golpes(&kit, &provisoria);
        let desvio = bateria::tempo_um(&golpes, &trocas, &provisoria);
        primeiro += desvio as f32 * batida_s;
        if desvio > 0 {
            tempos = mapa_de(i64::from(desvio));
        }
    }
    let grade = grade_de(primeiro, &tempos, medidas, trecho);
    let compasso_s = grade.compasso_s();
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

    progresso("lendo a voz");
    let vocais = decode::abrir(&stem("vocals"))?;
    let lidas = voz::melodia(&vocais);
    let cantadas: Vec<harmonia::Nota> = lidas
        .iter()
        .map(|n| harmonia::Nota {
            inicio_s: n.inicio_s,
            fim_s: n.fim_s,
            midi: n.midi,
            forca: n.amplitude,
        })
        .collect();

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
    let entrada = Entrada {
        soltas: &soltas,
        voz: &cantadas,
        baixo: &graves,
        ouvidos: &ouvidos,
        tom: tom_fundido,
        grade: harmonia::Grade {
            inicio_s: grade.inicio_s,
            compasso_s,
            batidas: metro.0,
            tempo_um_ouvido: ouvido,
            tempos_s: grade.tempos,
        },
        duracao_s: duracao,
    };
    let revisao = harmonia::rever(&entrada);
    let grafia_do_tom = harmonia::grafia(tom_fundido, Default::default());
    let mut acordes: Vec<Nota> = Vec::new();
    let mut cifras = Vec::new();
    for c in 0..grade.compassos {
        // O primeiro compasso pode começar antes do áudio: vale o trecho que soa.
        let de = grade.segundo(c * ticks_compasso);
        let ate = grade.segundo((c + 1) * ticks_compasso);
        let meio = (de.max(0.0) + ate) / 2.0;
        let inicio = c * ticks_compasso;
        // Só compasso que se parte em dois iguais pode trocar no meio.
        let troca = (metro.0 % 2 == 0)
            .then(|| harmonia::troca_no_meio(&entrada, de, ate))
            .flatten();
        let revisto = revisao
            .acordes
            .iter()
            .find(|a| meio >= a.inicio_s && meio < a.fim_s);
        // A metade com a fundamental do compasso revisto segue o acorde dele:
        // é lá que a harmonia da música entrou.
        let do_compasso = match troca.map(|(a, b)| {
            [a, b].map(|metade| match revisto {
                Some(r) if r.tonica == metade.tonica => harmonia::Acorde {
                    qualidade: r.qualidade,
                    baixo: r.baixo,
                    ..metade
                },
                _ => metade,
            })
        }) {
            Some([antes, depois]) => vec![
                (inicio, antes.nome(grafia_do_tom)),
                (inicio + ticks_compasso / 2, depois.nome(grafia_do_tom)),
            ],
            None => revisto
                .map(|a| (inicio, a.nome(grafia_do_tom)))
                .into_iter()
                .collect(),
        };
        let fins: Vec<u32> = do_compasso
            .iter()
            .skip(1)
            .map(|t| t.0)
            .chain([inicio + ticks_compasso])
            .collect();
        for ((de_tick, acorde), fim) in do_compasso.into_iter().zip(fins) {
            if let Some(midis) = leitura::notas_do_acorde(&acorde) {
                acordes.push(Nota {
                    inicio: de_tick,
                    fim,
                    midis,
                });
            }
            // A cifra aparece onde o acorde muda.
            if cifras.last().is_none_or(|(_, a)| *a != acorde) {
                cifras.push((de_tick, acorde));
            }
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
    for (nome, origem) in [
        ("guitar", Origem::Guitarra),
        ("piano", Origem::Piano),
        ("other", Origem::Outros),
    ] {
        progresso(&format!("lendo {}", origem.nome()));
        let som = decode::abrir(&stem(nome))?;
        let mut lidas = decodificar_com(&inferir(&som, peso)?, &ritmo::limiares());
        // Delay de teclado ou show ao vivo: a repetição não é nota tocada. Só
        // nos teclados; na guitarra base a batida para cima também repete a
        // altura, mais fraca.
        let atraso = (origem == Origem::Outros)
            .then(|| eco::atraso(&som, bpm))
            .flatten();
        if let Some(atraso_s) = atraso {
            lidas = eco::sem_eco(lidas, atraso_s);
        }
        if origem == Origem::Guitarra {
            bend::corrigir(&mut lidas, &som, quintas);
        }
        let linha = leitura::uma_por_vez(lidas.clone());
        let volume = volume_por_compasso(&som, &grade);
        candidatos.push(Candidato {
            origem,
            linha: leitura::na_grade(&linha, &grade),
            lidas,
            volume: volume.clone(),
        });
        if origem == Origem::Outros {
            let mut agudo = agudo::solo_agudo(&stem(nome))?;
            if let Some(atraso_s) = atraso {
                agudo = eco::sem_eco(agudo, atraso_s);
            }
            conferir(&som, &agudo, "solo")?;
            candidatos.push(Candidato {
                origem: Origem::OutrosAgudo,
                linha: leitura::na_grade(&do_tom(agudo.clone(), quintas, 2.0 * tick_s), &grade),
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

    let cantados = leitura::compassos_cantados(&vocais.amostras, vocais.taxa, &grade);
    conferir(&vocais, &lidas, "voz")?;
    // Nos trechos sem canto o que o stem vocal traz é vazamento, e na
    // ministração é fala: nenhum dos dois se escreve.
    let sem_canto = trechos::sem_canto(&cantados);
    let mut falados = fala::falados(&vocais, &grade);
    let mut voz = leitura::na_grade(&lidas, &grade);
    voz.retain(|n| {
        let c = n.inicio / ticks_compasso;
        !sem_canto.iter().any(|t| (t.de..t.ate).contains(&c))
    });
    let lida_na_voz = voz.clone();
    fala::estender(&mut falados, &voz, &acordes, quintas, ticks_compasso);
    let voz: Vec<Nota> = voz
        .into_iter()
        .filter(|n| {
            let c = n.inicio / ticks_compasso;
            !falados.iter().any(|&(de, ate)| (de..ate).contains(&c))
        })
        .collect();
    let voz = fala::afinadas(voz, &acordes, quintas, ticks_compasso);
    let tiradas: Vec<Nota> = lida_na_voz
        .into_iter()
        .filter(|n| !voz.iter().any(|v| v.fim == n.fim && v.midis == n.midis))
        .collect();

    progresso("separando introdução e solos");
    let golpes = bateria::golpes(&kit, &grade);
    // A linha de quem conduz vai para a pauta do solo: na parte do instrumento
    // ela se perde no meio do acompanhamento.
    let mut solo = Vec::new();
    let mut solistas: Vec<(Origem, Vec<Nota>)> = Vec::new();
    let mut com_solo = Vec::new();
    let mut secoes = Vec::new();
    let mut marcas: Vec<(u32, String)> = Vec::new();
    for &trecho in &sem_canto {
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
            let origem = |i: Option<usize>| i.map(|i| candidatos[i].origem);
            if let Some(candidato) = primeiro.map(|i| &candidatos[i]) {
                let mut linha_de_cima = Vec::new();
                let mut notas = match candidato.origem {
                    // Já são uma linha.
                    Origem::OutrosAgudo | Origem::Baixo => {
                        trechos::dentro(&candidato.linha, frase, ticks_compasso)
                    }
                    _ => {
                        let cima = trechos::voz_de_cima(&ritmo::limpar(&candidato.lidas));
                        linha_de_cima = leitura::na_grade(&cima, &grade);
                        let daqui = trechos::dentro(&linha_de_cima, frase, ticks_compasso);
                        trechos::sem_o_grave(daqui)
                    }
                };
                // Na última frase, o solo pode continuar por baixo do canto.
                if frase.ate == trecho.ate && !linha_de_cima.is_empty() {
                    let segue = trechos::segue_o_solo(
                        &candidato.volume,
                        trecho,
                        &cantados,
                        &linha_de_cima,
                        &notas,
                        ticks_compasso,
                    );
                    notas.extend(segue);
                }
                if candidato.origem == Origem::OutrosAgudo {
                    com_solo.push(frase.de..frase.ate);
                }
                solo.extend(notas.iter().cloned());
                // O baixo já é uma linha na parte dele: fica nas duas.
                if candidato.origem != Origem::Baixo {
                    solistas.push((candidato.origem, notas));
                }
            }
            let secao = Secao {
                compasso: frase.de + 1,
                compassos: frase.ate - frase.de,
                rotulo,
                solo: origem(primeiro),
                arranjo: origem(segundo),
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
        if trecho.ate < grade.compassos {
            marcas.push((trecho.ate * ticks_compasso, "Canto".to_owned()));
        }
    }

    for &(de, ate) in &falados {
        marcas.push((de * ticks_compasso, "Ministração".to_owned()));
        if cantados.get(ate as usize) == Some(&true) {
            marcas.push((ate * ticks_compasso, "Canto".to_owned()));
        }
    }
    marcas.sort_by_key(|m| m.0);

    progresso("escrevendo os instrumentos");
    let niveis = |nome: &str| -> Result<ritmo::Niveis, String> {
        Ok(ritmo::niveis(&decode::abrir(&stem(nome))?, &grade))
    };
    let ataques_de = |nome: &str| -> Result<Vec<f32>, String> {
        let audio = decode::abrir(&stem(nome))?;
        Ok(leitura::ataques(&audio.amostras, audio.taxa))
    };
    let lidas_de = |origem: Origem| {
        candidatos
            .iter()
            .find(|c| c.origem == origem)
            .map_or(&[][..], |c| &c.lidas[..])
    };
    // Guitarra aberta no estéreo são duas mãos: cada lado se lê sozinho.
    let (guitarras, estereo) = decode::abrir_estereo(&stem("guitar"))?;
    let lados = estereo.map(|e| ritmo::canais(&e));
    let de_guitarra = match lados {
        Some(([esquerda, direita], largura)) if largura >= 0.2 => {
            let mut partes = Vec::new();
            for (nome, sigla, amostras) in [
                ("Guitarra E", "Gt. E", esquerda),
                ("Guitarra D", "Gt. D", direita),
            ] {
                let lado = Audio {
                    amostras,
                    canais: 1,
                    ..guitarras.clone()
                };
                let mut lidas = decodificar_com(&inferir(&lado, peso)?, &ritmo::limiares());
                bend::corrigir(&mut lidas, &lado, quintas);
                let ataques = leitura::ataques(&lado.amostras, lado.taxa);
                partes.push((nome, sigla, lidas, ataques, ritmo::niveis(&lado, &grade)));
            }
            partes
        }
        _ => vec![(
            "Guitarra",
            "Gt.",
            lidas_de(Origem::Guitarra).to_vec(),
            ataques_de("guitar")?,
            niveis("guitar")?,
        )],
    };
    // Nos teclados, o que dura é do pad; o que se move é do tecladista. O solo
    // agudo não se escreve duas vezes.
    let moveis: Vec<NotaPolifonica> = lidas_de(Origem::Outros)
        .iter()
        .filter(|n| {
            let compasso = grade.tick(n.inicio_s) / ticks_compasso;
            n.fim_s - n.inicio_s < 0.75 * compasso_s
                && !(n.midi >= agudo::SOLO_GRAVE && com_solo.iter().any(|t| t.contains(&compasso)))
        })
        .cloned()
        .collect();
    let dos_teclados = niveis("other")?;
    let pad = pad::pad(
        &decode::abrir(&stem("other"))?,
        lidas_de(Origem::Outros),
        &grade,
        &acordes,
    );

    let melodica = |nome, sigla, som, timbre, oitava_abaixo, notas, niveis: &ritmo::Niveis| Parte {
        nome,
        sigla,
        som,
        clave: ("G", 2),
        oitava_abaixo,
        timbre,
        sustenta: false,
        percussao: false,
        notas,
        dinamicas: ritmo::dinamicas(niveis, &grade),
    };
    let oitava_da_voz = escrita::pede_oitava_abaixo(&voz);
    let mut partes = vec![melodica(
        "Voz",
        "Voz",
        "voice.vocals",
        54,
        oitava_da_voz,
        voz,
        &ritmo::niveis(&vocais, &grade),
    )];
    for (nome, sigla, lidas, ataques, niveis) in &de_guitarra {
        partes.push(melodica(
            nome,
            sigla,
            "pluck.guitar.electric",
            28,
            true,
            ritmo::do_stem(lidas, ataques, niveis, &grade, 0),
            niveis,
        ));
    }
    let do_piano = niveis("piano")?;
    // A pauta do solo soa como quem mais tocou nela.
    let quem_sola = [Origem::Guitarra, Origem::Piano]
        .into_iter()
        .map(|origem| {
            let notas = solistas.iter().filter(|s| s.0 == origem);
            (notas.map(|s| s.1.len()).sum::<usize>(), origem)
        })
        .max_by_key(|&(n, _)| n)
        .filter(|&(n, _)| 2 * n > solo.len())
        .map(|(_, origem)| origem);
    let (som_do_solo, timbre_do_solo, stem_do_solo) = match quem_sola {
        Some(Origem::Guitarra) => ("pluck.guitar.electric", 28, 0),
        Some(Origem::Piano) => ("keyboard.piano.electric", 5, 2),
        _ => ("synth.tone.square", 81, 1),
    };
    let niveis_do_solo = match quem_sola {
        Some(Origem::Guitarra) => niveis("guitar")?,
        Some(Origem::Piano) => niveis("piano")?,
        _ => niveis("other")?,
    };
    let solo_abaixo = escrita::pede_oitava_abaixo(&solo);
    partes.extend([
        melodica(
            "Solo",
            "Solo",
            som_do_solo,
            timbre_do_solo,
            solo_abaixo,
            solo,
            &niveis_do_solo,
        ),
        melodica(
            "Piano/EP",
            "Pno.",
            "keyboard.piano.electric",
            5,
            false,
            ritmo::do_stem(
                lidas_de(Origem::Piano),
                &ataques_de("piano")?,
                &do_piano,
                &grade,
                0,
            ),
            &do_piano,
        ),
        melodica(
            "Teclados",
            "Tec.",
            "keyboard.organ",
            19,
            false,
            ritmo::do_stem(&moveis, &ataques_de("other")?, &dos_teclados, &grade, 0),
            &dos_teclados,
        ),
        Parte {
            sustenta: true,
            dinamicas: pad.dinamicas,
            ..melodica(
                "Harmonia",
                "Harm.",
                "synth.pad.warm",
                90,
                false,
                pad.notas,
                &dos_teclados,
            )
        },
        Parte {
            clave: ("F", 4),
            ..melodica(
                "Baixo",
                "Bx.",
                "pluck.bass.electric",
                34,
                true,
                linha_grave,
                &ritmo::niveis(&grave, &grade),
            )
        },
        Parte {
            clave: ("percussion", 0),
            percussao: true,
            ..melodica(
                "Bateria",
                "Bat.",
                "drum.group.set",
                1,
                false,
                golpes,
                &ritmo::niveis(&kit, &grade),
            )
        },
    ]);
    for parte in &mut partes {
        let origem = match parte.nome {
            "Guitarra" | "Guitarra E" | "Guitarra D" => Origem::Guitarra,
            "Piano/EP" => Origem::Piano,
            "Teclados" => Origem::Outros,
            _ => continue,
        };
        for (_, notas) in solistas.iter().filter(|s| s.0 == origem) {
            trechos::sem_o_solo(&mut parte.notas, notas);
        }
    }
    // A harmonia sai da cifra e do pad, e a bateria não tem altura.
    let mut instrumentos: Vec<(u8, &mut Vec<Nota>)> = partes
        .iter_mut()
        .filter_map(|p| {
            let stem = match p.nome {
                "Guitarra" | "Guitarra E" | "Guitarra D" => 0,
                "Solo" => stem_do_solo,
                "Teclados" => 1,
                "Piano/EP" => 2,
                "Baixo" => 3,
                _ => return None,
            };
            Some((stem, &mut p.notas))
        })
        .collect();
    fala::sem_vazamento(&mut instrumentos, &tiradas, &acordes, quintas);
    // Os stems vão até o fim do arquivo: o último compasso ainda alcançaria a
    // vinheta.
    if let Some(fim) = fim_da_musica {
        let ate = grade.tick(fim);
        for parte in &mut partes {
            parar_em(&mut parte.notas, ate);
        }
        cifras.retain(|(tick, _)| *tick < ate);
        marcas.retain(|(tick, _)| *tick < ate);
    }
    // Pauta vazia só rouba espaço; a harmonia fica por causa da cifra.
    partes.retain(|p| !p.notas.is_empty() || p.nome == "Harmonia");
    Ok(Saida {
        musicxml: escrita::musicxml(
            &partes,
            &escrita::Anotacoes {
                titulo: pedido.titulo,
                cifras: &cifras,
                marcas: &marcas,
            },
            &grade,
            metro,
            bpm,
            quintas,
        ),
        compasso: metro,
        bpm,
        inicio_s: grade.inicio_s,
        tom,
        partes: partes.iter().map(|p| (p.nome, p.notas.len())).collect(),
        secoes,
    })
}

#[cfg(test)]
mod testes;
