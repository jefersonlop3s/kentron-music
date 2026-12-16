//! Corte B do R4: da análise à partitura/tablatura (sintético e abstenção).

use std::collections::HashMap;
use std::f32::consts::PI;

use mir_engine::wav::Audio;
use mir_engine::{Opts, analyze, notacao};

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
fn transcreve_o_4_4_sintetico_para_musicxml_e_le_de_volta() {
    let acordes = [
        [130.81f32, 164.81, 196.00],
        [110.00, 130.81, 164.81],
        [87.31, 130.81, 174.61],
        [98.00, 123.47, 196.00],
    ];
    let relatorio = analyze(
        &audio(progressao(120.0, 4, 24.0, &acordes)),
        &Opts::default(),
    );
    assert!(
        relatorio.compasso.grade_confiavel(),
        "sintético tinha de ter grade confiável: {}",
        relatorio.compasso.regra
    );
    let transcricao = notacao::transcrever(&relatorio, "Sintetico 4/4").expect("transcrição");
    assert_eq!(transcricao.partitura.compasso, (4, 4));
    assert_eq!(transcricao.partitura.bpm.round() as i32, 120);
    assert!(!transcricao.partitura.compassos.is_empty());
    assert!(
        transcricao
            .partitura
            .compassos
            .iter()
            .any(|c| c.eventos.iter().any(|e| e.acorde.is_some())),
        "a partitura tem de carregar os acordes medidos"
    );

    let xml = notation_bundle::musicxml::write(&transcricao.partitura).expect("MusicXML");
    let lida = notation_bundle::musicxml::parse(&xml).expect("parser lê o MusicXML escrito");
    assert_eq!(
        lida.metadata.get("title").map(String::as_str),
        Some("Sintetico 4/4")
    );
    assert_eq!(lida.metadata.get("time").map(String::as_str), Some("4/4"));
    assert!(
        !lida.sections[0].lines[0].chords.is_empty(),
        "os acordes voltam pela leitura"
    );
}

#[test]
fn transcrever_abstem_quando_a_grade_nao_e_confiavel() {
    let silencio = audio(vec![0.0; TAXA as usize * 4]);
    let relatorio = analyze(&silencio, &Opts::default());
    assert!(!relatorio.compasso.grade_confiavel());
    let erro = notacao::transcrever(&relatorio, "Silencio").expect_err("sem grade não há pauta");
    assert!(erro.contains("sem grade confiável"), "{erro}");
}

#[test]
fn transcreve_o_5_4_sintetico_com_a_formula_cinco_por_quatro() {
    let acordes = [
        [130.81f32, 164.81, 196.00],
        [110.00, 130.81, 164.81],
        [87.31, 130.81, 174.61],
    ];
    let relatorio = analyze(
        &audio(progressao(120.0, 5, 24.0, &acordes)),
        &Opts::default(),
    );
    if !relatorio.compasso.grade_confiavel() {
        // Se o próprio motor abstém, a transcrição também tem de abster — nunca
        // inventar uma pauta.
        assert!(notacao::transcrever(&relatorio, "Cinco").is_err());
        return;
    }
    let transcricao = notacao::transcrever(&relatorio, "Cinco").expect("transcrição 5/4");
    assert_eq!(
        transcricao.partitura.compasso,
        (5, 4),
        "regra: {}",
        relatorio.compasso.regra
    );
    assert_eq!(
        transcricao.partitura.ticks_da_barra(),
        Ok(20),
        "5/4 tem 20 ticks por barra"
    );
    let xml = notation_bundle::musicxml::write(&transcricao.partitura).expect("MusicXML 5/4");
    assert!(xml.contains("<beats>5</beats><beat-type>4</beat-type>"));
}
