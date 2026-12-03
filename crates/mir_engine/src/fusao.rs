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

use crate::ciclo::Estimativa;

/// O tom fundido e se os dois estimadores concordaram.
#[derive(Debug, Clone, PartialEq)]
pub struct Fundida {
    pub tom: Estimativa,
    /// `true` quando ciclo e cadência apontam o **mesmo** tom e modo.
    pub consenso: bool,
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
#[must_use]
pub fn fundir(ciclo: Option<&Estimativa>, cadencia: Option<&Estimativa>) -> Option<Fundida> {
    match (ciclo, cadencia) {
        (Some(c), Some(k)) => {
            if (c.tonica, c.menor) == (k.tonica, k.menor) {
                return Some(Fundida {
                    tom: c.clone(),
                    consenso: true,
                });
            }
            let escolhido = if relativa(c) >= relativa(k) { c } else { k };
            Some(Fundida {
                tom: escolhido.clone(),
                consenso: false,
            })
        }
        (Some(c), None) => Some(Fundida {
            tom: c.clone(),
            consenso: false,
        }),
        (None, Some(k)) => Some(Fundida {
            tom: k.clone(),
            consenso: false,
        }),
        (None, None) => None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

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
        let f = fundir(Some(&e(2, true, 0.9, 0.1)), Some(&e(2, true, 0.4, 0.05))).expect("fusão");
        assert_eq!(f.tom.nome, "Dm");
        assert!(f.consenso);
    }

    #[test]
    fn discordam_vence_a_margem_relativa() {
        // Ciclo `C` com margem relativa baixa (0,05/0,6) × cadência `Am` alta
        // (0,2/0,4): a cadência vence, e **sem** consenso.
        let ciclo = e(0, false, 0.6, 0.05);
        let cadencia = e(9, true, 0.4, 0.2);
        let f = fundir(Some(&ciclo), Some(&cadencia)).expect("fusão");
        assert_eq!(f.tom.nome, "Am");
        assert!(!f.consenso, "discordância não pode virar certeza");
    }

    #[test]
    fn um_so_nao_e_consenso() {
        let f = fundir(Some(&e(2, true, 0.9, 0.1)), None).expect("fusão");
        assert_eq!(f.tom.nome, "Dm");
        assert!(!f.consenso);
    }

    #[test]
    fn sem_estimativa_nao_funde() {
        assert!(fundir(None, None).is_none());
    }
}
