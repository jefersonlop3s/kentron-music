//! O que cada instrumento toca, lido do próprio stem, e a intensidade dele.
//!
//! As notas são as que o leitor ouve no stem, no tempo em que atacam. Nada é
//! completado pela cifra: onde o instrumento dedilha saem as cordas uma a uma,
//! onde cala sai pausa. Num acorde com distorção o leitor erra notas.

use super::{Grade, Nota};
use crate::pitch_polifonico::{Limiares, NotaPolifonica};
use crate::wav::Audio;

/// O compasso soa quando chega a esta fração do volume dos fortes (-18 dB).
const DO_FORTE: f32 = 0.125;
/// Abaixo disto (-55 dB) é o resto da separação, por mais fraco que seja o stem.
const SILENCIO: f32 = 0.001_8;
/// Nota mais fraca que esta fração das fortes do stem é vazamento.
const NOTA_FRACA: f32 = 0.35;
const NOTA_MINIMA_S: f32 = 0.09;
/// Pausa menor que isto entre duas notas iguais pode ser só a leitura falhando.
const EMENDA_S: f32 = 0.12;
/// Ataques a menos disto são o mesmo golpe.
const JUNTAS_S: f32 = 0.08;
/// Os harmônicos que o leitor mais confunde com notas, em semitons.
const HARMONICOS: [u8; 4] = [12, 19, 24, 28];
/// Uma mão não pega mais notas que isto de uma vez.
const NO_ACORDE: usize = 5;
/// Compassos que dividem uma indicação de intensidade.
const FRASE: u32 = 4;

/// Os canais de um estéreo intercalado e a parte da energia que está nos lados.
pub(super) fn canais(intercalado: &[f32]) -> ([Vec<f32>; 2], f32) {
    let canal = |k: usize| intercalado.iter().skip(k).step_by(2).copied().collect();
    let (mut meio, mut lado) = (0.0f64, 0.0f64);
    for q in intercalado.chunks_exact(2) {
        meio += f64::from(q[0] + q[1]).powi(2);
        lado += f64::from(q[0] - q[1]).powi(2);
    }
    let largura = lado / (meio + lado).max(f64::EPSILON);
    ([canal(0), canal(1)], largura as f32)
}

pub(super) fn volume(audio: &Audio, grade: &Grade, tick: u32, ticks: u32) -> f32 {
    let amostra = |t: u32| {
        let s = grade.segundo(t);
        ((s.max(0.0) * audio.taxa as f32) as usize).min(audio.amostras.len())
    };
    let trecho = &audio.amostras[amostra(tick)..amostra(tick + ticks)];
    (trecho.iter().map(|v| v * v).sum::<f32>() / trecho.len().max(1) as f32).sqrt()
}

/// O volume do stem a cada compasso, o dos fortes e o mínimo para contar.
pub(super) struct Niveis {
    pub por_compasso: Vec<f32>,
    pub forte: f32,
    pub piso: f32,
}

pub(super) fn niveis(audio: &Audio, grade: &Grade) -> Niveis {
    let por_compasso: Vec<f32> = (0..grade.compassos)
        .map(|c| volume(audio, grade, c * grade.ticks_compasso, grade.ticks_compasso))
        .collect();
    let mut ordem = por_compasso.clone();
    ordem.sort_by(f32::total_cmp);
    let forte = ordem.get(ordem.len() * 9 / 10).copied().unwrap_or(0.0);
    Niveis {
        piso: (DO_FORTE * forte).max(SILENCIO),
        por_compasso,
        forte,
    }
}

/// Se o stem soa em compassos bastantes para ser um instrumento da música, e
/// não sobra da separação.
fn toca(niveis: &Niveis) -> bool {
    let soam = niveis
        .por_compasso
        .iter()
        .filter(|&&v| v >= niveis.piso)
        .count();
    soam * 20 >= niveis.por_compasso.len()
}

/// Como o leitor de notas é ajustado para instrumento: entre o perfil medido,
/// que perde o dedilhado, e o oficial, que repica a nota que só está soando.
pub(super) fn limiares() -> Limiares {
    Limiares {
        ataque: 0.6,
        quadro: 0.35,
        minimo_quadros: 9,
        melodia_trick: false,
        ..Limiares::oficial()
    }
}

/// A nota que recomeça sem que o stem ataque é a mesma, ainda soando.
fn emendar(mut lidas: Vec<NotaPolifonica>, ataques: &[f32]) -> Vec<NotaPolifonica> {
    lidas.sort_by(|a, b| a.midi.cmp(&b.midi).then(a.inicio_s.total_cmp(&b.inicio_s)));
    let mut saida: Vec<NotaPolifonica> = Vec::new();
    for n in lidas {
        match saida.last_mut() {
            Some(a)
                if a.midi == n.midi
                    && n.inicio_s - a.fim_s < EMENDA_S
                    && !ataques.iter().any(|&t| (t - n.inicio_s).abs() <= JUNTAS_S) =>
            {
                a.fim_s = a.fim_s.max(n.fim_s);
            }
            _ => saida.push(n),
        }
    }
    saida.sort_by(|a, b| a.inicio_s.total_cmp(&b.inicio_s));
    saida
}

/// Tira o que é fraco, curto ou harmônico de uma nota mais forte que ataca
/// junto.
pub(super) fn limpar(lidas: &[NotaPolifonica]) -> Vec<NotaPolifonica> {
    let mut forcas: Vec<f32> = lidas.iter().map(|n| n.amplitude).collect();
    forcas.sort_by(f32::total_cmp);
    let forte = forcas.get(forcas.len() * 9 / 10).copied().unwrap_or(0.0);
    let ficam: Vec<NotaPolifonica> = lidas
        .iter()
        .filter(|n| n.amplitude >= NOTA_FRACA * forte && n.fim_s - n.inicio_s >= NOTA_MINIMA_S)
        .cloned()
        .collect();
    let harmonico = |n: &NotaPolifonica| {
        ficam.iter().any(|m| {
            (n.inicio_s - m.inicio_s).abs() < JUNTAS_S
                && n.midi > m.midi
                && HARMONICOS.contains(&(n.midi - m.midi))
                && n.amplitude < 0.9 * m.amplitude
        })
    };
    ficam.iter().filter(|n| !harmonico(n)).cloned().collect()
}

/// As notas do stem na grade: o que ataca no mesmo tick é um acorde, que dura
/// até o ataque seguinte ou até a nota mais longa acabar.
pub(super) fn do_stem(
    lidas: &[NotaPolifonica],
    ataques: &[f32],
    niveis: &Niveis,
    grade: &Grade,
    sobe: i8,
) -> Vec<Nota> {
    if !toca(niveis) {
        return Vec::new();
    }
    let mut por_tick = std::collections::BTreeMap::<u32, Vec<(f32, u8, u32)>>::new();
    for n in emendar(limpar(lidas), ataques) {
        let inicio = grade.tick(n.inicio_s);
        let compasso = (inicio / grade.ticks_compasso) as usize;
        if niveis
            .por_compasso
            .get(compasso)
            .is_none_or(|&v| v < niveis.piso)
        {
            continue;
        }
        por_tick.entry(inicio).or_default().push((
            n.amplitude,
            n.midi.saturating_add_signed(sobe),
            grade.tick(n.fim_s).max(inicio + 1),
        ));
    }
    let inicios: Vec<u32> = por_tick.keys().copied().collect();
    por_tick
        .into_iter()
        .enumerate()
        .map(|(i, (inicio, mut juntas))| {
            juntas.sort_by(|a, b| b.0.total_cmp(&a.0));
            juntas.truncate(NO_ACORDE);
            let fim = juntas.iter().map(|j| j.2).max().unwrap_or(inicio + 1);
            let mut midis: Vec<u8> = juntas.into_iter().map(|j| j.1).collect();
            midis.sort_unstable();
            midis.dedup();
            Nota {
                inicio,
                fim: inicios.get(i + 1).map_or(fim, |&p| fim.min(p)),
                midis,
            }
        })
        .collect()
}

/// A intensidade a cada frase, escrita onde muda: o volume do stem comparado
/// com o dos compassos fortes dele.
pub(super) fn dinamicas(niveis: &Niveis, grade: &Grade) -> Vec<(u32, &'static str)> {
    let mut saida: Vec<(u32, &'static str)> = Vec::new();
    for (i, frase) in niveis.por_compasso.chunks(FRASE as usize).enumerate() {
        let mut soam: Vec<f32> = frase
            .iter()
            .copied()
            .filter(|&v| v >= niveis.piso)
            .collect();
        if soam.is_empty() {
            continue;
        }
        soam.sort_by(f32::total_cmp);
        let r = soam[soam.len() / 2] / niveis.forte.max(f32::EPSILON);
        let marca = match r {
            r if r >= 0.75 => "f",
            r if r >= 0.5 => "mf",
            r if r >= 0.3 => "mp",
            _ => "p",
        };
        if saida.last().is_none_or(|a| a.1 != marca) {
            saida.push((i as u32 * FRASE * grade.ticks_compasso, marca));
        }
    }
    saida
}

#[cfg(test)]
mod testes {
    use super::{Niveis, canais, dinamicas, do_stem};
    use crate::partitura_banda::Grade;
    use crate::pitch_polifonico::NotaPolifonica;

    const GRADE: Grade = Grade {
        inicio_s: 0.0,
        tick_s: 0.125,
        ticks_compasso: 16,
        compassos: 8,
        tempos: &[],
        ticks_batida: 4,
    };

    fn niveis(por_compasso: [f32; 8]) -> Niveis {
        Niveis {
            por_compasso: por_compasso.to_vec(),
            forte: 1.0,
            piso: 0.125,
        }
    }

    #[test]
    fn os_lados_medem_o_que_esta_aberto_no_estereo() {
        let (lados, largura) = canais(&[0.5, 0.5, -0.5, -0.5]);
        assert_eq!(lados[0], lados[1]);
        assert!(largura < 0.01);
        let (_, aberto) = canais(&[0.5, 0.0, 0.0, 0.5]);
        assert!((aberto - 0.5).abs() < 0.01);
    }

    #[test]
    fn o_dedilhado_sai_nota_a_nota_e_o_harmonico_fica_fora() {
        let nota = |inicio_s: f32, midi, amplitude| NotaPolifonica {
            inicio_s,
            fim_s: inicio_s + 1.0,
            midi,
            amplitude,
            ataque: 0.0,
            pico: 0.0,
            preenchimento: 0.0,
        };
        let lidas = [
            nota(0.0, 50, 0.8),
            // A oitava fraca que ataca junto é harmônico da de baixo.
            nota(0.01, 62, 0.4),
            nota(0.25, 57, 0.7),
            nota(0.5, 62, 0.8),
            // Fraca demais: vazamento de outro stem.
            nota(0.75, 66, 0.1),
        ];
        let lida = do_stem(&lidas, &[], &niveis([1.0; 8]), &GRADE, 0);
        let notas: Vec<(u32, u32, Vec<u8>)> = lida
            .into_iter()
            .map(|n| (n.inicio, n.fim, n.midis))
            .collect();
        assert_eq!(
            notas,
            [(0, 2, vec![50]), (2, 4, vec![57]), (4, 12, vec![62])]
        );
    }

    #[test]
    fn a_intensidade_acompanha_o_volume_do_stem() {
        let marcas = dinamicas(&niveis([0.2, 0.2, 0.2, 0.2, 0.9, 1.0, 1.0, 0.9]), &GRADE);
        assert_eq!(marcas, [(0, "p"), (64, "f")]);
    }
}
