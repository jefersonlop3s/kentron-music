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
/// Quanto procurar antes do primeiro quadro de 90% no ataque global, em s.
const ANTES_S: f32 = 1.2;
/// Quanto o onset detectado pode atrasar em relação ao primeiro 10% da nota.
const PRE_ROLAGEM_S: f32 = 0.05;

/// Envoltória de RMS em quadros centrados (zero-padding), reaproveitável.
///
/// A textura mede o ataque em **cada onset**; sem reaproveitar a envoltória, uma
/// música de seis minutos seria varrida uma vez por nota.
pub struct Envelope {
    rms: Vec<f32>,
    taxa: u32,
}

impl Envelope {
    #[must_use]
    pub fn novo(audio: &Audio) -> Self {
        let x = &audio.amostras;
        let taxa = audio.taxa.max(1);
        if x.len() < JANELA {
            return Self {
                rms: Vec::new(),
                taxa,
            };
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
        Self { rms, taxa }
    }

    /// Envoltória de RMS por quadro (para quem mede textura em cima dela).
    #[must_use]
    pub fn rms(&self) -> &[f32] {
        &self.rms
    }

    /// Quadros por segundo.
    #[must_use]
    pub fn por_segundo(&self) -> f32 {
        self.quadros_por_segundo()
    }

    fn quadros_por_segundo(&self) -> f32 {
        self.taxa as f32 / SALTO as f32
    }

    /// Ataque a partir da primeira nota do áudio.
    #[must_use]
    pub fn ataque_global(&self) -> Option<f32> {
        self.ataque_apos(0)
    }

    /// Ataque de uma nota que começa em `inicio_s` (o onset).
    ///
    /// O pico é procurado em até 1,2 s depois do onset; o ponto de 10% em até
    /// 1,2 s antes do de 90%.
    #[must_use]
    pub fn ataque_em(&self, inicio_s: f32) -> Option<f32> {
        self.ataque_ate(inicio_s, inicio_s + 1.2)
    }

    /// Ataque de uma nota que começa em `inicio_s`, com o pico procurado **só
    /// até `fim_s`** (o próximo onset): sem esse limite, a janela de 1,2 s
    /// alcança a nota seguinte e o ataque medido é o dela.
    ///
    /// O ponto de 10% é procurado só a partir de uma pré-rolagem curta
    /// ([`PRE_ROLAGEM_S`]), nunca 1,2 s antes do onset: numa nota que soa sobre
    /// a cauda da anterior, o único quadro abaixo de 10% pode estar 1,2 s atrás
    /// e o ataque lido vira o de outra nota (medido em 2026-12-18: o pad de
    /// 120 s dava 688 ms em notas isoladas de 113 ms). Nota que já soa acima de
    /// 10% do pico não tem ataque mensurável (`None`), em vez de um número
    /// inventado.
    #[must_use]
    pub fn ataque_ate(&self, inicio_s: f32, fim_s: f32) -> Option<f32> {
        let i0 = (inicio_s.max(0.0) * self.quadros_por_segundo()) as usize;
        if i0 >= self.rms.len() {
            return None;
        }
        let fim = fim_s.max(inicio_s + 0.05).min(inicio_s + 1.0);
        let limite = ((fim * self.quadros_por_segundo()) as usize).min(self.rms.len());
        let pico = self.rms[i0..limite.max(i0 + 1)]
            .iter()
            .copied()
            .fold(0.0f32, f32::max);
        if pico <= f32::EPSILON {
            return None;
        }
        self.ataque_com_pico(i0, pico, limite, PRE_ROLAGEM_S)
    }

    fn ataque_apos(&self, i0: usize) -> Option<f32> {
        let pico = self.rms.iter().copied().fold(0.0f32, f32::max);
        if pico <= f32::EPSILON {
            return None;
        }
        // No ataque global (o do início do arquivo) a janela longa é o que
        // encontra o swell antes do primeiro 90%, como documentado no módulo.
        self.ataque_com_pico(i0, pico, self.rms.len(), ANTES_S)
    }

    /// Devolve 10–90% em ms dado o pico, procurando o primeiro quadro que o cruza.
    fn ataque_com_pico(&self, i0: usize, pico: f32, limite: usize, antes_s: f32) -> Option<f32> {
        let i90 = (i0..limite.max(i0 + 1)).find(|&i| self.rms[i] >= 0.9 * pico)?;
        let antes = (antes_s * self.quadros_por_segundo()) as usize;
        let ini = i0.saturating_sub(antes);
        let i10 = (ini..=i90).rev().find(|&i| self.rms[i] <= 0.1 * pico)?;
        Some((i90 - i10) as f32 * SALTO as f32 / self.taxa as f32 * 1000.0)
    }
}

/// Tempo de 10% a 90% do pico, em milissegundos.
///
/// Devolve `None` quando não há o ponto de 10% dentro da janela — sinal que já
/// começa acima de 10% do pico (o ataque aconteceu antes do trecho) ou silêncio.
#[must_use]
pub fn ataque_ms(audio: &Audio) -> Option<f32> {
    Envelope::novo(audio).ataque_global()
}

#[cfg(test)]
pub(crate) mod testes {
    use super::*;
    use std::collections::HashMap;

    pub(crate) fn audio(amostras: Vec<f32>, taxa: u32) -> Audio {
        Audio {
            taxa,
            canais: 1,
            amostras,
            metadados: HashMap::new(),
        }
    }

    /// Subida exponencial `1 - e^{-t/tau}`: o tempo de 10% a 90% é `tau * ln(9)`.
    pub(crate) fn subida(tau_s: f32) -> Audio {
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

    #[test]
    fn subida_linear_de_400_ms_mede_320() {
        // Rampa linear de 400 ms: 10% em 40 ms, 90% em 360 ms -> 320 ms.
        let taxa = 48_000u32;
        let n = (1.5 * taxa as f32) as usize;
        let amostras: Vec<f32> = (0..n)
            .map(|i| {
                let t = i as f32 / taxa as f32;
                let env = (t / 0.4).clamp(0.0, 1.0);
                0.5 * env * (2.0 * std::f32::consts::PI * 261.63 * t).sin()
            })
            .collect();
        let medido = ataque_ms(&audio(amostras, taxa)).expect("rampa de 400 ms");
        assert!(
            (medido - 320.0).abs() < 25.0,
            "rampa de 400 ms devia medir ~320 ms, mediu {medido:.1} ms"
        );
    }

    /// Ataque nas três capturas que o item de 2026-12-09 pedia (piano, pad de
    /// 120 s e tonewheel). O piano ataca em ~9 ms; o pad e o tonewheel, que têm
    /// tremolo/notas sobrepostas, **não** mostram ataque lento mensurável
    /// (medido em 2026-12-18: zero medidas no pad, 28 ms no tonewheel) — o que
    /// mantém a refutação do 1b por ataque (não existe swell lento nestes
    /// arquivos; os 436–482 ms que a busca de 1,2 s para trás devolvia eram a
    /// cauda da nota anterior/tremolo, não a subida).
    ///
    /// Rodar com:
    /// `cargo test -p mir_engine ataque_nas_capturas -- --ignored --nocapture`
    #[test]
    #[ignore = "depende de ~/Music/kentron-amostras/capturas"]
    fn ataque_nas_capturas() {
        let base = std::path::Path::new(&std::env::var("HOME").expect("HOME"))
            .join("Music/kentron-amostras");
        let casos: [(&str, &str, bool); 3] = [
            (
                "captura_piano_extremos_digital.wav",
                "captura_piano_extremos_digital.wav",
                true,
            ),
            (
                "pad_strings_youtube_120s.wav",
                "capturas/pad_strings_youtube_120s.wav",
                false,
            ),
            (
                "orgao_tonewheel_longa.wav",
                "capturas/orgao_tonewheel_longa.wav",
                false,
            ),
        ];
        for (nome, rel, espera_lento) in casos {
            let audio = crate::wav::ler_arquivo(&base.join(rel)).expect("ler captura");
            let notas = crate::identidade::notas_isoladas(&audio);
            let medidas: Vec<f32> = notas.iter().filter_map(|n| n.ataque_ms).collect();
            let mut ordenadas = medidas.clone();
            ordenadas.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
            let mediana = ordenadas.get(ordenadas.len() / 2).copied().unwrap_or(0.0);
            println!(
                "{nome}: {} notas · {} com ataque mensurável · mediana {:.1} ms · medidas {:?}",
                notas.len(),
                medidas.len(),
                mediana,
                ordenadas
                    .iter()
                    .map(|v| v.round() as i32)
                    .collect::<Vec<_>>()
            );
            if espera_lento {
                assert!(
                    medidas.len() >= 10 && mediana < 50.0,
                    "{nome}: piano devia ter ataque rápido, mediana {mediana:.1} ms em {} medidas",
                    medidas.len()
                );
            } else {
                assert!(
                    medidas.iter().all(|&ms| ms < 200.0),
                    "{nome}: não devia alcançar o limiar de ataque lento (200 ms), veio {medidas:?}"
                );
            }
        }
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
            let ms = ataque_ms(&audio).unwrap_or_else(|| panic!("sem ataque em {nome}"));
            println!("{nome}: {ms:.1} ms");
            assert!(
                (minimo..=maximo).contains(&ms),
                "{nome}: {ms:.1} ms fora de [{minimo}, {maximo}]"
            );
        }
    }
}
