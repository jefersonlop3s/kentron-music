//! Bateria do stem: bumbo, caixa, tom e pratos, separados por fatoração do
//! espectro (NMF com modelos de partida que se ajustam à música).
//!
//! Cada peça tem a sua própria ativação, e por isso caixa e bumbo juntos saem
//! os dois. Continua sendo estimativa: virada rápida e prato de condução são o
//! que mais erra.

use super::{Grade, Nota, POR_SEMINIMA};
use crate::onset;
use crate::percussao::{BUMBO_ATE_HZ, BUMBO_DE_HZ, CAIXA_ATE_HZ, CAIXA_DE_HZ};
use crate::spectrum::Spectrogram;
use crate::wav::Audio;

/// Um ataque abaixo desta fração do forte da própria faixa é vazamento.
const PISO: f32 = 0.25;

/// Bandas em escala logarítmica em que o espectro é resumido.
const BANDAS: usize = 24;
const BANDA_DE_HZ: f32 = 30.0;
const BANDA_ATE_HZ: f32 = 16_000.0;
const VOLTAS: usize = 30;
/// Bumbo, caixa, tom e prato.
const PECAS_LIDAS: usize = 4;
/// Os números do bumbo e da caixa na percussão General MIDI.
const BUMBO_MIDI: u8 = 36;
const CAIXA_MIDI: u8 = 38;
/// Golpes de caixa em cima do tempo sem os quais o tempo 1 não muda.
const CAIXA_BASTANTE: usize = 32;
const BUMBO: usize = 0;
const CAIXA: usize = 1;
const TOM: usize = 2;
const PRATO: usize = 3;
/// Fração do golpe forte de cada peça abaixo da qual é vazamento de outra.
const PISO_DA_PECA: [f32; PECAS_LIDAS] = [0.15, 0.2, 0.35, 0.11];
/// Golpes da mesma peça a menos disto são um só.
const MESMO_GOLPE_S: f32 = 0.07;
/// Duas peças a menos disto soam juntas.
const JUNTAS_S: f32 = 0.035;
const CONTRA_O_BUMBO: f32 = 0.45;
/// Prato de ataque é golpe forte, que fica soando, em cima de um tempo.
const DE_ATAQUE: f32 = 0.8;
/// O prato que ainda tem isto da força 0,2 s depois está aberto.
const AINDA_SOA: f32 = 0.45;

pub(super) fn fortes(spectro: &Spectrogram, taxa: u32, de_hz: f32, ate_hz: f32) -> Vec<f32> {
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

/// Os tempos das batidas de bumbo e caixa, que marcam o lugar da grade.
pub(super) fn batidas(audio: &Audio) -> Vec<f32> {
    let spectro = Spectrogram::new(audio, 1024, 256);
    let mut saida = fortes(&spectro, audio.taxa, BUMBO_DE_HZ, BUMBO_ATE_HZ);
    saida.extend(fortes(&spectro, audio.taxa, CAIXA_DE_HZ, CAIXA_ATE_HZ));
    saida
}

/// Quantos tempos mover o tempo 1 para a caixa cair no 2 e no 4: `0` quando ela
/// já está lá ou não dá para saber.
///
/// Só decide com a batida de quatro inteira: a caixa nos dois tempos que hoje são
/// o 1 e o 3, e o bumbo mais no 2 e no 4. Caixa de um tempo só (meio-tempo) não
/// conta. Dos dois jeitos de acertar (um tempo ou três), vale o que tem mais
/// trocas do baixo no tempo 1.
pub(super) fn tempo_um(golpes: &[Nota], trocas: &[f32], grade: &Grade) -> u32 {
    let tempo = POR_SEMINIMA;
    if grade.ticks_compasso != 4 * tempo {
        return 0;
    }
    // O tempo do compasso em que o golpe cai, quando cai em cima de um.
    let tempo_de = |tick: u32| {
        let no_compasso = tick % grade.ticks_compasso;
        let resto = no_compasso % tempo;
        (resto == 0).then(|| (no_compasso / tempo) as usize)
    };
    let contar = |peca: u8| {
        let mut por_tempo = [0usize; 4];
        for t in golpes
            .iter()
            .filter(|g| g.midis.contains(&peca))
            .filter_map(|g| tempo_de(g.inicio))
        {
            por_tempo[t] += 1;
        }
        por_tempo
    };
    let (caixa, bumbo) = (contar(CAIXA_MIDI), contar(BUMBO_MIDI));
    let total: usize = caixa.iter().sum();
    let trocada = total >= CAIXA_BASTANTE
        && caixa[0] + caixa[2] >= 3 * (caixa[1] + caixa[3])
        && caixa[0].min(caixa[2]) * 4 >= total
        && bumbo[1] + bumbo[3] > bumbo[0] + bumbo[2];
    if !trocada {
        return 0;
    }
    let mut votos = [0usize; 4];
    for &t in trocas.iter().filter(|&&t| t >= grade.inicio_s) {
        if let Some(t) = tempo_de(grade.tick(t)) {
            votos[t] += 1;
        }
    }
    if votos[3] > votos[1] { 3 } else { 1 }
}

/// O que cada peça costuma ter em cada frequência, antes de ouvir a música.
fn modelo(peca: usize, hz: f32) -> f32 {
    let faixas: &[(f32, f32)] = match peca {
        BUMBO => &[
            (60.0, 0.8),
            (110.0, 1.0),
            (180.0, 0.35),
            (2_000.0, 0.02),
            (4_500.0, 0.08),
        ],
        CAIXA => &[
            (110.0, 0.04),
            (350.0, 1.0),
            (1_000.0, 0.45),
            (6_000.0, 0.6),
            (10_000.0, 0.35),
            (20_000.0, 0.15),
        ],
        TOM => &[(75.0, 0.1), (130.0, 0.6), (280.0, 1.0), (600.0, 0.4)],
        _ => &[
            (1_500.0, 0.005),
            (3_500.0, 0.1),
            (6_000.0, 0.45),
            (12_000.0, 1.0),
            (20_000.0, 0.8),
        ],
    };
    faixas.iter().find(|f| hz < f.0).map_or(0.01, |f| f.1)
}

/// A magnitude de cada banda em cada quadro, e o centro de cada banda.
fn em_bandas(spectro: &Spectrogram, taxa: u32) -> (Vec<Vec<f32>>, Vec<f32>) {
    let hz_por_bin = taxa as f32 / spectro.janela as f32;
    let bins = spectro.quadros.first().map_or(0, Vec::len);
    let razao = (BANDA_ATE_HZ / BANDA_DE_HZ).powf(1.0 / BANDAS as f32);
    let mut limites: Vec<(usize, usize)> = Vec::new();
    let mut centros = Vec::new();
    for b in 0..BANDAS {
        let de_hz = BANDA_DE_HZ * razao.powi(b as i32);
        let de = ((de_hz / hz_por_bin) as usize).min(bins);
        let ate = ((de_hz * razao / hz_por_bin) as usize).clamp(de + 1, bins.max(de + 1));
        // No grave várias bandas caem no mesmo bin: vale uma.
        if limites.last() != Some(&(de, ate)) && de < bins {
            limites.push((de, ate.min(bins)));
            centros.push(de_hz * razao.sqrt());
        }
    }
    let v = spectro
        .quadros
        .iter()
        .map(|q| {
            limites
                .iter()
                .map(|&(de, ate)| q[de..ate].iter().map(|m| m * m).sum::<f32>().sqrt())
                .collect()
        })
        .collect();
    (v, centros)
}

/// Quanto de cada peça há em cada quadro: `V ≈ H W`, com `W` partindo dos
/// modelos e se ajustando à música aos poucos.
fn ativacoes(v: &[Vec<f32>], centros: &[f32]) -> Vec<[f32; PECAS_LIDAS]> {
    let normalizar = |w: &mut Vec<f32>| {
        let soma: f32 = w.iter().sum::<f32>().max(f32::EPSILON);
        w.iter_mut().for_each(|x| *x /= soma);
    };
    let partida: [Vec<f32>; PECAS_LIDAS] = std::array::from_fn(|k| {
        let mut w = centros.iter().map(|&hz| modelo(k, hz)).collect();
        normalizar(&mut w);
        w
    });
    let mut w = partida.clone();
    let mut h = vec![[1.0f32; PECAS_LIDAS]; v.len()];
    let bandas = centros.len();
    let mut razao = vec![0.0f32; bandas];
    for volta in 0..VOLTAS {
        let mut soma_w = vec![[0.0f32; PECAS_LIDAS]; bandas];
        let mut soma_h = [0.0f32; PECAS_LIDAS];
        for (quadro, ativo) in v.iter().zip(h.iter_mut()) {
            for (b, r) in razao.iter_mut().enumerate() {
                let previsto: f32 = (0..PECAS_LIDAS).map(|k| ativo[k] * w[k][b]).sum();
                *r = quadro[b] / previsto.max(1e-9);
            }
            // Atualização multiplicativa da divergência KL; cada W soma 1.
            for k in 0..PECAS_LIDAS {
                ativo[k] *= (0..bandas).map(|b| w[k][b] * razao[b]).sum::<f32>();
                soma_h[k] += ativo[k];
                for b in 0..bandas {
                    soma_w[b][k] += ativo[k] * razao[b];
                }
            }
        }
        let preso = (1.0 - (volta + 1) as f32 / VOLTAS as f32).powi(4);
        for k in 0..PECAS_LIDAS {
            let mut lido: Vec<f32> = (0..bandas)
                .map(|b| w[k][b] * soma_w[b][k] / soma_h[k].max(1e-9))
                .collect();
            normalizar(&mut lido);
            for b in 0..bandas {
                w[k][b] = preso * partida[k][b] + (1.0 - preso) * lido[b];
            }
        }
    }
    h
}

/// Um golpe: o quadro do pico, o instante e a força (1 é um golpe forte).
#[derive(Clone, Copy)]
struct Golpe {
    quadro: usize,
    t: f32,
    forca: f32,
}

/// Os saltos da ativação de uma peça acima do que ela costuma vazar.
fn picos(h: &[f32], fps: f32, piso: f32) -> Vec<Golpe> {
    let salto: Vec<f32> = (0..h.len())
        .map(|i| (h[i] - h[i.saturating_sub(3)]).max(0.0))
        .collect();
    let mut ordem: Vec<f32> = salto.iter().copied().filter(|&v| v > 0.0).collect();
    ordem.sort_by(f32::total_cmp);
    let forte = ordem.get(ordem.len() * 99 / 100).copied().unwrap_or(0.0);
    if forte <= 1e-6 {
        return Vec::new();
    }
    let raio = (MESMO_GOLPE_S * fps) as usize;
    let perto = (0.5 * fps) as usize;
    let mut saida: Vec<Golpe> = Vec::new();
    for i in 0..salto.len() {
        let v = salto[i];
        let vizinhos = &salto[i.saturating_sub(raio)..(i + raio + 1).min(salto.len())];
        let ao_redor = &salto[i.saturating_sub(perto)..(i + perto + 1).min(salto.len())];
        let media = ao_redor.iter().sum::<f32>() / ao_redor.len() as f32;
        // O piso é do trecho e não só da música: parte calma também tem golpe.
        if v >= piso * forte
            && v > 2.5 * media
            && vizinhos.iter().all(|&u| u <= v)
            && saida.last().is_none_or(|g| i - g.quadro > raio)
        {
            saida.push(Golpe {
                quadro: i,
                t: i as f32 / fps,
                forca: v / forte,
            });
        }
    }
    saida
}

fn junto(golpes: &[Golpe], t: f32) -> Option<&Golpe> {
    golpes.iter().find(|g| (g.t - t).abs() <= JUNTAS_S)
}

/// Os golpes na grade: um evento por tick, com as peças que soam juntas.
pub(super) fn golpes(audio: &Audio, grade: &Grade) -> Vec<Nota> {
    let spectro = Spectrogram::new(audio, 1024, 256);
    let fps = spectro.quadros_por_segundo(audio.taxa);
    let (v, centros) = em_bandas(&spectro, audio.taxa);
    if v.is_empty() {
        return Vec::new();
    }
    let h = ativacoes(&v, &centros);
    let de = |k: usize| h.iter().map(|q| q[k]).collect::<Vec<f32>>();
    let prato_h = de(PRATO);
    let mut lidos: [Vec<Golpe>; PECAS_LIDAS] =
        std::array::from_fn(|k| picos(&de(k), fps, PISO_DA_PECA[k]));
    // Ajuste do quadro: a janela enxerga o ataque antes do começo dela.
    let atraso = 512.0 / audio.taxa as f32;
    for g in lidos.iter_mut().flatten() {
        g.t += atraso;
    }
    // O estalo de uma peça forte aparece fraco no modelo da outra.
    let bumbo = lidos[BUMBO].clone();
    // Com o bumbo junto, a caixa só vale se a sua ativação for perto da dele:
    // o estalo do bumbo aparece fraco no modelo da caixa.
    let ativacao = |g: &Golpe, k: usize| {
        h[g.quadro..(g.quadro + 6).min(h.len())]
            .iter()
            .map(|q| q[k])
            .fold(0.0, f32::max)
    };
    lidos[CAIXA].retain(|g| {
        junto(&bumbo, g.t).is_none() || ativacao(g, CAIXA) >= CONTRA_O_BUMBO * ativacao(g, BUMBO)
    });
    let caixa = lidos[CAIXA].clone();
    lidos[TOM].retain(|g| junto(&bumbo, g.t).is_none() && junto(&caixa, g.t).is_none());

    let soa = |g: &Golpe| {
        let trecho = |de_s: f32, ate_s: f32| {
            let i = |s: f32| (g.quadro + (s * fps) as usize).min(prato_h.len());
            &prato_h[i(de_s)..i(ate_s)]
        };
        let ataque = trecho(0.0, 0.05).iter().copied().fold(0.0, f32::max);
        let depois = trecho(0.17, 0.27);
        !depois.is_empty() && depois.iter().sum::<f32>() / depois.len() as f32 > AINDA_SOA * ataque
    };
    // Compasso em que quase todo golpe de prato fica soando é de condução.
    let compasso = |t: f32| grade.tick(t) / grade.ticks_compasso;
    let mut por_compasso = std::collections::BTreeMap::<u32, (u32, u32)>::new();
    for g in &lidos[PRATO] {
        let conta = por_compasso.entry(compasso(g.t)).or_default();
        conta.0 += u32::from(soa(g));
        conta.1 += 1;
    }
    let conducao = |t: f32| {
        por_compasso
            .get(&compasso(t))
            .is_some_and(|&(soam, todos)| todos >= 3 && soam * 5 >= todos * 3)
    };
    let (mut fechado, mut aberto, mut ataque, mut ride) =
        (Vec::new(), Vec::new(), Vec::new(), Vec::new());
    for g in &lidos[PRATO] {
        // Uma condução por compasso: trocar de prato a cada golpe não se lê.
        if soa(g) && g.forca >= DE_ATAQUE && grade.tick(g.t) % 4 == 0 {
            ataque.push(g.t);
        } else if conducao(g.t) {
            ride.push(g.t);
        } else if soa(g) && g.forca >= 0.4 {
            aberto.push(g.t);
        } else {
            fechado.push(g.t);
        }
    }
    let tempos = |k: usize| lidos[k].iter().map(|g| g.t).collect::<Vec<f32>>();
    na_grade(
        &[
            (BUMBO_MIDI, tempos(BUMBO)),
            (CAIXA_MIDI, tempos(CAIXA)),
            (45, tempos(TOM)),
            (42, fechado),
            (46, aberto),
            (49, ataque),
            (51, ride),
        ],
        grade,
    )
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
    use super::{Nota, na_grade, tempo_um};
    use crate::partitura_banda::Grade;

    #[test]
    fn os_golpes_juntos_viram_um_evento() {
        let grade = Grade {
            inicio_s: 0.0,
            tick_s: 0.125,
            ticks_compasso: 16,
            compassos: 2,
            tempos: &[],
            ticks_batida: 4,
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

    #[test]
    fn a_caixa_no_um_e_no_tres_move_o_tempo_um() {
        let grade = Grade {
            inicio_s: 0.0,
            tick_s: 0.125,
            ticks_compasso: 16,
            compassos: 32,
            tempos: &[],
            ticks_batida: 4,
        };
        let golpe = |inicio: u32, midi: u8| Nota {
            inicio,
            fim: inicio + 4,
            midis: vec![midi],
        };
        let batida = |caixa: [u32; 2], bumbo: [u32; 2]| -> Vec<Nota> {
            (0..32)
                .flat_map(|c| {
                    let em = c * 16;
                    [
                        golpe(em + caixa[0], 38),
                        golpe(em + caixa[1], 38),
                        golpe(em + bumbo[0], 36),
                        golpe(em + bumbo[1], 36),
                    ]
                })
                .collect()
        };
        // Já no 2 e no 4: fica.
        assert_eq!(tempo_um(&batida([4, 12], [0, 8]), &[], &grade), 0);
        // No 1 e no 3: anda um tempo, ou três quando o baixo troca lá.
        let trocada = batida([0, 8], [4, 12]);
        assert_eq!(tempo_um(&trocada, &[0.5, 2.5], &grade), 1);
        assert_eq!(tempo_um(&trocada, &[1.5, 3.5], &grade), 3);
        // Meio-tempo, com a caixa num tempo só, não decide.
        assert_eq!(tempo_um(&batida([0, 0], [4, 12]), &[], &grade), 0);
    }
}
