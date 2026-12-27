//! Bumbo, caixa e chimbal do stem de bateria, pelos ataques em três faixas.
//!
//! Não é leitura de bateria: tons, pratos de ataque e viradas caem numa das
//! três peças ou somem. Serve para o músico ver a condução da introdução.

use super::{Grade, Nota};
use crate::onset;
use crate::percussao::{BUMBO_ATE_HZ, BUMBO_DE_HZ, CAIXA_ATE_HZ, CAIXA_DE_HZ};
use crate::spectrum::Spectrogram;
use crate::wav::Audio;

const CHIMBAL_DE_HZ: f32 = 6_000.0;
const CHIMBAL_ATE_HZ: f32 = 12_000.0;
/// O ataque do bumbo é de banda larga e aparece também na faixa da caixa.
const COINCIDENCIA_S: f32 = 0.06;
/// Um ataque abaixo desta fração do forte da própria faixa é vazamento.
const PISO: f32 = 0.25;

fn fortes(spectro: &Spectrogram, taxa: u32, de_hz: f32, ate_hz: f32) -> Vec<f32> {
    let ataques = onset::detectar_banda(spectro, taxa, de_hz, ate_hz);
    let mut forcas: Vec<f32> = ataques.iter().map(|a| a.1).collect();
    forcas.sort_by(f32::total_cmp);
    let forte = forcas.get(forcas.len() * 9 / 10).copied().unwrap_or(0.0);
    ataques
        .into_iter()
        .filter(|a| a.1 >= PISO * forte)
        .map(|a| a.0)
        .collect()
}

/// Os golpes na grade: um evento por tick, com as peças que soam juntas.
pub(super) fn golpes(audio: &Audio, grade: &Grade) -> Vec<Nota> {
    let spectro = Spectrogram::new(audio, 1024, 256);
    let bumbo = fortes(&spectro, audio.taxa, BUMBO_DE_HZ, BUMBO_ATE_HZ);
    let caixa: Vec<f32> = fortes(&spectro, audio.taxa, CAIXA_DE_HZ, CAIXA_ATE_HZ)
        .into_iter()
        .filter(|c| !bumbo.iter().any(|b| (c - b).abs() <= COINCIDENCIA_S))
        .collect();
    let chimbal = fortes(&spectro, audio.taxa, CHIMBAL_DE_HZ, CHIMBAL_ATE_HZ);
    na_grade(&[(36, bumbo), (38, caixa), (42, chimbal)], grade)
}

fn na_grade(pecas: &[(u8, Vec<f32>)], grade: &Grade) -> Vec<Nota> {
    let mut por_tick: std::collections::BTreeMap<u32, Vec<u8>> = std::collections::BTreeMap::new();
    for (midi, tempos) in pecas {
        for &t in tempos {
            let midis = por_tick.entry(grade.tick(t)).or_default();
            if !midis.contains(midi) {
                midis.push(*midi);
            }
        }
    }
    let ticks: Vec<u32> = por_tick.keys().copied().collect();
    por_tick
        .into_iter()
        .enumerate()
        .map(|(i, (inicio, midis))| {
            // A peça dura até o golpe seguinte, no máximo um tempo.
            let fim = ticks
                .get(i + 1)
                .copied()
                .unwrap_or(inicio + 4)
                .min(inicio + 4);
            Nota { inicio, fim, midis }
        })
        .collect()
}

#[cfg(test)]
mod testes {
    use super::na_grade;
    use crate::partitura_banda::Grade;

    #[test]
    fn os_golpes_juntos_viram_um_evento() {
        let grade = Grade {
            inicio_s: 0.0,
            tick_s: 0.125,
            ticks_compasso: 16,
            compassos: 2,
        };
        let eventos = na_grade(
            &[
                (36, vec![0.0, 1.0]),
                (38, vec![0.5]),
                (42, vec![0.01, 0.25]),
            ],
            &grade,
        );
        let lidos: Vec<(u32, u32, Vec<u8>)> = eventos
            .into_iter()
            .map(|n| (n.inicio, n.fim, n.midis))
            .collect();
        assert_eq!(
            lidos,
            [
                (0, 2, vec![36, 42]),
                (2, 4, vec![42]),
                (4, 8, vec![38]),
                (8, 12, vec![36]),
            ]
        );
    }
}
