//! O envelope da onda para a grade do Estudo (E-005 F3.4).
//!
//! A tela não lê áudio: ela pede os **picos** por balde e desenha. Reduzir aqui,
//! num lugar só, evita que a mesma conta de envelope (e o mesmo custo de
//! decodificação) apareça em cada widget.

use crate::wav::Audio;

/// O maior número de baldes que a grade pede.
///
/// 1024 cobre a largura de um tablet em pixels lógicos com folga; acima disso o
/// envelope deixa de ser leitura e vira ruído de desenho.
pub const MAX_BALDES: u32 = 1024;

/// O envelope de pico por balde, em `[0, 1]`.
///
/// Cada balde é o **maior valor absoluto** das amostras que caem nele — o pico,
/// não a média: a média de um trecho de bateria encolhe o ataque e a grade some.
/// Áudio vazio devolve baldes zerados; `baldes` é limitado a [`MAX_BALDES`].
#[must_use]
pub fn picos(audio: &Audio, baldes: u32) -> Vec<f32> {
    let baldes = usize::try_from(baldes.min(MAX_BALDES)).unwrap_or(1);
    if baldes == 0 {
        return Vec::new();
    }
    let mut picos = vec![0.0_f32; baldes];
    if audio.amostras.is_empty() {
        return picos;
    }
    for (i, amostra) in audio.amostras.iter().enumerate() {
        let balde = i * baldes / audio.amostras.len();
        let balde = balde.min(baldes - 1);
        let valor = amostra.abs();
        if valor > picos[balde] {
            picos[balde] = valor;
        }
    }
    for pico in &mut picos {
        *pico = pico.clamp(0.0, 1.0);
    }
    picos
}

#[cfg(test)]
mod tests {
    use super::*;

    fn audio(amostras: Vec<f32>) -> Audio {
        Audio {
            taxa: 48_000,
            canais: 1,
            amostras,
            metadados: std::collections::HashMap::new(),
        }
    }

    #[test]
    fn o_pico_do_balde_e_o_ataque_nao_a_media() {
        // Um balde com um ataque isolado no meio de silêncio: o envelope tem de
        // marcar 1.0 — a média daria ~0.1 e o ataque sumiria do desenho.
        let mut amostras = vec![0.0; 100];
        amostras[50] = 1.0;
        let picos = picos(&audio(amostras), 10);
        assert_eq!(picos.len(), 10);
        assert!(
            (picos[5] - 1.0).abs() < f32::EPSILON,
            "balde do ataque: {}",
            picos[5]
        );
        assert!(picos[0] < f32::EPSILON);
    }

    #[test]
    fn senoide_constante_da_o_mesmo_pico_em_todos_os_baldes() {
        let amostras: Vec<f32> = (0..4800).map(|i| (i as f32 * 0.5).sin() * 0.5).collect();
        let picos = picos(&audio(amostras), 100);
        let esperado = 0.5;
        for (i, pico) in picos.iter().enumerate() {
            assert!(
                (*pico - esperado).abs() < 0.01,
                "balde {i}: {pico} != {esperado}"
            );
        }
    }

    #[test]
    fn audio_vazio_devolve_baldes_zerados() {
        let picos = picos(&audio(Vec::new()), 8);
        assert_eq!(picos, vec![0.0; 8]);
    }

    #[test]
    fn pedir_mais_baldes_que_o_maximo_e_limitado() {
        let picos = picos(&audio(vec![0.5; 10]), 5_000);
        assert_eq!(picos.len(), MAX_BALDES as usize);
    }

    #[test]
    fn amostras_menos_que_baldes_nao_estoura() {
        // 3 amostras em 10 baldes: os primeiros baldes recebem amostra e o
        // índice nunca passa do fim (a divisão inteira cairia em 0 várias vezes).
        let picos = picos(&audio(vec![0.2, 0.4, 0.6]), 10);
        assert_eq!(picos.len(), 10);
        assert!(picos[0] >= 0.2);
        assert_eq!(picos[9], 0.0);
    }
}
