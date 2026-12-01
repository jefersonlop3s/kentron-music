//! Afinador por corda (ADR-0026; E-005 F5.1).
//!
//! Mede **o desvio de cada corda ao alvo**, em cents, e o desvio **global** da
//! gravação. É uma pergunta de **afinação** — *"cada corda está no lugar?"* — e
//! **não** de identidade de instrumento: a ADR-0019 segue bloqueada e este módulo
//! não a reabre (não afirma família nem instrumento).
//!
//! O motor recebe **frequências-alvo** (o catálogo de afinações é dado da
//! apresentação). O método é **autocorrelação com interpolação parabólica**
//! (a mesma de `structure`/`percussao`), com a **busca de lag restrita a uma
//! janela em torno do alvo** (± 1,5 semitom) — é o que evita o erro de oitava
//! que já derrubou três estimadores (ADR-0019). Sem periodicidade, a corda
//! **abstém**: o motor não inventa corda.

use crate::spectrum::Spectrogram;
use crate::wav::Audio;

/// Meia-janela de busca ao redor do alvo, em semitons. Estreita de propósito:
/// meio semitom é o limite em que "desafinado" vira "outra altura" (o mesmo
/// limite que a `desvio_de_afinacao` documenta) e uma busca larga cairia na
/// oitava.
const MEIA_JANELA_SEMITONS: f32 = 1.5;

/// Autocorrelação normalizada mínima para aceitar o quadro como periódico.
const PISO_PERIODICIDADE: f32 = 0.30;

/// Dispersão (MAD, em cents) máxima das leituras de uma corda. Uma **corda** de
/// verdade dá sempre a mesma altura; um **mix** dá alturas espalhadas (a banda
/// pega o parcial mais forte de cada trecho). Acima disto, **abstém** — medir sem
/// estabilidade seria inventar corda (medido num mix: dispersões de dezenas de
/// cents).
const LIMITE_DISPENSAO: f32 = 15.0;

/// Tamanho do quadro de análise, em amostras.
const QUADRO: usize = 4096;

/// Teto de quadros analisados por corda (custo limitado em gravação longa).
const MAX_QUADROS: usize = 4000;

/// Leitura de uma corda.
#[derive(Debug, Clone, PartialEq)]
pub struct Corda {
    /// Frequência-alvo (a da afinação escolhida).
    pub alvo_hz: f32,
    /// Frequência medida. `None` = **abstenção** (nenhuma periodicidade no alvo).
    pub medido_hz: Option<f32>,
    /// Desvio em cents (positivo = agudo). `None` = abstenção.
    pub cents: Option<f32>,
    /// Fração dos quadros com energia e periodicidade válidas (0,0–1,0).
    pub confianca: f32,
    /// Dispersão (MAD) das leituras por quadro, em cents. Alta = a banda não tem
    /// uma altura estável (mix) e a leitura é **abstida**.
    pub dispersao_cents: f32,
}

/// Resultado do afinador.
#[derive(Debug, Clone)]
pub struct AfinacaoMedida {
    /// Desvio **global** da gravação, em cents (mediana dos picos; 0 = A440).
    pub global_cents: f32,
    /// Uma leitura por corda-alvo, na ordem recebida.
    pub cordas: Vec<Corda>,
}

/// Mede a afinação da gravação contra os alvos (Hz) da afinação escolhida.
#[must_use]
pub fn medir(audio: &Audio, alvos_hz: &[f32]) -> AfinacaoMedida {
    let global_cents = if audio.amostras.is_empty() {
        0.0
    } else {
        let espectro = Spectrogram::new(audio, 4096, 1024);
        espectro.desvio_de_afinacao(audio.taxa) * 100.0
    };
    let cordas = alvos_hz
        .iter()
        .map(|alvo| medir_corda(&audio.amostras, audio.taxa, *alvo))
        .collect();
    AfinacaoMedida {
        global_cents,
        cordas,
    }
}

/// Fração mínima da energia do quadro que precisa estar na banda do alvo para
/// aceitar a leitura. É a **porta espectral**: sem ela, a autocorrelação acha
/// periodicidade de *outra* nota dentro da janela de lag e inventa uma corda
/// (medido: um lá 440 Hz virava E2).
const PISO_BANDA: f32 = 0.05;

/// Coeficientes de um band-pass RBJ (2ª ordem, ganho unitário no pico).
fn biquad_banda(f0: f32, taxa: u32, q: f32) -> (f32, f32, f32, f32, f32) {
    let w0 = 2.0 * std::f32::consts::PI * f0 / taxa as f32;
    let alpha = w0.sin() / (2.0 * q);
    let a0 = 1.0 + alpha;
    (
        alpha / a0,
        0.0,
        -alpha / a0,
        -2.0 * w0.cos() / a0,
        (1.0 - alpha) / a0,
    )
}

/// Aplica um biquad (forma direta II transposta) ao sinal inteiro.
fn filtrar(amostras: &[f32], c: (f32, f32, f32, f32, f32)) -> Vec<f32> {
    let (b0, b1, b2, a1, a2) = c;
    let mut z1 = 0.0f32;
    let mut z2 = 0.0f32;
    amostras
        .iter()
        .map(|&x| {
            let y = b0 * x + z1;
            z1 = b1 * x - a1 * y + z2;
            z2 = b2 * x - a2 * y;
            y
        })
        .collect()
}

/// Autocorrelação **não-viciada** no lag `lag` (divide por `N − lag`).
///
/// A versão viciada (dividir por `N`) multiplica a curva por `(N−lag)/N`, um
/// declive que empurra o pico para lag menor — medido: **+6,6 cents** de erro em
/// E2. Sem o declive, o pico cai onde a periodicidade realmente está.
fn autocorrelacao(quadro: &[f32], lag: usize) -> f32 {
    if lag == 0 || lag >= quadro.len() {
        return 0.0;
    }
    let n = quadro.len() - lag;
    let mut acc = 0.0f32;
    for k in 0..n {
        acc += quadro[k] * quadro[k + lag];
    }
    acc / n as f32
}

/// Mede uma corda: filtra na banda do alvo, varre os quadros e devolve a mediana.
fn medir_corda(amostras: &[f32], taxa: u32, alvo_hz: f32) -> Corda {
    let abster = Corda {
        alvo_hz,
        medido_hz: None,
        cents: None,
        confianca: 0.0,
        dispersao_cents: 0.0,
    };
    if amostras.is_empty() || alvo_hz <= 0.0 || taxa == 0 {
        return abster;
    }
    let lag_central = taxa as f32 / alvo_hz;
    let fator = 2f32.powf(MEIA_JANELA_SEMITONS / 12.0);
    let lag_min = (lag_central / fator).floor().max(2.0) as usize;
    let lag_max = (lag_central * fator).ceil() as usize;

    // Band-pass de 4ª ordem (dois biquads Q=3 em cascata): a banda cobre os
    // ±1,5 semitons do alvo e rejeita o resto (uma nota 2 oitavas acima some).
    let c = biquad_banda(alvo_hz, taxa, 3.0);
    let passa1 = filtrar(amostras, c);
    let filtrado = filtrar(&passa1, c);

    let salto = QUADRO / 4;
    let mut desvios: Vec<f32> = Vec::new();
    let mut quadros_uteis = 0usize;

    let mut inicio = 0usize;
    let mut analisados = 0usize;
    while inicio + QUADRO <= amostras.len() && analisados < MAX_QUADROS {
        let orig = &amostras[inicio..inicio + QUADRO];
        let banda = &filtrado[inicio..inicio + QUADRO];
        let energia_orig: f32 = orig.iter().map(|x| x * x).sum();
        let energia_banda: f32 = banda.iter().map(|x| x * x).sum();
        if energia_orig > 1e-6 {
            quadros_uteis += 1;
            // Porta: a banda do alvo precisa carregar parte da energia.
            if energia_banda > PISO_BANDA * energia_orig {
                if let Some(cents) = tom_do_quadro(banda, taxa, alvo_hz, lag_min, lag_max) {
                    desvios.push(cents);
                }
            }
        }
        inicio += salto;
        analisados += 1;
    }

    if desvios.is_empty() {
        return abster;
    }
    desvios.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
    let cents = desvios[desvios.len() / 2];
    // Dispersão (MAD) das leituras: a **estabilidade** da altura na banda.
    let mut desvios_abs: Vec<f32> = desvios.iter().map(|d| (d - cents).abs()).collect();
    desvios_abs.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
    let dispersao_cents = desvios_abs[desvios_abs.len() / 2];
    let confianca = desvios.len() as f32 / quadros_uteis.max(1) as f32;
    // Porta de estabilidade: banda espalhada (mix) não é uma corda — abstém.
    if dispersao_cents > LIMITE_DISPENSAO {
        return Corda {
            alvo_hz,
            medido_hz: None,
            cents: None,
            confianca,
            dispersao_cents,
        };
    }
    let medido_hz = alvo_hz * 2f32.powf(cents / 1200.0);
    Corda {
        alvo_hz,
        medido_hz: Some(medido_hz),
        cents: Some(cents),
        confianca,
        dispersao_cents,
    }
}

/// Desvio (cents) do F0 do quadro, ou `None` se não há periodicidade no alvo.
fn tom_do_quadro(
    quadro: &[f32],
    taxa: u32,
    alvo_hz: f32,
    lag_min: usize,
    lag_max: usize,
) -> Option<f32> {
    let teto = lag_max.min(quadro.len() - 1);
    if teto <= lag_min + 1 {
        return None;
    }
    let r0 = quadro.iter().map(|x| x * x).sum::<f32>() / quadro.len() as f32;
    if r0 <= f32::EPSILON {
        return None;
    }
    let normalizada = |lag: usize| autocorrelacao(quadro, lag) / r0;
    let mut melhor = (lag_min, f32::MIN);
    for lag in lag_min..=teto {
        let valor = normalizada(lag);
        if valor > melhor.1 {
            melhor = (lag, valor);
        }
    }
    if melhor.1 < PISO_PERIODICIDADE {
        return None;
    }
    // Interpolação parabólica do pico → lag sub-amostra.
    let lag = if melhor.0 > lag_min && melhor.0 < teto {
        let a = normalizada(melhor.0 - 1);
        let b = melhor.1;
        let c = normalizada(melhor.0 + 1);
        let denom = a - 2.0 * b + c;
        if denom.abs() > f32::EPSILON {
            (melhor.0 as f32 + 0.5 * (a - c) / denom)
                .clamp(melhor.0 as f32 - 0.5, melhor.0 as f32 + 0.5)
        } else {
            melhor.0 as f32
        }
    } else {
        melhor.0 as f32
    };
    if lag <= 0.0 {
        return None;
    }
    let f0 = taxa as f32 / lag;
    Some(1200.0 * (f0 / alvo_hz).log2())
}

#[cfg(test)]
mod testes {
    use super::*;
    use std::collections::HashMap;

    fn audio_de(amostras: Vec<f32>, taxa: u32) -> Audio {
        Audio {
            metadados: HashMap::new(),
            amostras,
            taxa,
            canais: 1,
        }
    }

    fn senoide(f0: f32, taxa: u32, dur_s: f32) -> Vec<f32> {
        let n = (taxa as f32 * dur_s) as usize;
        (0..n)
            .map(|i| (2.0 * std::f32::consts::PI * f0 * i as f32 / taxa as f32).sin())
            .collect()
    }

    /// Corda dedilhada sintética: série harmônica com decaimento (mais perto do
    /// real que um seno puro, e ainda com verdade conhecida).
    fn corda_dedilhada(f0: f32, taxa: u32, dur_s: f32) -> Vec<f32> {
        let n = (taxa as f32 * dur_s) as usize;
        (0..n)
            .map(|i| {
                let t = i as f32 / taxa as f32;
                let mut s = 0.0f32;
                for k in 1..=8 {
                    s += (1.0 / k as f32)
                        * (2.0 * std::f32::consts::PI * f0 * k as f32 * t).sin()
                        * (-t / (0.6 / k as f32)).exp();
                }
                s
            })
            .collect()
    }

    const E2: f32 = 82.406_89;
    const A2: f32 = 110.0;
    const D3: f32 = 146.832_38;
    const G3: f32 = 195.997_72;
    const B3: f32 = 246.941_65;
    const E4: f32 = 329.627_56;
    const CORDAS: [f32; 6] = [E2, A2, D3, G3, B3, E4];

    #[test]
    fn tom_exato_de_cada_corda_da_zero_cents() {
        for alvo in CORDAS {
            let audio = audio_de(senoide(alvo, 44_100, 1.0), 44_100);
            let r = medir(&audio, &[alvo]);
            let c = r.cordas[0].cents.expect("deveria medir");
            assert!(c.abs() <= 5.0, "alvo {alvo} Hz deu {c:+.2} cents");
        }
    }

    #[test]
    fn altura_instavel_abstem_por_dispersao() {
        // Alterna entre +40 e −40 cents a cada 0,1 s: a banda tem energia, mas
        // **não** uma altura estável — o afinador abstém em vez de escolher a
        // média (é o caso de um mix, medido com dezenas de cents de dispersão).
        let alvo = 440.0f32;
        let taxa = 44_100u32;
        let bloco = (taxa as f32 * 0.1) as usize;
        let acima = alvo * 2f32.powf(40.0 / 1200.0);
        let abaixo = alvo * 2f32.powf(-40.0 / 1200.0);
        let mut amostras: Vec<f32> = Vec::new();
        for b in 0..24 {
            let f = if b % 2 == 0 { acima } else { abaixo };
            let base = amostras.len();
            for i in 0..bloco {
                let t = (base + i) as f32 / taxa as f32;
                amostras.push((2.0 * std::f32::consts::PI * f * t).sin());
            }
        }
        let r = medir(&audio_de(amostras, taxa), &[alvo]);
        assert!(
            r.cordas[0].medido_hz.is_none(),
            "altura instável não pode virar leitura (dispersão {:.1})",
            r.cordas[0].dispersao_cents
        );
    }

    #[test]
    fn tom_desafinado_de_vinte_cents_e_detectado() {
        for alvo in CORDAS {
            let desafinado = alvo * 2f32.powf(20.0 / 1200.0);
            let audio = audio_de(senoide(desafinado, 44_100, 1.0), 44_100);
            let r = medir(&audio, &[alvo]);
            let c = r.cordas[0].cents.expect("deveria medir");
            assert!(
                (c - 20.0).abs() <= 5.0,
                "alvo {alvo} Hz, afinado +20¢, mediu {c:+.2} cents"
            );
        }
    }

    #[test]
    fn corda_dedilhada_e_medida_no_alvo() {
        for alvo in CORDAS {
            let audio = audio_de(corda_dedilhada(alvo, 44_100, 1.5), 44_100);
            let r = medir(&audio, &[alvo]);
            let c = r.cordas[0].cents.expect("deveria medir");
            assert!(c.abs() <= 5.0, "corda {alvo} Hz deu {c:+.2} cents");
        }
    }

    #[test]
    fn silencio_abstem() {
        let audio = audio_de(vec![0.0; 44_100], 44_100);
        let r = medir(&audio, &CORDAS);
        for corda in &r.cordas {
            assert!(corda.medido_hz.is_none(), "silêncio não pode medir corda");
            assert_eq!(corda.confianca, 0.0);
        }
    }

    #[test]
    fn tom_fora_da_janela_alvo_abstem_em_vez_de_mentir() {
        // Um lá 440 não é nenhuma das cordas de E standard: dentro de ±1,5
        // semitom dos alvos não há periodicidade ⇒ abstenção (não um palpite).
        let audio = audio_de(senoide(440.0, 44_100, 1.0), 44_100);
        let r = medir(&audio, &CORDAS);
        for (i, corda) in r.cordas.iter().enumerate() {
            assert!(
                corda.medido_hz.is_none(),
                "corda {i} (alvo {}) não deveria medir um 440 Hz",
                corda.alvo_hz
            );
        }
    }

    #[test]
    fn global_de_um_la_440_e_zero() {
        let audio = audio_de(senoide(440.0, 44_100, 1.0), 44_100);
        let r = medir(&audio, &[]);
        assert!(
            r.global_cents.abs() <= 5.0,
            "440 Hz deu global {:+.2} cents",
            r.global_cents
        );
    }

    #[test]
    fn global_detecta_desafinacao_de_25_cents() {
        let f = 440.0 * 2f32.powf(25.0 / 1200.0);
        let audio = audio_de(senoide(f, 44_100, 1.0), 44_100);
        let r = medir(&audio, &[]);
        assert!(
            (r.global_cents - 25.0).abs() <= 5.0,
            "global mediu {:+.2} cents (esperado ~+25)",
            r.global_cents
        );
    }
}
