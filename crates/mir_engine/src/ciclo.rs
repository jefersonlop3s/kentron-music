//! O ciclo de quintas como estimador de tom — **presença** de `I`, `IV` e `V`.
//!
//! O dono formulou o método (2026-12-02): não é a sequência acorde a acorde; é
//! responder *quais graus a música usa, e por quanto tempo*. Em `C`, a música
//! está carregada de `C` (I), `F` (IV) e `G` (V), em qualquer ordem; o **centro
//! do ciclo** é a tônica.
//!
//! Medido contra a verdade confirmada (9 obras): 0,744 de MIREX — o segundo
//! melhor método, atrás da cadência (0,833). Ele **não decide sozinho**: a
//! relativa maior/menor tem o mesmo conjunto, e o `IV` do menor natural pode ser
//! `iv` ou `IV` (mistura dórica). Por isso o resultado carrega a **margem** e
//! nunca é publicado como certeza.

use serde::Serialize;

use crate::chords::{ChordSegment, Qualidade, nome_da_classe};

/// Um tom estimado pelo ciclo, com a força e a margem sobre o segundo.
#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct Estimativa {
    /// Classe da tônica (0 = C).
    pub tonica: usize,
    /// Modo menor (natural).
    pub menor: bool,
    /// Nome na convenção da tela (`C`, `Am`).
    pub nome: String,
    /// Fração da duração (ponderada) que caiu na tríade `I/IV/V` do tom.
    pub forca: f32,
    /// Distância para o segundo colocado. Baixa = ambíguo.
    pub margem: f32,
}

/// A tríade do método, em classes relativas à tônica: `(grau, qualidade)`.
fn trindade(menor: bool) -> [(usize, Qualidade); 3] {
    if menor {
        [
            (0, Qualidade::Menor),
            (5, Qualidade::Menor),
            (7, Qualidade::Maior),
        ]
    } else {
        [
            (0, Qualidade::Maior),
            (5, Qualidade::Maior),
            (7, Qualidade::Maior),
        ]
    }
}

/// Estima o tom pela presença de `I`, `IV` e `V` (ou `i`, `iv`, `V`).
///
/// Acorde de **potência** ou `sus` (sem terça) conta **meia** — ele confirma a
/// raiz, não a qualidade. `None` quando não há duração de acorde.
#[must_use]
pub fn estimar(acordes: &[ChordSegment]) -> Option<Estimativa> {
    let total: f32 = acordes
        .iter()
        .map(|t| (t.fim_s - t.inicio_s).max(0.0))
        .sum();
    if total <= 0.0 {
        return None;
    }
    let mut candidatos: Vec<(f32, usize, bool)> = Vec::with_capacity(24);
    for tonica in 0..12 {
        for menor in [false, true] {
            let alvo = trindade(menor);
            let mut forca = 0.0;
            for trecho in acordes {
                let grau = (trecho.tonica + 12 - tonica % 12) % 12;
                let Some((_, esperada)) = alvo.iter().find(|(g, _)| *g == grau) else {
                    continue;
                };
                let duracao = (trecho.fim_s - trecho.inicio_s).max(0.0);
                if trecho.qualidade == *esperada {
                    forca += duracao;
                } else if matches!(
                    trecho.qualidade,
                    Qualidade::Potencia | Qualidade::SusQuatro | Qualidade::SusDois
                ) {
                    forca += 0.5 * duracao;
                }
            }
            candidatos.push((forca / total, tonica, menor));
        }
    }
    candidatos.sort_by(|a, b| b.0.partial_cmp(&a.0).unwrap_or(std::cmp::Ordering::Equal));
    let (forca, tonica, menor) = candidatos[0];
    let margem = forca - candidatos[1].0;
    Some(Estimativa {
        tonica,
        menor,
        nome: format!("{}{}", nome_da_classe(tonica), if menor { "m" } else { "" }),
        forca,
        margem,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::chords::{OrigemDaTerca, Qualidade};

    fn seg(tonica: usize, qualidade: Qualidade, duracao: f32) -> ChordSegment {
        ChordSegment {
            inicio_s: 0.0,
            fim_s: duracao,
            acorde: String::new(),
            confianca: 1.0,
            tonica,
            qualidade,
            origem_terca: OrigemDaTerca::Croma,
            terca_razao: 0.0,
            potencia_no_croma: false,
        }
    }

    /// Cifra verdadeira, um acorde por compasso (repetições aproximam o pedal).
    fn sequencia(itens: &[(usize, Qualidade, f32)]) -> Vec<ChordSegment> {
        itens.iter().map(|&(t, q, d)| seg(t, q, d)).collect()
    }

    use Qualidade::{Maior, Menor, Potencia};

    #[test]
    fn redemption_em_dm_pelo_pedal() {
        // Dm 8× (pedal), depois o refrão G Dm G Dm F C G Bb Dm.
        let mut acordes = sequencia(&[(2, Menor, 8.0)]);
        for (t, q) in [
            (7, Maior),
            (2, Menor),
            (7, Maior),
            (2, Menor),
            (5, Maior),
            (0, Maior),
            (7, Maior),
            (10, Maior),
            (2, Menor),
        ] {
            acordes.push(seg(t, q, 1.0));
        }
        let e = estimar(&acordes).expect("tom");
        assert_eq!(e.nome, "Dm", "veio {}", e.nome);
    }

    #[test]
    fn faz_chover_em_d() {
        // Bm G D A, duas vezes — o `Bm` é o vi e não entra na tríade.
        let acordes = sequencia(&[
            (11, Menor, 1.0),
            (7, Maior, 1.0),
            (2, Maior, 1.0),
            (9, Maior, 1.0),
            (11, Menor, 1.0),
            (7, Maior, 1.0),
            (2, Maior, 1.0),
            (9, Maior, 1.0),
        ]);
        let e = estimar(&acordes).expect("tom");
        assert_eq!(e.nome, "D", "veio {}", e.nome);
    }

    #[test]
    fn when_she_dances_em_c() {
        // C G Am F, com o Am (vi) fora da tríade.
        let acordes = sequencia(&[
            (0, Maior, 1.0),
            (7, Maior, 1.0),
            (9, Menor, 1.0),
            (5, Maior, 1.0),
            (0, Maior, 1.0),
            (7, Maior, 1.0),
            (9, Menor, 1.0),
            (5, Maior, 1.0),
        ]);
        let e = estimar(&acordes).expect("tom");
        assert_eq!(e.nome, "C", "veio {}", e.nome);
    }

    #[test]
    fn potencia_conta_meia_e_nao_decide_sozinha() {
        // Só `D5` e `A5`: a tônica é ambígua entre D (I/V) e Am (iv/V), e a
        // margem tem de ser baixa.
        let acordes = sequencia(&[(2, Potencia, 1.0), (9, Potencia, 1.0)]);
        let e = estimar(&acordes).expect("tom");
        assert!(e.margem < 0.2, "margem alta demais: {}", e.margem);
    }

    #[test]
    fn sem_acorde_nao_estima() {
        assert!(estimar(&[]).is_none());
    }
}
