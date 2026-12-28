//! O pad: o acorde da cifra na abertura em que o teclado o toca, entrando e
//! saindo com o stem, com a intensidade dele.
//!
//! As notas continuam sendo as do acorde; do stem vem só a oitava de cada uma.

use super::{Grade, Nota, POR_SEMINIMA, ritmo};
use crate::pitch_polifonico::NotaPolifonica;
use crate::wav::Audio;

/// Abaixo de Dó 3 é sobra do baixo; acima de Dó 6, harmônico.
const GRAVE: u8 = 48;
const AGUDO: u8 = 84;
/// Para valer, a altura soa ao menos um quarto do trecho.
const OUVIDA: f32 = 0.25;
/// A segunda oitava da mesma nota entra quando chega perto da primeira.
const DOBRA: f32 = 0.6;

/// Marca e piso em dB abaixo do nível forte do próprio stem.
const INTENSIDADES: [(&str, f32); 4] = [("f", -3.0), ("mf", -8.0), ("mp", -13.0), ("p", -99.0)];

pub(super) struct Pad {
    pub notas: Vec<Nota>,
    /// Onde a intensidade entra ou muda, em ticks.
    pub dinamicas: Vec<(u32, &'static str)>,
}

/// A oitava de `classe` mais perto de `centro`.
fn perto(classe: u8, centro: f32) -> u8 {
    (GRAVE..=AGUDO)
        .filter(|m| m % 12 == classe)
        .min_by(|&a, &b| {
            (f32::from(a) - centro)
                .abs()
                .total_cmp(&(f32::from(b) - centro).abs())
        })
        .unwrap_or(60)
}

/// As notas do `acorde` nas alturas ouvidas entre `de_s` e `ate_s`; a que não se
/// ouve fica junto das outras.
fn abertura(
    acorde: &[u8],
    lidas: &[NotaPolifonica],
    de_s: f32,
    ate_s: f32,
    centro: f32,
) -> Vec<u8> {
    let mut saida = Vec::new();
    let mut surdas = Vec::new();
    for classe in acorde.iter().map(|m| m % 12) {
        let mut alturas: Vec<(f32, u8)> = (GRAVE..=AGUDO)
            .filter(|m| m % 12 == classe)
            .filter_map(|midi| {
                let (mut tempo, mut forca) = (0.0, 0.0);
                for n in lidas.iter().filter(|n| n.midi == midi) {
                    let t = (n.fim_s.min(ate_s) - n.inicio_s.max(de_s)).max(0.0);
                    tempo += t;
                    forca += t * n.amplitude;
                }
                // Entre duas oitavas ouvidas, a perto do acorde anterior: a mão
                // não salta de região a cada compasso.
                let longe = (f32::from(midi) - centro) / 12.0;
                (tempo >= OUVIDA * (ate_s - de_s)).then_some((forca / (1.0 + longe * longe), midi))
            })
            .collect();
        alturas.sort_by(|a, b| b.0.total_cmp(&a.0));
        match alturas.first() {
            Some(&(maior, _)) => saida.extend(
                alturas
                    .iter()
                    .take(2)
                    .filter(|a| a.0 >= DOBRA * maior)
                    .map(|a| a.1),
            ),
            None => surdas.push(classe),
        }
    }
    let centro = if saida.is_empty() {
        centro
    } else {
        saida.iter().map(|&m| f32::from(m)).sum::<f32>() / saida.len() as f32
    };
    saida.extend(surdas.into_iter().map(|c| perto(c, centro)));
    saida.sort_unstable();
    saida.dedup();
    saida
}

/// `acordes` traz um evento por acorde da cifra; `lidas` e `audio` são do stem
/// dos teclados.
pub(super) fn pad(audio: &Audio, lidas: &[NotaPolifonica], grade: &Grade, acordes: &[Nota]) -> Pad {
    let niveis = ritmo::niveis(audio, grade);
    let tempo = POR_SEMINIMA;
    let soa = |t: u32| ritmo::volume(audio, grade, t, tempo) >= niveis.piso;
    let segundos = |t: u32| grade.segundo(t).max(0.0);

    let mut notas: Vec<Nota> = Vec::new();
    let mut centro = 63.0;
    let mut i = 0;
    while i < acordes.len() {
        // O mesmo acorde seguido tem uma abertura só, para as notas se ligarem.
        let mut j = i + 1;
        while j < acordes.len()
            && acordes[j].midis == acordes[i].midis
            && acordes[j].inicio == acordes[j - 1].fim
        {
            j += 1;
        }
        let midis = abertura(
            &acordes[i].midis,
            lidas,
            segundos(acordes[i].inicio),
            segundos(acordes[j - 1].fim),
            centro,
        );
        centro = midis.iter().map(|&m| f32::from(m)).sum::<f32>() / midis.len().max(1) as f32;
        for acorde in &acordes[i..j] {
            let tempos: Vec<u32> = (acorde.inicio..acorde.fim)
                .step_by(tempo as usize)
                .filter(|&t| soa(t))
                .collect();
            if let (Some(&entra), Some(&sai)) = (tempos.first(), tempos.last()) {
                notas.push(Nota {
                    inicio: entra,
                    fim: (sai + tempo).min(acorde.fim),
                    midis: midis.clone(),
                });
            }
        }
        i = j;
    }
    let dinamicas = intensidades(&notas, &niveis, grade);
    Pad { notas, dinamicas }
}

/// A marca na entrada e onde o volume muda de faixa por dois compassos.
fn intensidades(notas: &[Nota], niveis: &ritmo::Niveis, grade: &Grade) -> Vec<(u32, &'static str)> {
    let marca = |n: &Nota| {
        let c = (n.inicio / grade.ticks_compasso) as usize;
        let db = 20.0 * (niveis.por_compasso[c] / niveis.forte.max(f32::EPSILON)).log10();
        INTENSIDADES.iter().find(|i| db >= i.1).map_or("p", |i| i.0)
    };
    let mut saida: Vec<(u32, &'static str)> = Vec::new();
    let mut fim = None;
    for (k, n) in notas.iter().enumerate() {
        let nova = marca(n);
        // Voltar depois de quatro compassos calado é entrar de novo.
        let entrada = fim.is_none_or(|f| n.inicio >= f + 4 * grade.ticks_compasso);
        let firme = notas.get(k + 1).is_none_or(|p| marca(p) == nova);
        if entrada || firme && saida.last().is_none_or(|a| a.1 != nova) {
            saida.push((n.inicio, nova));
        }
        fim = Some(n.fim);
    }
    saida
}

#[cfg(test)]
mod testes {
    use super::{abertura, pad};
    use crate::partitura_banda::{Grade, Nota};
    use crate::pitch_polifonico::NotaPolifonica;
    use crate::wav::Audio;

    fn lida(midi: u8, amplitude: f32) -> NotaPolifonica {
        NotaPolifonica {
            inicio_s: 0.0,
            fim_s: 2.0,
            midi,
            amplitude,
            ataque: 0.0,
            pico: 0.0,
            preenchimento: 0.0,
        }
    }

    #[test]
    fn o_acorde_abre_nas_alturas_ouvidas() {
        // Dó maior tocado aberto: Dó 3, Sol 3, Mi 4; o Ré lido não é do acorde.
        let lidas = [lida(48, 1.0), lida(55, 0.9), lida(64, 0.8), lida(62, 1.0)];
        assert_eq!(
            abertura(&[60, 64, 67], &lidas, 0.0, 2.0, 63.0),
            [48, 55, 64]
        );
        // Só o Mi ouvido: o Dó e o Sol ficam junto dele.
        let lidas = [lida(76, 1.0)];
        assert_eq!(
            abertura(&[60, 64, 67], &lidas, 0.0, 2.0, 63.0),
            [72, 76, 79]
        );
    }

    #[test]
    fn o_pad_entra_onde_o_stem_entra_com_a_intensidade_dele() {
        let taxa = 8_000u32;
        // Compassos de 2 s: silêncio, entra fraco no terceiro tempo do segundo,
        // e fica forte do quarto ao quinto.
        let amostras: Vec<f32> = (0..taxa * 10)
            .map(|i| {
                let t = i as f32 / taxa as f32;
                let volume = if t < 3.0 {
                    0.0
                } else if t < 6.0 {
                    0.2
                } else {
                    0.6
                };
                volume * (std::f32::consts::TAU * 330.0 * t).sin()
            })
            .collect();
        let audio = Audio {
            taxa,
            canais: 1,
            amostras,
            metadados: Default::default(),
        };
        let grade = Grade {
            inicio_s: 0.0,
            tick_s: 0.125,
            ticks_compasso: 16,
            compassos: 5,
            tempos: &[],
            ticks_batida: 4,
        };
        let acordes: Vec<Nota> = (0..5)
            .map(|c| Nota {
                inicio: c * 16,
                fim: (c + 1) * 16,
                midis: vec![60, 64, 67],
            })
            .collect();
        let lido = pad(&audio, &[], &grade, &acordes);
        assert_eq!(lido.notas[0].inicio, 24);
        assert_eq!(lido.dinamicas, [(24, "mp"), (48, "f")]);
    }
}
