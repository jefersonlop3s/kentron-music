//! A fusão dos estimadores de tom — o "modo simplificado" da cifra.
//!
//! O ciclo (presença de `I/IV/V`) e a cadência (padrão em graus com peso na
//! chegada) **erram em casos diferentes**: o ciclo cai no `Redemption` de antes
//! da mediante (`G` × `Dm`); a cadência cai no `V` como tônica (`Mountain`). Na
//! verdade confirmada de 9 obras, o par com desempate pela **margem relativa**
//! deu **8/9** — melhor que qualquer um sozinho e que o voto dos quatro.
//!
//! A regra: concordam → é o tom (consenso); discordam → vence quem está mais
//! seguro do próprio primeiro lugar; **nunca** se escolhe em silêncio quando a
//! discordância é de uma quinta ou de modo — o app marca ambíguo.

use crate::chords::ChordSegment;
use crate::ciclo::Estimativa;
use crate::confronto::{Confronto, confrontar};

/// O tom fundido e se os dois estimadores concordaram.
#[derive(Debug, Clone, PartialEq)]
pub struct Fundida {
    pub tom: Estimativa,
    /// `true` quando ciclo e cadência apontam o **mesmo** tom e modo.
    pub consenso: bool,
    /// O confronto tônica × quinta × quarta, quando ele foi necessário.
    pub confronto: Option<Confronto>,
}

/// Margem **relativa** `(1º − concorrente) / 1º`. Compara métodos com escalas
/// diferentes (o ciclo e a cadência normalizam por bases distintas).
fn relativa(e: &Estimativa) -> f32 {
    if e.forca > 0.0 {
        e.margem.max(0.0) / e.forca
    } else {
        0.0
    }
}

/// Funde os dois estimadores. `None` quando nenhum falou.
///
/// Sem consenso (nomes diferentes, margem negativa ou uma fonte só), **não
/// escolhe pela margem**: confronta a tônica afirmada com a sua quinta e a sua
/// quarta contra os acordes (2026-12-03) — é o que resolve a meia cadência.
#[must_use]
pub fn fundir(
    ciclo: Option<&Estimativa>,
    cadencia: Option<&Estimativa>,
    acordes: &[ChordSegment],
) -> Option<Fundida> {
    match (ciclo, cadencia) {
        (Some(c), Some(k)) => {
            if (c.tonica, c.menor) == (k.tonica, k.menor) && c.margem >= 0.0 && k.margem >= 0.0 {
                return Some(Fundida {
                    tom: c.clone(),
                    consenso: true,
                    confronto: None,
                });
            }
            let afirmada = if relativa(c) >= relativa(k) { c } else { k };
            let confronto = confrontar(acordes, afirmada);
            Some(Fundida {
                tom: confronto.tom.clone(),
                consenso: false,
                confronto: Some(confronto),
            })
        }
        (Some(c), None) => Some(Fundida {
            tom: c.clone(),
            consenso: false,
            confronto: None,
        }),
        (None, Some(k)) => Some(Fundida {
            tom: k.clone(),
            consenso: false,
            confronto: None,
        }),
        (None, None) => None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::chords::Qualidade;

    fn seg(
        tonica: usize,
        qualidade: crate::chords::Qualidade,
        ini: f32,
        fim: f32,
    ) -> crate::chords::ChordSegment {
        crate::chords::ChordSegment {
            inicio_s: ini,
            fim_s: fim,
            acorde: String::new(),
            confianca: 1.0,
            tonica,
            qualidade,
            origem_terca: crate::chords::OrigemDaTerca::Croma,
            terca_razao: 0.0,
            potencia_no_croma: false,
            grau: None,
            diatonico: None,
            acorde_avancado: String::new(),
            extensoes: Vec::new(),
            qualidade_simplificada: crate::chords::Qualidade::Maior,
            sustentacao: [0.0; 12],
            micro: false,
            posicao_compasso: None,
            deslocamento_tatum: None,
        }
    }

    fn e(tonica: usize, menor: bool, forca: f32, margem: f32) -> Estimativa {
        Estimativa {
            tonica,
            menor,
            nome: format!(
                "{}{}",
                crate::chords::nome_da_classe(tonica),
                if menor { "m" } else { "" }
            ),
            forca,
            margem,
            mediante: None,
        }
    }

    #[test]
    fn concordam_vira_consenso() {
        let f = fundir(
            Some(&e(2, true, 0.9, 0.1)),
            Some(&e(2, true, 0.4, 0.05)),
            &[],
        )
        .expect("fusão");
        assert_eq!(f.tom.nome, "Dm");
        assert!(f.consenso);
    }

    #[test]
    fn discordam_vence_a_margem_relativa() {
        // Ciclo `C` com margem relativa baixa (0,05/0,6) × cadência `Am` alta
        // (0,2/0,4): a cadência vence, e **sem** consenso.
        let ciclo = e(0, false, 0.6, 0.05);
        let cadencia = e(9, true, 0.4, 0.2);
        // Sem acordes, o confronto não tem evidência: o que se afirma é a
        // **tônica** do método com a maior margem (o modo precisa dos acordes).
        let f = fundir(Some(&ciclo), Some(&cadencia), &[]).expect("fusão");
        assert_eq!(f.tom.tonica, 9, "veio {}", f.tom.nome);
        assert!(!f.consenso, "discordância não pode virar certeza");
    }

    #[test]
    fn a_cadencia_no_v_nao_vira_tonica() {
        // `Mountain`: ciclo `Gm` (o centro) × cadência `Dm` (o `V` do laço).
        // O centro vence e a discordância é **declarada**.
        let ciclo = e(7, true, 0.5, 0.01);
        let cadencia = e(2, true, 0.4, 0.09);
        // o campo de Gm: Gm, Cm, D, F, Bb — a tônica que a evidência sustenta
        let acordes = vec![
            seg(7, Qualidade::Menor, 0.0, 1.0),
            seg(0, Qualidade::Menor, 1.0, 2.0),
            seg(2, Qualidade::Maior, 2.0, 3.0),
            seg(5, Qualidade::Maior, 3.0, 4.0),
            seg(10, Qualidade::Maior, 4.0, 5.0),
        ];
        let f = fundir(Some(&ciclo), Some(&cadencia), &acordes).expect("fusão");
        assert_eq!(f.tom.nome, "Gm", "veio {}", f.tom.nome);
        assert!(!f.consenso);
    }

    #[test]
    fn concordar_com_margem_negativa_nao_e_consenso() {
        // `Mountain`: ciclo e cadência caem no mesmo `Dm`, mas a margem do ciclo
        // é negativa (outra tônica pontua mais) — o app tem de marcar frágil.
        let ciclo = e(2, true, 0.88, -0.02);
        let cadencia = e(2, true, 0.48, 0.15);
        let f = fundir(Some(&ciclo), Some(&cadencia), &[]).expect("fusão");
        assert_eq!(f.tom.tonica, 2, "veio {}", f.tom.nome);
        assert!(!f.consenso, "margem negativa é ambiguidade");
    }

    #[test]
    fn um_so_nao_e_consenso() {
        let f = fundir(Some(&e(2, true, 0.9, 0.1)), None, &[]).expect("fusão");
        assert_eq!(f.tom.nome, "Dm");
        assert!(!f.consenso);
    }

    #[test]
    fn sem_estimativa_nao_funde() {
        assert!(fundir(None, None, &[]).is_none());
    }
}
