//! A melodia cantada, uma nota por vez, seguida pela afinação do stem vocal.
//!
//! Cada quadro dá alguns candidatos de altura (YIN, de Cheveigné e Kawahara,
//! 2002) e um caminho de menor custo escolhe entre eles: trocar de nota custa,
//! e por isso o vibrato e o erro de oitava de um quadro não viram nota.

use super::leitura;
use crate::pitch_polifonico::NotaPolifonica;
use crate::wav::Audio;

/// Si bemol 1 a Dó 6: do baixo cantando ao agudo do soprano.
const GRAVE: u8 = 40;
const AGUDO: u8 = 84;
const FMIN_HZ: f32 = 80.0;
const FMAX_HZ: f32 = 1_100.0;
const JANELA: usize = 768;
const SALTO: usize = 256;
/// Custo de um quadro sem altura: acima disto o candidato é ruído.
const SEM_ALTURA: f32 = 0.32;
const TROCA_DE_NOTA: f32 = 0.9;
const POR_SEMITOM: f32 = 0.08;
const ENTRA_OU_SAI: f32 = 0.25;
/// Quadro abaixo desta fração do volume dos fortes é respiração ou vazamento.
const PISO_DE_VOLUME: f32 = 0.12;
const NOTA_MINIMA_S: f32 = 0.13;
/// O canto não salta uma sétima e volta: longe disto do que se canta em volta,
/// a oitava foi lida errada.
const LONGE: f32 = 7.0;
const EM_VOLTA_S: f32 = 4.0;
/// Pausa menor que isto entre duas notas iguais é a mesma nota.
const EMENDA_S: f32 = 0.07;

/// As alturas possíveis de um quadro, em semitons MIDI, com o custo de cada uma
/// (a diferença normalizada do YIN: 0 é periódico, 1 é ruído).
fn candidatos(quadro: &[f32], taxa: f32) -> Vec<(f32, f32)> {
    let de = (taxa / FMAX_HZ) as usize;
    let ate = ((taxa / FMIN_HZ) as usize).min(quadro.len() - JANELA - 1);
    let mut d = vec![0.0f32; ate + 2];
    for (lag, saida) in d.iter_mut().enumerate().skip(1) {
        *saida = quadro[..JANELA]
            .iter()
            .zip(&quadro[lag..lag + JANELA])
            .map(|(a, b)| (a - b) * (a - b))
            .sum();
    }
    let mut soma = 0.0;
    for (lag, v) in d.iter_mut().enumerate().skip(1) {
        soma += *v;
        *v = if soma > 0.0 {
            *v * lag as f32 / soma
        } else {
            1.0
        };
    }
    let mut saida = Vec::new();
    for lag in de.max(2)..=ate {
        let (a, b, c) = (d[lag - 1], d[lag], d[lag + 1]);
        if b < 0.6 && b <= a && b < c {
            let curva = a - 2.0 * b + c;
            let desloca = if curva.abs() > f32::EPSILON {
                (0.5 * (a - c) / curva).clamp(-0.5, 0.5)
            } else {
                0.0
            };
            let hz = taxa / (lag as f32 + desloca);
            // Entre períodos iguais vale o mais curto: o dobro é a oitava abaixo.
            let custo = b + 0.02 * (lag as f32 / ate as f32);
            saida.push((69.0 + 12.0 * (hz / 440.0).log2(), custo));
        }
    }
    saida
}

/// O caminho de menor custo: uma nota (ou nenhuma, `None`) por quadro.
fn caminho(quadros: &[Vec<(f32, f32)>]) -> Vec<Option<u8>> {
    const NOTAS: usize = (AGUDO - GRAVE + 1) as usize;
    // O estado NOTAS é o quadro sem altura.
    let local = |candidatos: &[(f32, f32)], estado: usize| -> f32 {
        if estado == NOTAS {
            return SEM_ALTURA;
        }
        let midi = f32::from(GRAVE) + estado as f32;
        candidatos
            .iter()
            .map(|&(m, custo)| custo + 1.5 * (m - midi) * (m - midi))
            .fold(1.0, f32::min)
    };
    let troca = |de: usize, para: usize| -> f32 {
        match (de == para, de == NOTAS || para == NOTAS) {
            (true, _) => 0.0,
            (false, true) => ENTRA_OU_SAI,
            (false, false) => TROCA_DE_NOTA + POR_SEMITOM * de.abs_diff(para) as f32,
        }
    };
    let mut custo = [0.0f32; NOTAS + 1];
    let mut veio: Vec<[u8; NOTAS + 1]> = Vec::with_capacity(quadros.len());
    for candidatos in quadros {
        let mut novo = [0.0f32; NOTAS + 1];
        let mut de_onde = [0u8; NOTAS + 1];
        for (para, (n, o)) in novo.iter_mut().zip(de_onde.iter_mut()).enumerate() {
            let (melhor, de) = custo
                .iter()
                .enumerate()
                .map(|(de, &c)| (c + troca(de, para), de))
                .min_by(|a, b| a.0.total_cmp(&b.0))
                .unwrap_or((0.0, NOTAS));
            *n = melhor + local(candidatos, para);
            *o = de as u8;
        }
        custo = novo;
        veio.push(de_onde);
    }
    let mut estado = custo
        .iter()
        .enumerate()
        .min_by(|a, b| a.1.total_cmp(b.1))
        .map_or(NOTAS, |m| m.0);
    let mut saida = vec![None; quadros.len()];
    for (i, de_onde) in veio.iter().enumerate().rev() {
        saida[i] = (estado < NOTAS).then(|| GRAVE + estado as u8);
        estado = usize::from(de_onde[estado]);
    }
    saida
}

/// As notas de um caminho: corridas da mesma altura, emendadas e sem as curtas
/// demais, que são o escorregar de uma nota para outra.
fn notas(alturas: &[Option<u8>], passo_s: f32) -> Vec<NotaPolifonica> {
    let mut corridas: Vec<(usize, usize, u8)> = Vec::new();
    for (i, altura) in alturas.iter().enumerate() {
        let Some(midi) = *altura else { continue };
        match corridas.last_mut() {
            Some(c) if c.2 == midi && (i - c.1) as f32 * passo_s <= EMENDA_S => c.1 = i + 1,
            _ => corridas.push((i, i + 1, midi)),
        }
    }
    corridas
        .into_iter()
        .filter(|c| (c.1 - c.0) as f32 * passo_s >= NOTA_MINIMA_S)
        .map(|(de, ate, midi)| NotaPolifonica {
            inicio_s: de as f32 * passo_s,
            fim_s: ate as f32 * passo_s,
            midi,
            amplitude: 1.0,
            ataque: 0.0,
            pico: 0.0,
            preenchimento: 0.0,
        })
        .collect()
}

/// Traz para perto da mediana do trecho a nota lida uma oitava fora.
fn na_oitava_do_trecho(notas: &mut [NotaPolifonica]) {
    let lidas: Vec<(f32, u8, f32)> = notas
        .iter()
        .map(|n| (n.inicio_s, n.midi, n.fim_s - n.inicio_s))
        .collect();
    for n in notas {
        let mut em_volta: Vec<(u8, f32)> = lidas
            .iter()
            .filter(|l| (l.0 - n.inicio_s).abs() <= EM_VOLTA_S)
            .map(|l| (l.1, l.2))
            .collect();
        em_volta.sort_by_key(|l| l.0);
        // Mediana pesada pela duração: a nota longa é a que se ouviu bem.
        let metade = em_volta.iter().map(|l| l.1).sum::<f32>() / 2.0;
        let mut soma = 0.0;
        let Some(meio) = em_volta.iter().find_map(|&(midi, d)| {
            soma += d;
            (soma >= metade).then_some(f32::from(midi))
        }) else {
            continue;
        };
        while f32::from(n.midi) - meio > LONGE {
            n.midi -= 12;
        }
        while meio - f32::from(n.midi) > LONGE {
            n.midi += 12;
        }
    }
}

/// Lê a melodia do stem vocal.
pub(crate) fn melodia(audio: &Audio) -> Vec<NotaPolifonica> {
    // Metade da taxa basta para a voz e custa um quarto.
    let amostras: Vec<f32> = audio
        .amostras
        .chunks_exact(2)
        .map(|p| 0.5 * (p[0] + p[1]))
        .collect();
    let taxa = audio.taxa as f32 / 2.0;
    let largura = JANELA + (taxa / FMIN_HZ) as usize + 2;
    if amostras.len() <= largura {
        return Vec::new();
    }
    let inicios: Vec<usize> = (0..amostras.len() - largura).step_by(SALTO).collect();
    let volume: Vec<f32> = inicios
        .iter()
        .map(|&i| {
            let t = &amostras[i..i + JANELA];
            (t.iter().map(|v| v * v).sum::<f32>() / JANELA as f32).sqrt()
        })
        .collect();
    let mut ordem = volume.clone();
    ordem.sort_by(f32::total_cmp);
    let piso = PISO_DE_VOLUME * ordem[ordem.len() * 9 / 10];
    let quadros: Vec<Vec<(f32, f32)>> = inicios
        .iter()
        .zip(&volume)
        .map(|(&i, &v)| {
            if v > piso {
                candidatos(&amostras[i..i + largura], taxa)
            } else {
                Vec::new()
            }
        })
        .collect();
    let mut lidas = notas(&caminho(&quadros), SALTO as f32 / taxa);
    na_oitava_do_trecho(&mut lidas);
    // O quadro começa antes do que ele mede.
    let atraso = (JANELA / 2) as f32 / taxa;
    for n in &mut lidas {
        n.inicio_s += atraso;
        n.fim_s += atraso;
    }
    // Sílabas repetidas na mesma altura: o ataque separa.
    leitura::dividir_nos_ataques(&lidas, &leitura::ataques(&audio.amostras, audio.taxa))
}

#[cfg(test)]
mod testes {
    use super::melodia;
    use crate::wav::Audio;

    #[test]
    fn o_vibrato_e_uma_nota_so_e_a_oitava_fica() {
        let taxa = 44_100u32;
        let mut fase = 0.0f32;
        // Lá 3 com vibrato de um quarto de tom e harmônico forte; depois Dó 4.
        let amostras: Vec<f32> = (0..taxa * 2)
            .map(|i| {
                let t = i as f32 / taxa as f32;
                let centro = if t < 1.0 { 220.0 } else { 261.63 };
                let hz = centro * 2f32.powf(0.4 * (std::f32::consts::TAU * 5.5 * t).sin() / 12.0);
                fase += std::f32::consts::TAU * hz / taxa as f32;
                0.3 * fase.sin() + 0.25 * (2.0 * fase).sin()
            })
            .collect();
        let audio = Audio {
            taxa,
            canais: 1,
            amostras,
            metadados: Default::default(),
        };
        let alturas: Vec<u8> = melodia(&audio).iter().map(|n| n.midi).collect();
        assert_eq!(alturas, [57, 60]);
    }
}
