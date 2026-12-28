//! Onde o stem vocal traz fala (a ministração) e não canto.
//!
//! No canto a altura para nas notas; na fala ela desliza o tempo todo. Os
//! limiares foram ajustados em duas músicas.

use super::{Grade, Nota};
use crate::wav::Audio;

const PASSO_S: f32 = 0.02;
const JANELA_S: f32 = 0.041;
/// Uma nota firme dura pelo menos 200 ms (dez quadros).
const FIRME: usize = 10;
/// Semitons em volta da mediana dentro dos quais a altura está parada.
const PARADA: f32 = 0.7;
/// Fração firme do que soa até a qual o compasso parece falado.
const FALADO: f32 = 0.25;
/// Menos que isto seguido pode ser canto rasgado ou com efeito: a quatro
/// compassos um refrão de rock passava por fala.
const COMPASSOS: usize = 6;

/// Semitons (MIDI) de um quadro, pela autocorrelação; `None` sem altura.
fn altura(x: &[f32], taxa: f32, janela: usize) -> Option<f32> {
    let (de, ate) = ((taxa / 600.0) as usize, (taxa / 75.0) as usize);
    if x.len() < janela + ate {
        return None;
    }
    let energia = |a: &[f32]| a.iter().map(|v| v * v).sum::<f32>();
    let e = energia(&x[..janela]);
    // Abaixo de -46 dB não há quem cante nem fale.
    if e < janela as f32 * 2.5e-5 {
        return None;
    }
    let r: Vec<f32> = (de..ate)
        .map(|lag| {
            let y = &x[lag..lag + janela];
            let produto: f32 = x[..janela].iter().zip(y).map(|(a, b)| a * b).sum();
            produto / (e * energia(y)).sqrt().max(f32::EPSILON)
        })
        .collect();
    let topo = r.iter().copied().fold(0.0, f32::max);
    if topo < 0.6 {
        return None;
    }
    // O primeiro pico perto do maior evita a oitava de baixo.
    let mut k = r.iter().position(|&v| v >= 0.9 * topo)?;
    while k + 1 < r.len() && r[k + 1] > r[k] {
        k += 1;
    }
    Some(69.0 + 12.0 * (taxa / (de + k) as f32 / 440.0).log2())
}

/// Quais quadros estão numa nota firme.
fn firmes(alturas: &[Option<f32>]) -> Vec<bool> {
    let mut saida = vec![false; alturas.len()];
    let mut de = 0;
    while de < alturas.len() {
        let mut nota: Vec<f32> = alturas[de].into_iter().collect();
        while let Some(Some(a)) = alturas.get(de + nota.len()).filter(|_| !nota.is_empty()) {
            let mut ordem = nota.clone();
            ordem.sort_by(f32::total_cmp);
            if (a - ordem[ordem.len() / 2]).abs() >= PARADA {
                break;
            }
            nota.push(*a);
        }
        if nota.len() >= FIRME {
            saida[de..de + nota.len()].fill(true);
        }
        de += nota.len().max(1);
    }
    saida
}

/// Os trechos falados, em compassos `de..ate`, a partir do que soa e do que é
/// firme a cada compasso (`None`: quase não soa, e não conta nem separa).
fn trechos(compassos: &[Option<f32>]) -> Vec<(u32, u32)> {
    let mut saida = Vec::new();
    let (mut de, mut ate, mut soando, mut mudos) = (0, 0, 0usize, 0usize);
    for (c, &firme) in compassos.iter().chain([&Some(1.0)]).enumerate() {
        match firme {
            Some(f) if f <= FALADO => {
                if soando == 0 {
                    de = c;
                }
                (ate, soando, mudos) = (c + 1, soando + 1, 0);
            }
            None if mudos == 0 => mudos = 1,
            _ => {
                if soando >= COMPASSOS {
                    saida.push((de as u32, ate as u32));
                }
                (soando, mudos) = (0, 0);
            }
        }
    }
    saida
}

/// Os compassos falados do stem vocal, em trechos `de..ate`.
pub(super) fn falados(audio: &Audio, grade: &Grade) -> Vec<(u32, u32)> {
    // Um sexto da taxa basta para a fundamental da voz.
    let amostras: Vec<f32> = audio
        .amostras
        .chunks(6)
        .map(|c| c.iter().sum::<f32>() / c.len() as f32)
        .collect();
    let taxa = audio.taxa as f32 / 6.0;
    let janela = (JANELA_S * taxa) as usize;
    let passo = ((PASSO_S * taxa) as usize).max(1);
    let alturas: Vec<Option<f32>> = (0..amostras.len() / passo)
        .map(|i| altura(&amostras[i * passo..], taxa, janela))
        .collect();
    let firme = firmes(&alturas);
    let quadro = |c: u32| {
        let t = grade.segundo(c * grade.ticks_compasso);
        ((t.max(0.0) * taxa / passo as f32) as usize).min(alturas.len())
    };
    let por_compasso: Vec<Option<f32>> = (0..grade.compassos)
        .map(|c| {
            let (a, b) = (quadro(c), quadro(c + 1));
            let soa = (a..b).filter(|&i| alturas[i].is_some()).count();
            let paradas = (a..b).filter(|&i| firme[i]).count();
            (soa * 5 > (b - a).max(1)).then(|| paradas as f32 / soa as f32)
        })
        .collect();
    trechos(&por_compasso)
}

/// Uma frase com um quarto das notas fora da harmonia, ou mais, não é melodia.
/// Nas três gravações sem ministração cantada nenhuma frase passa de um quinto.
const ESTRANHAS: usize = 4;

/// Fora do tom **e** fora do acorde que soa: o empréstimo harmônico cantado em
/// cima do acorde não conta.
fn estranha(nota: &Nota, acordes: &[Nota], quintas: i8) -> bool {
    let tonica = (i32::from(quintas) * 7).rem_euclid(12);
    let acorde = acordes
        .iter()
        .find(|a| (a.inicio..a.fim).contains(&nota.inicio));
    nota.midis.iter().any(|&midi| {
        let grau = (i32::from(midi) - tonica).rem_euclid(12);
        ![0, 2, 4, 5, 7, 9, 11].contains(&grau)
            && !acorde.is_some_and(|a| a.midis.iter().any(|&m| m % 12 == midi % 12))
    })
}

fn desafina(notas: &[Nota], acordes: &[Nota], quintas: i8) -> bool {
    let estranhas = notas
        .iter()
        .filter(|n| estranha(n, acordes, quintas))
        .count();
    estranhas * ESTRANHAS >= notas.len()
}

/// A fala entoada tem altura firme e passa por canto. Se o que vem logo depois
/// de um trecho falado, até a voz calar por dois compassos, desafina, ainda é a
/// ministração.
pub(super) fn estender(
    falados: &mut [(u32, u32)],
    voz: &[Nota],
    acordes: &[Nota],
    quintas: i8,
    ticks_compasso: u32,
) {
    for i in 0..falados.len() {
        let proximo = falados.get(i + 1).map_or(u32::MAX, |&(de, _)| de);
        let mut ate = falados[i].1;
        let mut segue = Vec::new();
        for n in voz {
            let c = n.inicio / ticks_compasso;
            if c < falados[i].1 {
                continue;
            }
            if c >= proximo || c > ate + 1 {
                break;
            }
            ate = c + 1;
            segue.push(n.clone());
        }
        if segue.len() >= 8 && desafina(&segue, acordes, quintas) {
            falados[i].1 = ate;
        }
    }
}

/// Ao vivo se ora, se exorta e se desafina sem fala antes: sai a frase (o que
/// se canta sem parar por meio compasso) que desafina, e a nota curta estranha
/// solta, cujo tempo passa à nota seguinte quando as duas são ligadas.
pub(super) fn afinadas(
    voz: Vec<Nota>,
    acordes: &[Nota],
    quintas: i8,
    ticks_compasso: u32,
) -> Vec<Nota> {
    let colcheia = ticks_compasso / 8;
    let mut saida: Vec<Nota> = Vec::new();
    let mut de = 0;
    while de < voz.len() {
        let mut ate = de + 1;
        while ate < voz.len() && voz[ate].inicio < voz[ate - 1].fim + ticks_compasso / 2 {
            ate += 1;
        }
        let frase = &voz[de..ate];
        de = ate;
        if frase.len() >= 4 && desafina(frase, acordes, quintas) {
            continue;
        }
        let mut herdado: Option<(u32, u32)> = None;
        for nota in frase {
            if nota.fim - nota.inicio <= colcheia && estranha(nota, acordes, quintas) {
                let inicio = herdado
                    .filter(|&(_, fim)| fim == nota.inicio)
                    .map_or(nota.inicio, |(inicio, _)| inicio);
                herdado = Some((inicio, nota.fim));
                continue;
            }
            let mut nota = nota.clone();
            if let Some((inicio, fim)) = herdado.take() {
                if fim == nota.inicio {
                    nota.inicio = inicio;
                }
            }
            saida.push(nota);
        }
    }
    saida
}

/// Voz que vazou para um instrumento: a nota estranha que repete, na mesma
/// hora, o que saiu da voz e que só aquele stem traz. A que dois stems tocam é
/// música. Cada instrumento vem com o número do stem de onde foi lido.
pub(super) fn sem_vazamento(
    instrumentos: &mut [(u8, &mut Vec<Nota>)],
    tiradas: &[Nota],
    acordes: &[Nota],
    quintas: i8,
) {
    let soa = |a: &Nota, b: &Nota, midi: u8| {
        a.inicio < b.fim && b.inicio < a.fim && a.midis.iter().any(|&m| m % 12 == midi % 12)
    };
    let tocadas: Vec<(u8, Nota)> = instrumentos
        .iter()
        .flat_map(|(stem, notas)| notas.iter().map(|n| (*stem, n.clone())))
        .collect();
    for (stem, notas) in instrumentos.iter_mut() {
        for nota in notas.iter_mut() {
            let quando = nota.clone();
            nota.midis.retain(|&midi| {
                let esta = Nota {
                    midis: vec![midi],
                    ..quando.clone()
                };
                !(estranha(&esta, acordes, quintas)
                    && tiradas.iter().any(|t| soa(t, &quando, midi))
                    && !tocadas
                        .iter()
                        .any(|(outro, n)| outro != stem && soa(n, &quando, midi)))
            });
        }
        notas.retain(|n| !n.midis.is_empty());
    }
}

#[cfg(test)]
mod testes {
    use super::{Nota, afinadas, estender, firmes, sem_vazamento, trechos};

    #[test]
    fn so_sai_do_instrumento_o_que_vazou_da_voz() {
        let nota = |inicio: u32, midis: &[u8]| Nota {
            inicio,
            fim: inicio + 4,
            midis: midis.to_vec(),
        };
        // Em Ré bemol, o Sol (67) desafinado saiu da voz nos tempos 0 e 8.
        let tiradas = [nota(0, &[67]), nota(8, &[67])];
        // No 0 só o teclado o traz; no 8 a guitarra toca também; no 16 é o
        // teclado tocando um Sol que ninguém cantou.
        let mut teclado = vec![nota(0, &[65, 67]), nota(8, &[79]), nota(16, &[67])];
        let mut guitarra = vec![nota(8, &[55])];
        sem_vazamento(
            &mut [(0, &mut teclado), (1, &mut guitarra)],
            &tiradas,
            &[],
            -5,
        );
        let midis: Vec<Vec<u8>> = teclado.iter().map(|n| n.midis.clone()).collect();
        assert_eq!(midis, [vec![65], vec![79], vec![67]]);
        assert_eq!(guitarra.len(), 1);
    }

    #[test]
    fn a_fala_entoada_segue_a_ministracao_e_o_canto_nao() {
        let nota = |compasso: u32, midi: u8| Nota {
            inicio: compasso * 16,
            fim: compasso * 16 + 4,
            midis: vec![midi],
        };
        // Em Ré bemol (cinco bemóis), Sol (67) é de fora e Fá (65) é do tom.
        // O compasso 14 vem depois de dois calados e não conta.
        let entoada: Vec<Nota> = (10..13)
            .flat_map(|c| [nota(c, 67), nota(c, 67), nota(c, 65)])
            .chain([nota(15, 67)])
            .collect();
        let mut falados = [(2, 10)];
        estender(&mut falados, &entoada, &[], -5, 16);
        assert_eq!(falados, [(2, 13)]);

        let cantada: Vec<Nota> = (10..13)
            .flat_map(|c| [nota(c, 65), nota(c, 68), nota(c, 70)])
            .collect();
        let mut falados = [(2, 10)];
        estender(&mut falados, &cantada, &[], -5, 16);
        assert_eq!(falados, [(2, 10)]);
    }

    #[test]
    fn sai_a_frase_que_desafina_e_a_nota_curta_solta() {
        let nota = |inicio: u32, fim: u32, midi: u8| Nota {
            inicio,
            fim,
            midis: vec![midi],
        };
        // Ré bemol: Fá (65) e Lá bemol (68) são do tom; Sol (67) é estranho,
        // a não ser que o acorde o tenha.
        let voz = vec![
            // Frase boa com um Sol de semicolcheia antes do Lá bemol.
            nota(0, 4, 65),
            nota(4, 5, 67),
            nota(5, 8, 68),
            nota(8, 12, 65),
            nota(12, 16, 68),
            // Frase desafinada, sem fala antes.
            nota(32, 36, 67),
            nota(36, 40, 67),
            nota(40, 44, 65),
            nota(44, 48, 67),
        ];
        let vistas = |notas: Vec<Nota>| {
            notas
                .iter()
                .map(|n| (n.inicio, n.fim, n.midis[0]))
                .collect::<Vec<_>>()
        };
        assert_eq!(
            vistas(afinadas(voz.clone(), &[], -5, 16)),
            [(0, 4, 65), (4, 8, 68), (8, 12, 65), (12, 16, 68)]
        );
        // Com o acorde de Mi bemol maior soando, o Sol é do acorde e tudo fica.
        let acorde = [Nota {
            inicio: 0,
            fim: 48,
            midis: vec![63, 67, 70],
        }];
        assert_eq!(afinadas(voz, &acorde, -5, 16).len(), 9);
    }

    #[test]
    fn a_altura_que_desliza_nao_e_nota_firme() {
        let cantada = vec![Some(60.0); 20];
        assert!(firmes(&cantada).iter().all(|&f| f));
        let falada: Vec<Option<f32>> = (0..20).map(|i| Some(50.0 + i as f32 * 0.5)).collect();
        assert!(firmes(&falada).iter().all(|&f| !f));
    }

    #[test]
    fn so_um_trecho_longo_e_fala() {
        let fala = Some(0.1);
        let canto = Some(0.7);
        let compassos = [
            canto, fala, fala, fala, None, fala, fala, fala, canto, fala, fala, fala, fala, canto,
        ];
        assert_eq!(trechos(&compassos), [(1, 8)]);
    }
}
