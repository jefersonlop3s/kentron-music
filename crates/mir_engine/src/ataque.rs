//! Ataque de uma nota: o tempo de subida de 10% a 90% do pico.
//!
//! É a feature de **textura** que separa o que é golpeado do que é sustentado —
//! medido no material de referência (2026-12-04): piano 6,7 ms, violão 9,3 ms,
//! metais 10–12 ms, coro `straight` 132 ms, pads 140–385 ms, órgão 579 ms. Não
//! depende de F0 única, então vale também para naipe (onde o vibrato não vale).
//!
//! A janela de busca começa **1,2 s antes do primeiro quadro que cruza 90% do
//! pico**: o *swell* de um naipe ou de um órgão passa de meio segundo, e uma
//! janela curta devolveria "0 ms" — erro que o medidor de bancada cometeu antes de
//! ser corrigido. Usar o pico **global** erra quando a nota não decai (numa senoide
//! estável o máximo cai no fim e a janela perde a subida).

use crate::wav::Audio;

/// Janela da envoltória de RMS, em amostras (5,3 ms a 48 kHz).
const JANELA: usize = 256;
/// Salto entre quadros (0,67 ms a 48 kHz).
const SALTO: usize = 32;
/// Quanto procurar antes do pico, em segundos.
const ANTES_S: f32 = 1.2;

/// Tempo de 10% a 90% do pico, em milissegundos.
///
/// Devolve `None` quando não há o ponto de 10% dentro da janela — sinal que já
/// começa acima de 10% do pico (o ataque aconteceu antes do trecho) ou silêncio.
#[must_use]
pub fn ataque_ms(audio: &Audio) -> Option<f32> {
    let x = &audio.amostras;
    if x.len() < JANELA || audio.taxa == 0 {
        return None;
    }
    // Quadro CENTRADO com zero-padding, como o `librosa.feature.rms(center=True)`:
    // sem o padding, o primeiro quadro de uma nota já carrega parte da subida e o
    // ponto de 10% some para ataques rápidos.
    let margem = (JANELA / 2) as isize;
    let n = x.len() / SALTO + 1;
    let mut rms = Vec::with_capacity(n);
    for i in 0..n {
        let inicio = i * SALTO;
        let mut energia = 0.0f32;
        for j in 0..JANELA as isize {
            let idx = inicio as isize + j - margem;
            if idx >= 0 && (idx as usize) < x.len() {
                let v = x[idx as usize];
                energia += v * v;
            }
        }
        rms.push((energia / JANELA as f32).sqrt());
    }
    let pico = rms.iter().copied().fold(0.0f32, f32::max);
    if pico <= f32::EPSILON {
        return None;
    }
    // O PRIMEIRO quadro que cruza 90% do pico é o ataque — usar o pico global
    // erra quando a nota não decai (numa senoide estável o máximo cai no fim e a
    // janela de busca perde a subida).
    let i90 = rms.iter().position(|&v| v >= 0.9 * pico)?;
    let por_segundo = audio.taxa as f32 / SALTO as f32;
    let ini = i90.saturating_sub((ANTES_S * por_segundo) as usize);
    let i10 = (ini..=i90).rev().find(|&i| rms[i] <= 0.1 * pico)?;
    Some((i90 - i10) as f32 * SALTO as f32 / audio.taxa as f32 * 1000.0)
}

#[cfg(test)]
mod testes {
    use super::*;
    use std::collections::HashMap;

    fn audio(amostras: Vec<f32>, taxa: u32) -> Audio {
        Audio {
            taxa,
            canais: 1,
            amostras,
            metadados: HashMap::new(),
        }
    }

    /// Subida exponencial `1 - e^{-t/tau}`: o tempo de 10% a 90% é `tau * ln(9)`.
    fn subida(tau_s: f32) -> Audio {
        let taxa = 48_000u32;
        let n = (1.5 * taxa as f32) as usize;
        let amostras = (0..n)
            .map(|i| {
                let t = i as f32 / taxa as f32;
                0.5 * (1.0 - (-t / tau_s).exp()) * (2.0 * std::f32::consts::PI * 261.63 * t).sin()
            })
            .collect();
        audio(amostras, taxa)
    }

    #[test]
    fn o_ataque_mede_de_dez_a_noventa_por_cento() {
        // tau = 20 ms -> 10-90% = 44,0 ms (abaixo da janela de 5,3 ms não há
        // ponto de 10% para medir: o limite do método fica declarado)
        let rapido = ataque_ms(&subida(0.020)).expect("ataque rápido");
        assert!((rapido - 44.0).abs() < 10.0, "rápido: {rapido} ms");

        // tau = 100 ms -> 10-90% = 220 ms
        let lento = ataque_ms(&subida(0.100)).expect("ataque lento");
        assert!((lento - 220.0).abs() < 25.0, "lento: {lento} ms");
    }

    #[test]
    fn sinal_que_ja_comeca_no_pico_nao_inventa_ataque() {
        // amplitude cheia desde a primeira amostra: não há ponto de 10% na janela
        let taxa = 48_000u32;
        let amostras = (0..taxa as usize)
            .map(|i| 0.5 * (2.0 * std::f32::consts::PI * 261.63 * i as f32 / taxa as f32).sin())
            .collect();
        assert_eq!(ataque_ms(&audio(amostras, taxa)), None);
    }

    #[test]
    fn silencio_nao_tem_ataque() {
        assert_eq!(ataque_ms(&audio(vec![0.0; 4096], 48_000)), None);
    }

    /// Prova no material real de referência (2026-12-04). Rodar com:
    /// `cargo test -p mir_engine -- --ignored ataque_de_amostras`
    #[test]
    #[ignore = "depende de ~/Music/kentron-amostras"]
    fn ataque_de_amostras_reais() {
        let base = std::path::Path::new(&std::env::var("HOME").expect("HOME"))
            .join("Music/kentron-amostras");
        let casos: [(&str, f32, f32); 4] = [
            ("piano_C4.wav", 3.0, 15.0),
            ("violao_C4.wav", 5.0, 25.0),
            ("metal_C4.wav", 3.0, 40.0),
            ("orgao_C4.wav", 200.0, 1200.0),
        ];
        for (nome, minimo, maximo) in casos {
            let caminho = base.join(nome);
            let audio = crate::wav::ler_arquivo(&caminho).expect("ler amostra");
            let ms = ataque_ms(&audio)
                .unwrap_or_else(|| panic!("sem ataque em {nome}"));
            println!("{nome}: {ms:.1} ms");
            assert!(
                (minimo..=maximo).contains(&ms),
                "{nome}: {ms:.1} ms fora de [{minimo}, {maximo}]"
            );
        }
    }
}
