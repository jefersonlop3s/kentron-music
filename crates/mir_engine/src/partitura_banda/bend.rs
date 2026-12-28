//! O bend que o leitor de notas fecha no meio do caminho: a nota fora do tom
//! cuja altura sobe até a vizinha é a vizinha.

use crate::pitch_polifonico::NotaPolifonica;
use crate::wav::Audio;

const JANELA_S: f32 = 0.09;
const PASSO_S: f32 = 0.03;
/// Depois de a nota acabar o bend ainda pode estar chegando.
const CHEGADA_S: f32 = 0.12;
/// A partir daqui, em semitons acima da nota, o quadro já está mais perto da
/// nota de cima.
const SUBIU: f32 = 0.6;
/// Fração dos quadros que precisa ter subido.
const DOS_QUADROS: f32 = 0.2;
/// Abaixo do Dó central a janela não separa um semitom.
const MAIS_GRAVE: u8 = 60;

/// Troca pela nota de cima a que está fora do tom e sobe até ela.
pub(super) fn corrigir(lidas: &mut [NotaPolifonica], som: &Audio, quintas: i8) {
    let tonica = i32::from(quintas) * 7;
    let no_tom =
        |midi: u8| [0, 2, 4, 5, 7, 9, 11].contains(&(i32::from(midi) - tonica).rem_euclid(12));
    let ataques: Vec<(f32, f32)> = lidas.iter().map(|n| (n.inicio_s, n.amplitude)).collect();
    for n in lidas {
        if n.midi >= MAIS_GRAVE && !no_tom(n.midi) && no_tom(n.midi + 1) && subiu(som, n) {
            n.midi += 1;
            // A nota do bend é tocada: não pode sair depois como harmônico da
            // que ataca junto, uma oitava abaixo.
            n.amplitude = ataques
                .iter()
                .filter(|(inicio, _)| (inicio - n.inicio_s).abs() < 0.08)
                .fold(n.amplitude, |maior, &(_, a)| maior.max(a));
        }
    }
}

fn subiu(som: &Audio, nota: &NotaPolifonica) -> bool {
    let (mut quadros, mut acima) = (0u32, 0u32);
    let mut t = nota.inicio_s;
    while t < nota.fim_s + CHEGADA_S {
        if let Some(desvio) = altura(som, t, nota.midi) {
            quadros += 1;
            acima += u32::from(desvio >= SUBIU);
        }
        t += PASSO_S;
    }
    quadros > 0 && acima as f32 >= DOS_QUADROS * quadros as f32
}

/// O pico mais forte em volta da nota, em semitons acima dela. `None` quando o
/// mais forte está na borda: é outra nota.
fn altura(som: &Audio, t: f32, midi: u8) -> Option<f32> {
    let taxa = som.taxa as f32;
    let tamanho = (JANELA_S * taxa) as usize;
    let inicio = ((t * taxa) as usize).saturating_sub(tamanho / 2);
    let trecho = som.amostras.get(inicio..inicio + tamanho)?;
    let janelado: Vec<f32> = trecho
        .iter()
        .enumerate()
        .map(|(i, v)| {
            let fase = std::f32::consts::TAU * i as f32 / tamanho as f32;
            v * (0.5 - 0.5 * fase.cos())
        })
        .collect();
    // De um semitom abaixo a dois acima, de dez em dez cents.
    let forcas: Vec<f32> = (-10..=20)
        .map(|passo| {
            let nota = f32::from(midi) + passo as f32 / 10.0;
            let hz = 440.0 * 2.0f32.powf((nota - 69.0) / 12.0);
            goertzel(&janelado, hz / taxa)
        })
        .collect();
    let (i, &pico) = forcas
        .iter()
        .enumerate()
        .max_by(|a, b| a.1.total_cmp(b.1))?;
    (pico > 0.0 && i > 0 && i + 1 < forcas.len()).then(|| (i as f32 - 10.0) / 10.0)
}

/// A potência do sinal numa frequência, em ciclos por amostra.
fn goertzel(sinal: &[f32], ciclos: f32) -> f32 {
    let k = 2.0 * (std::f32::consts::TAU * ciclos).cos();
    let (mut a, mut b) = (0.0f32, 0.0f32);
    for &x in sinal {
        (a, b) = (x + k * a - b, a);
    }
    a * a + b * b - k * a * b
}

#[cfg(test)]
mod testes {
    use super::{NotaPolifonica, corrigir};
    use crate::wav::Audio;

    const TAXA: u32 = 22_050;

    /// Meio segundo de um tom que vai de `de` a `ate` (notas MIDI) no começo.
    fn tom(de: f32, ate: f32) -> Audio {
        let mut fase = 0.0f32;
        let amostras = (0..TAXA / 2)
            .map(|i| {
                let parte = (i as f32 / TAXA as f32 / 0.15).min(1.0);
                let nota = de + (ate - de) * parte;
                fase +=
                    std::f32::consts::TAU * 440.0 * 2.0f32.powf((nota - 69.0) / 12.0) / TAXA as f32;
                fase.sin() * 0.3
            })
            .collect();
        Audio {
            taxa: TAXA,
            canais: 1,
            amostras,
            metadados: std::collections::HashMap::new(),
        }
    }

    fn lida(som: &Audio) -> u8 {
        let mut notas = [NotaPolifonica {
            inicio_s: 0.02,
            fim_s: 0.3,
            midi: 73,
            amplitude: 1.0,
            ataque: 0.0,
            pico: 0.0,
            preenchimento: 0.0,
        }];
        corrigir(&mut notas, som, 0);
        notas[0].midi
    }

    #[test]
    fn o_bend_de_do_para_re_nao_vira_do_sustenido() {
        assert_eq!(lida(&tom(72.0, 74.0)), 74);
    }

    #[test]
    fn o_do_sustenido_parado_fica() {
        assert_eq!(lida(&tom(73.0, 73.0)), 73);
    }
}
