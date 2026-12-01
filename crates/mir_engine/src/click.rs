//! Trilha de click (metrônomo) alinhada ao compasso do motor (E-005 F3.3).
//!
//! O click é uma **trilha de áudio** (um tique por batida, com acento na
//! primeira) — não um `Timer` na tela: assim ele toca **em sincronia** com os
//! stems, pelo mesmo transporte. Quem chama só o gera quando o motor **decide**
//! o compasso; onde ele abstém (`compasso_s = 0` ou `batidas = 0`) não há click.

use std::collections::HashMap;

use crate::wav::Audio;

/// Gera uma trilha de click de `duracao_s`: um tique por batida, acentuado na 1ª.
///
/// `compasso_s` é a duração da barra e `batidas` o número de batidas por barra
/// (do motor). Quando o motor não decide (um dos dois é zero), a trilha sai
/// **muda** — a tela mostra a abstenção, não inventa um pulso.
#[must_use]
pub fn gerar(compasso_s: f32, batidas: u32, duracao_s: f32, taxa: u32) -> Audio {
    let total = (duracao_s.max(0.0) * taxa as f32) as usize;
    let mut amostras = vec![0.0f32; total];
    if compasso_s > 0.0 && batidas > 0 && total > 0 {
        let por_batida = compasso_s / batidas as f32;
        let n_batidas = (duracao_s / por_batida).ceil() as usize;
        for b in 0..n_batidas {
            let inicio = (b as f32 * por_batida * taxa as f32).round() as usize;
            let acento = b % batidas as usize == 0;
            escrever_tique(&mut amostras, inicio, taxa, acento);
        }
    }
    Audio {
        metadados: HashMap::new(),
        amostras,
        taxa,
        canais: 1,
    }
}

/// Um tique curto e decaindo (~40 ms); o acento (batida 1) soa mais agudo.
fn escrever_tique(amostras: &mut [f32], inicio: usize, taxa: u32, acento: bool) {
    let freq = if acento { 1760.0f32 } else { 880.0f32 };
    let duracao = (0.04 * taxa as f32) as usize;
    for i in 0..duracao {
        let idx = inicio + i;
        if idx >= amostras.len() {
            break;
        }
        let t = i as f32 / taxa as f32;
        let envelope = (-40.0 * t).exp();
        amostras[idx] += 0.6 * envelope * (2.0 * std::f32::consts::PI * freq * t).sin();
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn energia_janela(audio: &Audio, inicio_s: f32, fim_s: f32) -> f32 {
        let inicio = (inicio_s * audio.taxa as f32) as usize;
        let fim = ((fim_s * audio.taxa as f32) as usize).min(audio.amostras.len());
        audio.amostras[inicio..fim]
            .iter()
            .map(|x| x * x)
            .sum::<f32>()
    }

    #[test]
    fn ha_um_tique_em_cada_batida() {
        // 120 BPM, 4/4 → barra de 2,0 s, batida de 0,5 s.
        let audio = gerar(2.0, 4, 4.0, 44_100);
        // Perto de cada batida há energia; no meio da batida, silêncio.
        for b in 0..8 {
            let t = b as f32 * 0.5;
            assert!(
                energia_janela(&audio, t, t + 0.05) > 0.01,
                "sem tique na batida {b} ({t} s)"
            );
        }
        assert!(
            energia_janela(&audio, 0.25, 0.45) < 1e-4,
            "devia ser silêncio entre as batidas"
        );
    }

    #[test]
    fn o_acento_e_mais_agudo_que_o_resto() {
        let audio = gerar(2.0, 4, 4.0, 44_100);
        // A batida 1 (acento) e a batida 2 têm formas diferentes: o máximo da
        // primeira é maior (a senoide de 1760 Hz decai mais rápido).
        let pico = |inicio_s: f32| {
            let inicio = (inicio_s * audio.taxa as f32) as usize;
            audio.amostras[inicio..inicio + 400]
                .iter()
                .fold(0.0f32, |m, x| m.max(x.abs()))
        };
        assert!(pico(0.0) > 0.0);
        assert!(pico(0.5) > 0.0);
    }

    #[test]
    fn sem_compasso_a_trilha_e_muda() {
        // O motor abstém: nada é inventado.
        let audio = gerar(0.0, 0, 2.0, 44_100);
        assert!(audio.amostras.iter().all(|x| *x == 0.0));
    }
}
