//! Leitura de cada stem em notas e a ida delas para a grade.

use std::path::Path;

use super::{Grade, Nota};
use crate::pitch_polifonico::NotaPolifonica;
use crate::{Opts, decode};

/// Nas sobreposições fica a nota de maior amplitude; a outra é aparada.
pub(super) fn uma_por_vez(mut notas: Vec<NotaPolifonica>) -> Vec<NotaPolifonica> {
    notas.sort_by(|a, b| b.amplitude.total_cmp(&a.amplitude));
    let mut ficam: Vec<NotaPolifonica> = Vec::new();
    for mut nota in notas {
        for k in &ficam {
            if nota.inicio_s < k.fim_s && k.inicio_s < nota.fim_s {
                if nota.inicio_s < k.inicio_s {
                    nota.fim_s = k.inicio_s;
                } else {
                    nota.inicio_s = k.fim_s;
                }
            }
        }
        if nota.fim_s - nota.inicio_s >= 0.08 {
            ficam.push(nota);
        }
    }
    ficam.sort_by(|a, b| a.inicio_s.total_cmp(&b.inicio_s));
    ficam
}

/// Baixo: o leitor de linha do próprio motor, que já é o da partitura do app.
pub(super) fn linha_do_baixo(stem: &Path) -> Result<Vec<NotaPolifonica>, String> {
    let relatorio = crate::analyze(&decode::abrir(stem)?, &Opts::default());
    Ok(relatorio
        .linha_baixo
        .iter()
        .map(|n| NotaPolifonica {
            inicio_s: n.inicio_s,
            fim_s: n.fim_s,
            midi: n.midi,
            amplitude: n.confianca,
            ataque: 0.0,
            pico: 0.0,
            preenchimento: 0.0,
        })
        .collect())
}

/// Ataques de dedo ou palheta: saltos da energia do sinal derivado, que
/// realça o transiente. Limiar e espaçamento foram ajustados em uma música.
pub(super) fn ataques(amostras: &[f32], taxa: u32) -> Vec<f32> {
    let passo = (taxa as usize / 200).max(1); // 5 ms
    let quadros: Vec<f32> = amostras
        .windows(2)
        .map(|w| (w[1] - w[0]) * (w[1] - w[0]))
        .collect::<Vec<_>>()
        .chunks(passo)
        .map(|c| c.iter().sum())
        .collect();
    let energia: Vec<f32> = (0..quadros.len())
        .map(|i| {
            let janela = &quadros[i.saturating_sub(2)..(i + 3).min(quadros.len())];
            (1e-6 + janela.iter().sum::<f32>()).ln()
        })
        .collect();
    let salto: Vec<f32> = (0..energia.len())
        .map(|i| {
            if i < 4 {
                0.0
            } else {
                (energia[i] - energia[i - 4]).max(0.0)
            }
        })
        .collect();
    let mut saida: Vec<f32> = Vec::new();
    for i in 3..salto.len().saturating_sub(3) {
        let pico = salto[i - 3..=i + 3].iter().all(|&v| v <= salto[i]);
        let t = ((i - 2) * passo) as f32 / taxa as f32;
        if pico && salto[i] > 0.4 && saida.last().is_none_or(|&a| t - a >= 0.17) {
            saida.push(t);
        }
    }
    saida
}

/// Parte cada nota nos ataques que caem dentro dela: o leitor de linha junta
/// numa só as notas repetidas.
pub(super) fn dividir_nos_ataques(
    notas: &[NotaPolifonica],
    ataques: &[f32],
) -> Vec<NotaPolifonica> {
    let mut saida = Vec::new();
    for n in notas {
        let mut cortes = vec![n.inicio_s];
        for &a in ataques {
            if a > cortes[cortes.len() - 1] + 0.15 && a < n.fim_s - 0.08 {
                cortes.push(a);
            }
        }
        for (i, &inicio_s) in cortes.iter().enumerate() {
            let mut parte = n.clone();
            parte.inicio_s = inicio_s;
            parte.fim_s = cortes.get(i + 1).copied().unwrap_or(n.fim_s);
            saida.push(parte);
        }
    }
    saida
}

/// Quanto deslocar a grade para os ataques caírem nas semicolcheias (média
/// circular, menos de meia semicolcheia).
pub(super) fn ajuste_de_fase(inicio_s: f32, tick_s: f32, ataques: &[f32]) -> f32 {
    let (mut x, mut y) = (0.0f32, 0.0f32);
    for &t in ataques {
        let angulo = std::f32::consts::TAU * (t - inicio_s) / tick_s;
        x += angulo.cos();
        y += angulo.sin();
    }
    if ataques.len() < 8 {
        return 0.0;
    }
    y.atan2(x) / std::f32::consts::TAU * tick_s
}

/// Classe de altura da fundamental e o sufixo de um nome de acorde.
pub(super) fn raiz_e_sufixo(nome: &str) -> Option<(u8, &str)> {
    let corpo = nome.split('/').next()?;
    let mut letras = corpo.chars();
    let base: i8 = match letras.next()? {
        'C' => 0,
        'D' => 2,
        'E' => 4,
        'F' => 5,
        'G' => 7,
        'A' => 9,
        'B' => 11,
        _ => return None,
    };
    let resto = letras.as_str();
    let (alteracao, sufixo) = match resto.chars().next() {
        Some('#') => (1, &resto[1..]),
        Some('b') => (-1, &resto[1..]),
        _ => (0, resto),
    };
    Some(((base + alteracao).rem_euclid(12) as u8, sufixo))
}

/// Em quais compassos há canto: o volume do stem vocal abaixo de 500 Hz (acima
/// disso o próprio solo vaza para ele) a menos de 10 dB dos trechos fortes.
pub(super) fn compassos_cantados(voz: &[f32], taxa: u32, grade: &Grade) -> Vec<bool> {
    let a = 1.0 - (-std::f32::consts::TAU * 500.0 / taxa as f32).exp();
    let (mut y1, mut y2) = (0.0f32, 0.0f32);
    let graves: Vec<f32> = voz
        .iter()
        .map(|&v| {
            y1 += a * (v - y1);
            y2 += a * (y1 - y2);
            y2 * y2
        })
        .collect();
    let compasso_s = grade.tick_s * grade.ticks_compasso as f32;
    let amostra = |c: u32| {
        let t = grade.inicio_s + c as f32 * compasso_s;
        ((t.max(0.0) * taxa as f32) as usize).min(graves.len())
    };
    let energia: Vec<f32> = (0..grade.compassos)
        .map(|c| {
            let trecho = &graves[amostra(c)..amostra(c + 1)];
            trecho.iter().sum::<f32>() / trecho.len().max(1) as f32
        })
        .collect();
    let mut ordem = energia.clone();
    ordem.sort_by(f32::total_cmp);
    let forte = ordem.get(ordem.len() * 9 / 10).copied().unwrap_or(0.0);
    energia.iter().map(|&e| e > 0.1 * forte).collect()
}

/// As notas de um acorde dentro de uma oitava fixa (Si bemol 3 a Lá 4): o que
/// dois acordes têm em comum fica na mesma altura e se sustenta.
pub(super) fn notas_do_acorde(nome: &str) -> Option<Vec<u8>> {
    let (classe, sufixo) = raiz_e_sufixo(nome)?;
    let intervalos: &[u8] = match sufixo {
        "" => &[0, 4, 7],
        "m" => &[0, 3, 7],
        "7" => &[0, 4, 7, 10],
        "m7" => &[0, 3, 7, 10],
        "maj7" | "7M" => &[0, 4, 7, 11],
        "sus4" => &[0, 5, 7],
        "sus2" => &[0, 2, 7],
        "dim" => &[0, 3, 6],
        "5" => &[0, 7],
        "6" => &[0, 4, 7, 9],
        "9" => &[0, 4, 7, 14],
        "m9" => &[0, 3, 7, 14],
        "7(9)" => &[0, 4, 7, 10, 14],
        _ => return None,
    };
    let mut notas: Vec<u8> = intervalos
        .iter()
        .map(|i| 58 + (classe + i + 12 - 58 % 12) % 12)
        .collect();
    notas.sort_unstable();
    Some(notas)
}

/// Põe as notas lidas na grade, uma depois da outra.
pub(super) fn na_grade(lidas: &[NotaPolifonica], grade: &Grade) -> Vec<Nota> {
    let mut notas: Vec<Nota> = Vec::new();
    for n in lidas {
        let inicio = grade
            .tick(n.inicio_s)
            .max(notas.last().map_or(0, |a| a.fim));
        let fim = grade.tick(n.fim_s);
        if fim > inicio {
            notas.push(Nota {
                inicio,
                fim,
                midis: vec![n.midi],
            });
        }
    }
    notas
}
