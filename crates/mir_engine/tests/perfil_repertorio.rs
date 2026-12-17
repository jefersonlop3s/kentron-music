//! Perfil de repertório (ADR-0042): `Popular` usa os priors expressivos e
//! `Classico` é um caminho explícito sem eles; o relatório declara qual regime
//! produziu os campos.

use std::collections::HashMap;
use std::f32::consts::PI;

use mir_engine::wav::Audio;
use mir_engine::{Opts, PerfilRepertorio, analyze};

const TAXA: u32 = 44_100;

fn progressao(bpm: f32, compasso: u8, duracao_s: f32, acordes: &[[f32; 3]]) -> Vec<f32> {
    let n = (duracao_s * TAXA as f32) as usize;
    let mut v = vec![0.0f32; n];
    let periodo = 60.0 / bpm;
    let mut t = 0.0f32;
    let mut i = 0usize;
    while t < duracao_s {
        let acorde = acordes[i % acordes.len()];
        let compasso_s = periodo * f32::from(compasso.max(1));
        let fim = (t + compasso_s).min(duracao_s);
        let mut b = 0usize;
        while t + b as f32 * periodo < fim {
            let tb = t + b as f32 * periodo;
            let j0 = (tb * TAXA as f32) as usize;
            let j1 = ((tb + periodo) * TAXA as f32) as usize;
            for (k, amostra) in v.iter_mut().enumerate().take(j1.min(n)).skip(j0) {
                let tt = k as f32 / TAXA as f32 - tb;
                let env = (-4.0 * tt).exp();
                let mut s = 0.0;
                for h in 1..=6 {
                    s += env * (1.0 / h as f32) * (2.0 * PI * acorde[0] * h as f32 * tt).sin();
                }
                for &f in &acorde[1..] {
                    for h in 1..=4 {
                        s += 0.35 * env * (1.0 / h as f32) * (2.0 * PI * f * h as f32 * tt).sin();
                    }
                }
                *amostra += s;
            }
            b += 1;
        }
        t += compasso_s;
        i += 1;
    }
    let pico = v.iter().copied().fold(0.0f32, f32::max);
    if pico > 0.0 {
        for x in &mut v {
            *x /= pico;
        }
    }
    v
}

fn audio(amostras: Vec<f32>) -> Audio {
    Audio {
        taxa: TAXA,
        canais: 1,
        amostras,
        metadados: HashMap::new(),
    }
}

#[test]
fn classico_e_explicito_sem_grade_expressiva_nem_abstencao() {
    let acordes = [
        [130.81f32, 164.81, 196.00],
        [110.00, 130.81, 164.81],
        [87.31, 130.81, 174.61],
        [98.00, 123.47, 196.00],
    ];
    let audio = audio(progressao(120.0, 4, 16.0, &acordes));

    let popular = analyze(&audio, &Opts::default());
    assert_eq!(popular.perfil, PerfilRepertorio::Popular);
    assert!(
        popular.grade_ritmica.is_some(),
        "o perfil popular deve produzir grade expressiva no sintético"
    );
    assert!(!popular.chords.is_empty());

    let opts_classico = Opts {
        perfil_repertorio: PerfilRepertorio::Classico,
        ..Opts::default()
    };
    let classico = analyze(&audio, &opts_classico);
    assert_eq!(classico.perfil, PerfilRepertorio::Classico);
    assert!(
        classico.grade_ritmica.is_none(),
        "perfil clássico não empresta a grade expressiva popular"
    );
    assert!(
        classico.abstencoes.is_empty(),
        "perfil clássico não aplica o portão de abstenção do perfil popular"
    );
    assert!(
        classico
            .chords
            .iter()
            .all(|t| t.posicao_compasso.is_none() && t.deslocamento_tatum.is_none()),
        "sem grade expressiva não há posição/offset de tatum"
    );
    assert!(
        !classico.chords.is_empty(),
        "o modo clássico mantém o detector de acordes do caminho anterior"
    );
    assert!(popular.perfil.usa_priors_populares());
    assert!(!classico.perfil.usa_priors_populares());
}
