//! Introdução, instrumental e final: onde ninguém canta, e quem conduz ali.
//!
//! Não se prevê o instrumento. Cada stem melódico é lido e disputa o trecho: a
//! linha que mais se destaca é o solo, a segunda é o arranjo, para o músico
//! escolher. Os pesos foram ajustados em poucas músicas.

use super::{Grade, Nota};
use crate::pitch_polifonico::NotaPolifonica;

/// Abaixo disto o trecho fica sem solo: é acompanhamento ou vazamento.
const PISO: f32 = 0.15;
/// A segunda linha entra como arranjo quando chega a esta fração da primeira.
const PERTO_DA_PRIMEIRA: f32 = 0.5;

/// De onde uma linha foi lida.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Origem {
    Guitarra,
    Piano,
    /// O stem `other`: teclados, cordas, metais, sintetizador.
    Outros,
    /// O stem `other` no registro agudo, onde o leitor de notas não chega.
    OutrosAgudo,
    Baixo,
}

impl Origem {
    #[must_use]
    pub fn nome(self) -> &'static str {
        match self {
            Self::Guitarra => "guitarra",
            Self::Piano => "piano",
            Self::Outros => "teclado/outros",
            Self::OutrosAgudo => "teclado/outros, agudo",
            Self::Baixo => "baixo",
        }
    }

    /// O stem de que a linha saiu: as duas leituras do `other` não são solo e
    /// arranjo uma da outra.
    fn stem(self) -> Self {
        match self {
            Self::OutrosAgudo => Self::Outros,
            o => o,
        }
    }
}

/// O que um stem oferece para a disputa.
pub(super) struct Candidato {
    pub origem: Origem,
    /// Uma nota por vez, já na grade.
    pub linha: Vec<Nota>,
    /// Tudo o que o leitor ouviu, para medir se é linha ou acorde.
    pub lidas: Vec<NotaPolifonica>,
    /// Volume do stem a cada compasso.
    pub volume: Vec<f32>,
}

/// Um trecho sem canto, em compassos `de..ate`.
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub(super) struct Trecho {
    pub de: u32,
    pub ate: u32,
}

/// Os trechos de dois compassos ou mais em que ninguém canta.
pub(super) fn sem_canto(cantados: &[bool]) -> Vec<Trecho> {
    let mut saida = Vec::new();
    let mut de = 0;
    while de < cantados.len() {
        let ate = (de..cantados.len())
            .find(|&c| cantados[c])
            .unwrap_or(cantados.len());
        if ate - de >= 2 {
            saida.push(Trecho {
                de: de as u32,
                ate: ate as u32,
            });
        }
        de = ate + 1;
    }
    saida
}

/// O compasso em que alguém começa a tocar de fato (três notas ou mais), para as
/// frases contarem dali e não do silêncio. Sem ninguém, o começo do trecho.
pub(super) fn entrada(candidatos: &[Candidato], trecho: Trecho, ticks_compasso: u32) -> u32 {
    (trecho.de..trecho.ate)
        .find(|&c| {
            let compasso = Trecho { de: c, ate: c + 1 };
            candidatos
                .iter()
                .any(|x| dentro(&x.linha, compasso, ticks_compasso).len() >= 3)
        })
        .unwrap_or(trecho.de)
}

/// O trecho em frases de quatro compassos: numa introdução longa os
/// instrumentos se revezam. Um compasso que sobre fica na frase anterior.
pub(super) fn frases(trecho: Trecho) -> Vec<Trecho> {
    let mut saida = Vec::new();
    let mut de = trecho.de;
    while de < trecho.ate {
        let ate = if trecho.ate - de <= 5 {
            trecho.ate
        } else {
            de + 4
        };
        saida.push(Trecho { de, ate });
        de = ate;
    }
    saida
}

/// Como o trecho se chama pelo lugar que ocupa na música.
pub(super) fn rotulo(trecho: Trecho, compassos: u32) -> &'static str {
    if trecho.de <= 2 {
        "Introdução"
    } else if trecho.ate >= compassos {
        "Final"
    } else {
        "Instrumental"
    }
}

/// Fração do tempo que soa em que há uma nota só: acorde não é solo.
fn sozinha(lidas: &[NotaPolifonica], de_s: f32, ate_s: f32) -> f32 {
    let (mut uma, mut soa) = (0u32, 0u32);
    let mut t = de_s.max(0.0);
    while t < ate_s {
        match lidas
            .iter()
            .filter(|n| n.inicio_s <= t && t < n.fim_s)
            .count()
        {
            0 => {}
            1 => {
                uma += 1;
                soa += 1;
            }
            _ => soa += 1,
        }
        t += 0.05;
    }
    if soa == 0 {
        0.0
    } else {
        uma as f32 / soa as f32
    }
}

/// As notas do trecho.
pub(super) fn dentro(linha: &[Nota], trecho: Trecho, ticks_compasso: u32) -> Vec<Nota> {
    let (de, ate) = (trecho.de * ticks_compasso, trecho.ate * ticks_compasso);
    linha
        .iter()
        .filter(|n| n.inicio >= de && n.inicio < ate)
        .map(|n| Nota {
            fim: n.fim.min(ate),
            ..n.clone()
        })
        .collect()
}

/// Quanto a linha conduz o trecho: está presente, se mexe, toca uma nota por
/// vez, está alta em relação às outras e fica no tom. `None` se mal aparece.
fn nota_do_candidato(
    candidato: &Candidato,
    trecho: Trecho,
    grade: &Grade,
    quintas: i8,
    volume_maior: f32,
) -> Option<f32> {
    let notas = dentro(&candidato.linha, trecho, grade.ticks_compasso);
    let compassos = (trecho.ate - trecho.de) as f32;
    let ticks = compassos * grade.ticks_compasso as f32;
    let cobertura = notas.iter().map(|n| n.fim - n.inicio).sum::<u32>() as f32 / ticks;
    let volume = candidato.volume[trecho.de as usize..trecho.ate as usize]
        .iter()
        .sum::<f32>()
        / compassos;
    let destaque = volume / volume_maior.max(f32::EPSILON);
    // Menos de uma nota por compasso é sobra; um décimo do volume é vazamento.
    if (notas.len() as f32) < compassos || cobertura < 0.2 || destaque < 0.1 {
        return None;
    }
    let trocas = notas
        .windows(2)
        .filter(|w| w[0].midis != w[1].midis)
        .count() as f32;
    let movimento = (trocas / compassos / 3.0).min(1.0);
    let tonica = i32::from(quintas) * 7;
    let no_tom = notas
        .iter()
        .flat_map(|n| &n.midis)
        .filter(|&&m| [0, 2, 4, 5, 7, 9, 11].contains(&(i32::from(m) - tonica).rem_euclid(12)))
        .count() as f32
        / notas.len() as f32;
    let segundos = |compasso: u32| {
        grade.inicio_s + compasso as f32 * grade.tick_s * grade.ticks_compasso as f32
    };
    let linha = sozinha(&candidato.lidas, segundos(trecho.de), segundos(trecho.ate));
    Some(cobertura.sqrt() * movimento * (0.5 + 0.5 * linha) * destaque.sqrt() * no_tom * no_tom)
}

/// Quem conduz o trecho e quem acompanha, na ordem.
pub(super) fn escolher(
    candidatos: &[Candidato],
    trecho: Trecho,
    grade: &Grade,
    quintas: i8,
) -> (Option<usize>, Option<usize>) {
    let volume_maior = candidatos
        .iter()
        .map(|c| {
            c.volume[trecho.de as usize..trecho.ate as usize]
                .iter()
                .sum::<f32>()
                / (trecho.ate - trecho.de) as f32
        })
        .fold(0.0, f32::max);
    let mut notas: Vec<(usize, f32)> = candidatos
        .iter()
        .enumerate()
        .filter_map(|(i, c)| {
            nota_do_candidato(c, trecho, grade, quintas, volume_maior).map(|n| (i, n))
        })
        .filter(|&(_, n)| n >= PISO)
        .collect();
    notas.sort_by(|a, b| b.1.total_cmp(&a.1));
    // O baixo só é solo quando nenhum outro instrumento conduz.
    let ha_outro = notas
        .iter()
        .any(|&(i, _)| candidatos[i].origem != Origem::Baixo);
    if ha_outro {
        notas.retain(|&(i, _)| candidatos[i].origem != Origem::Baixo);
    }
    let Some(&(primeiro, nota)) = notas.first() else {
        return (None, None);
    };
    let segundo = notas[1..]
        .iter()
        .find(|&&(i, n)| {
            n >= PERTO_DA_PRIMEIRA * nota
                && candidatos[i].origem.stem() != candidatos[primeiro].origem.stem()
        })
        .map(|&(i, _)| i);
    (Some(primeiro), segundo)
}

#[cfg(test)]
mod testes {
    use super::{Candidato, Origem, Trecho, entrada, escolher, frases, rotulo, sem_canto};
    use crate::partitura_banda::{Grade, Nota};
    use crate::pitch_polifonico::NotaPolifonica;

    const GRADE: Grade = Grade {
        inicio_s: 0.0,
        tick_s: 0.125,
        ticks_compasso: 16,
        compassos: 4,
    };

    /// Um candidato cujas notas duram `passo` ticks e repetem as `alturas`.
    fn candidato(origem: Origem, passo: u32, alturas: &[&[u8]], volume: f32) -> Candidato {
        let (mut linha, mut lidas) = (Vec::new(), Vec::new());
        for i in 0..(64 / passo) {
            let midis = alturas[i as usize % alturas.len()];
            linha.push(Nota {
                inicio: i * passo,
                fim: (i + 1) * passo,
                midis: vec![midis[0]],
            });
            for &midi in midis {
                lidas.push(NotaPolifonica {
                    inicio_s: (i * passo) as f32 * 0.125,
                    fim_s: ((i + 1) * passo) as f32 * 0.125,
                    midi,
                    amplitude: 1.0,
                    ataque: 0.0,
                    pico: 0.0,
                    preenchimento: 0.0,
                });
            }
        }
        Candidato {
            origem,
            linha,
            lidas,
            volume: vec![volume; 4],
        }
    }

    const TRECHO: Trecho = Trecho { de: 0, ate: 4 };

    #[test]
    fn a_linha_que_se_mexe_vence_o_acorde_parado() {
        let cama = candidato(Origem::Piano, 16, &[&[60, 64, 67]], 1.0);
        let melodia = candidato(Origem::Guitarra, 4, &[&[72], &[74], &[76]], 0.7);
        assert_eq!(
            escolher(&[cama, melodia], TRECHO, &GRADE, 0),
            (Some(1), None)
        );
    }

    #[test]
    fn duas_linhas_fortes_viram_solo_e_arranjo() {
        let guitarra = candidato(Origem::Guitarra, 4, &[&[72], &[74], &[76]], 1.0);
        let teclado = candidato(Origem::Outros, 4, &[&[60], &[62], &[64]], 0.8);
        assert_eq!(
            escolher(&[guitarra, teclado], TRECHO, &GRADE, 0),
            (Some(0), Some(1))
        );
    }

    #[test]
    fn o_vazamento_baixinho_e_o_baixo_acompanhando_nao_disputam() {
        let vazamento = candidato(Origem::Piano, 4, &[&[72], &[74]], 0.05);
        let baixo = candidato(Origem::Baixo, 4, &[&[36], &[38], &[40]], 1.0);
        let guitarra = candidato(Origem::Guitarra, 4, &[&[72], &[74], &[76]], 0.6);
        assert_eq!(
            escolher(&[vazamento, baixo, guitarra], TRECHO, &GRADE, 0),
            (Some(2), None)
        );
    }

    #[test]
    fn sem_outro_instrumento_o_solo_e_do_baixo() {
        let baixo = candidato(Origem::Baixo, 2, &[&[36], &[38], &[40]], 1.0);
        assert_eq!(escolher(&[baixo], TRECHO, &GRADE, 0), (Some(0), None));
    }

    #[test]
    fn as_frases_contam_de_onde_alguem_comeca_a_tocar() {
        let mut tardio = candidato(Origem::Guitarra, 4, &[&[72], &[74]], 1.0);
        tardio.linha.retain(|n| n.inicio >= 32);
        assert_eq!(entrada(&[tardio], TRECHO, 16), 2);
        assert_eq!(entrada(&[], TRECHO, 16), 0);
    }

    #[test]
    fn o_trecho_longo_se_divide_em_frases() {
        let pares = |de, ate| {
            frases(Trecho { de, ate })
                .iter()
                .map(|t| (t.de, t.ate))
                .collect::<Vec<_>>()
        };
        assert_eq!(pares(0, 3), [(0, 3)]);
        assert_eq!(pares(0, 9), [(0, 4), (4, 9)]);
        assert_eq!(pares(10, 23), [(10, 14), (14, 18), (18, 23)]);
    }

    #[test]
    fn os_trechos_saem_de_onde_ninguem_canta() {
        let cantados = [false, false, false, true, false, true, false, false];
        let trechos = sem_canto(&cantados);
        assert_eq!(
            trechos,
            [Trecho { de: 0, ate: 3 }, Trecho { de: 6, ate: 8 }]
        );
        assert_eq!(rotulo(trechos[0], 8), "Introdução");
        assert_eq!(rotulo(trechos[1], 8), "Final");
    }
}
