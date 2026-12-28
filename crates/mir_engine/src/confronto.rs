//! O confronto tônica × quinta × quarta — a lógica que o dono propôs para a
//! ambiguidade (2026-12-03).
//!
//! Quando o ciclo e a cadência divergem, ou a margem é baixa, o motor **não
//! escolhe**: ele testa a tônica afirmada, a sua **quinta** e a sua **quarta** —
//! "onde pode morar a verdade" — contra os acordes que **têm terça**. A relativa
//! de cada um também concorre, e entre os que explicam quase o mesmo vence a
//! tônica que **soa** (2026-12-28).
//!
//! A régua é a mesma das três menores: cada variante (natural, harmônica,
//! melódica) entra por um grau. O confronto usa a **união** delas como campo do
//! menor, porque o repertório mistura as três; o acorde de potência confirma a
//! raiz (meia evidência), nunca a qualidade.

use crate::chords::{ChordSegment, Qualidade, tem_terca};
use crate::ciclo::{Estimativa, combina};
use serde::Serialize;

/// Os candidatos do confronto: o escolhido primeiro, os demais pela evidência.
#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct Confronto {
    /// O melhor candidato (a "verdade" segundo a evidência).
    pub tom: Estimativa,
    /// Tônica, quinta, quarta e as relativas delas.
    pub candidatos: Vec<Estimativa>,
    /// `true` quando a diferença entre o 1º e o 2º é pequena.
    pub ambiguo: bool,
}

/// Abaixo desta diferença, a evidência não separa dois tons.
const MARGEM_AMBIGUA: f32 = 0.05;

/// Quanto o acorde da tônica soa. Sem terça, vale meia.
fn presenca(acordes: &[ChordSegment], tonica: usize, menor: bool) -> f32 {
    let esperada = if menor {
        Qualidade::Menor
    } else {
        Qualidade::Maior
    };
    acordes
        .iter()
        .filter(|t| t.tonica % 12 == tonica % 12)
        .map(|t| {
            let duracao = (t.fim_s - t.inicio_s).max(0.0);
            if !tem_terca(t.qualidade) {
                0.5 * duracao
            } else if combina(t.qualidade, esperada) {
                duracao
            } else {
                0.0
            }
        })
        .sum()
}

/// O campo do **maior** (as sete tríades diatônicas).
pub(crate) fn campo_maior() -> [(usize, Qualidade); 7] {
    [
        (0, Qualidade::Maior),
        (2, Qualidade::Menor),
        (4, Qualidade::Menor),
        (5, Qualidade::Maior),
        (7, Qualidade::Maior),
        (9, Qualidade::Menor),
        (11, Qualidade::Diminuto),
    ]
}

/// O campo do **menor** como a união das três variantes (o repertório mistura):
/// natural (`iv`, `v`, `bVI`, `bVII`), harmônica (`iv`, `V` maior, `vii°`),
/// melódica (`IV` maior, `ii` menor).
fn campo_menor() -> [(usize, Qualidade); 11] {
    [
        (0, Qualidade::Menor),
        (2, Qualidade::Menor), // o `ii` da melódica (o `ii°` da natural perde a distinção sem terça)
        (3, Qualidade::Maior), // o `III` da natural
        (5, Qualidade::Menor), // o `iv` da natural e da harmônica
        (5, Qualidade::Maior), // o `IV` da melódica
        (7, Qualidade::Maior), // o `V` da harmônica/melódica
        (7, Qualidade::Menor), // o `v` da natural
        (8, Qualidade::Maior), // o `VI` da natural
        (9, Qualidade::Diminuto), // o `vi°` da melódica
        (10, Qualidade::Maior), // o `VII` da natural
        (11, Qualidade::Diminuto), // o `vii°` da harmônica
    ]
}

/// Quanto dos acordes (ponderado) cabe no campo.
///
/// Acorde **com terça** vale inteiro (e só se a qualidade casar); potência/sus
/// vale **meia** — confirma a raiz, não a qualidade.
fn evidencia(acordes: &[ChordSegment], tonica: usize, campo: &[(usize, Qualidade)]) -> f32 {
    let mut total = 0.0_f32;
    for trecho in acordes {
        let grau = (trecho.tonica + 12 - tonica % 12) % 12;
        let duracao = (trecho.fim_s - trecho.inicio_s).max(0.0);
        if !campo.iter().any(|(g, _)| *g == grau) {
            continue;
        }
        if tem_terca(trecho.qualidade) {
            if campo
                .iter()
                .any(|(g, q)| *g == grau && combina(trecho.qualidade, *q))
            {
                total += duracao;
            }
        } else {
            total += 0.5 * duracao;
        }
    }
    total
}

fn estimativa(tonica: usize, menor: bool, forca: f32, margem: f32) -> Estimativa {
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

/// O **grau** do acorde no tom (0–11) e se ele é **diatônico**.
///
/// Menor usa a **união das três variantes** (o repertório mistura); maior, as
/// sete tríades. Fora do campo é **empréstimo/dominante secundária** — e é
/// marcado, nunca renomeado (ADR-0030).
#[must_use]
pub fn grau_e_diatonico(
    tonica: usize,
    qualidade: Qualidade,
    tonica_tom: usize,
    menor: bool,
) -> (u8, bool) {
    let grau = ((tonica + 12 - tonica_tom % 12) % 12) as u8;
    let campo: Vec<(usize, Qualidade)> = if menor {
        campo_menor().to_vec()
    } else {
        campo_maior().to_vec()
    };
    // Potência/sus não tem qualidade: a **raiz** decide se o grau pertence ao
    // campo (o acorde não contradiz o tom); com terça, a qualidade também conta.
    let diatonico = if tem_terca(qualidade) {
        campo
            .iter()
            .any(|(g, q)| *g == usize::from(grau) && combina(qualidade, *q))
    } else {
        campo.iter().any(|(g, _)| *g == usize::from(grau))
    };
    (grau, diatonico)
}

/// Confronta a tônica afirmada, a sua quinta e a sua quarta contra os acordes.
#[must_use]
pub fn confrontar(acordes: &[ChordSegment], afirmada: &Estimativa) -> Confronto {
    let total: f32 = acordes
        .iter()
        .map(|t| (t.fim_s - t.inicio_s).max(0.0))
        .sum();
    let explica = |classe: usize, menor: bool| {
        let campo: &[(usize, Qualidade)] = if menor {
            &campo_menor()
        } else {
            &campo_maior()
        };
        if total > 0.0 {
            evidencia(acordes, classe, campo) / total
        } else {
            0.0
        }
    };
    let mut candidatos: Vec<(f32, usize, bool)> = [
        afirmada.tonica % 12,
        (afirmada.tonica + 7) % 12, // a quinta
        (afirmada.tonica + 5) % 12, // a quarta
    ]
    .into_iter()
    .map(|classe| {
        let (maior, menor) = (explica(classe, false), explica(classe, true));
        (maior.max(menor), classe, menor > maior)
    })
    .collect();
    // A **relativa** de cada um: mesmo campo, outra tônica (2026-12-28: a música
    // em `Dm` saía `F`, que mal soava).
    for i in 0..candidatos.len() {
        let (_, classe, menor) = candidatos[i];
        let (relativa, modo) = if menor {
            ((classe + 3) % 12, false)
        } else {
            ((classe + 9) % 12, true)
        };
        if !candidatos
            .iter()
            .any(|&(_, c, m)| (c, m) == (relativa, modo))
        {
            candidatos.push((explica(relativa, modo), relativa, modo));
        }
    }
    candidatos.sort_by(|a, b| b.0.total_cmp(&a.0));
    // Entre os que explicam quase o mesmo, é tom o que **soa**: o do acorde de
    // tônica mais presente.
    let mut eleito = 0;
    for i in 1..candidatos.len() {
        let (forca, classe, menor) = candidatos[i];
        let (_, outra, modo) = candidatos[eleito];
        if forca >= candidatos[0].0 - MARGEM_AMBIGUA
            && presenca(acordes, classe, menor) > presenca(acordes, outra, modo)
        {
            eleito = i;
        }
    }
    let escolhido = candidatos.remove(eleito);
    candidatos.insert(0, escolhido);
    let margem = candidatos[0].0 - candidatos[1].0;
    let lista: Vec<Estimativa> = candidatos
        .iter()
        .map(|&(forca, t, m)| estimativa(t, m, forca, 0.0))
        .collect();
    Confronto {
        tom: estimativa(candidatos[0].1, candidatos[0].2, candidatos[0].0, 0.0),
        candidatos: lista,
        ambiguo: margem < MARGEM_AMBIGUA,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::chords::OrigemDaTerca;
    use Qualidade::{Maior, MenorSete, SusQuatro};

    fn seg(tonica: usize, q: Qualidade, ini: f32, fim: f32) -> ChordSegment {
        ChordSegment {
            inicio_s: ini,
            fim_s: fim,
            acorde: String::new(),
            confianca: 1.0,
            tonica,
            qualidade: q,
            origem_terca: OrigemDaTerca::Croma,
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

    fn afirmada(tonica: usize) -> Estimativa {
        estimativa(tonica, true, 0.5, 0.1)
    }

    #[test]
    fn a_sequencia_do_dono_confronta_para_am() {
        // A cadência cai em `Em` (o último acorde). A quarta de E é **A** — e é
        // A que explica os cinco acordes (o `D` é o `IV` da melódica, o `G`/`F`
        // da natural, o `E` o `V` da harmônica).
        let acordes = vec![
            seg(9, MenorSete, 0.0, 2.0),  // Am7
            seg(7, Maior, 2.0, 4.0),      // G9
            seg(2, Maior, 4.0, 6.0),      // D9/F#
            seg(5, Maior, 6.0, 8.0),      // Fmaj7
            seg(4, SusQuatro, 8.0, 10.0), // Esus4
        ];
        let c = confrontar(&acordes, &afirmada(4));
        assert_eq!(c.tom.nome, "Am", "veio {}", c.tom.nome);
        assert!(!c.ambiguo, "a evidência é folgada");
    }

    #[test]
    fn o_grau_no_tom_marca_o_diatonico_e_o_emprestimo() {
        use Qualidade::{Maior, Menor, Potencia};
        // Dm: i (Dm) diatônico; IV dórico (G maior) diatônico na união;
        // o `B` maior é o `vi` **diminuto** da melódica — logo, empréstimo.
        assert_eq!(grau_e_diatonico(2, Menor, 2, true), (0, true));
        assert_eq!(grau_e_diatonico(7, Maior, 2, true), (5, true));
        assert_eq!(grau_e_diatonico(11, Maior, 2, true), (9, false));
        assert_eq!(
            grau_e_diatonico(2, Potencia, 2, true),
            (0, true),
            "potência: a raiz manda"
        );
        assert_eq!(
            grau_e_diatonico(6, Maior, 2, true),
            (4, false),
            "F# fora de Dm"
        );
    }

    #[test]
    fn a_relativa_entra_no_confronto_e_a_tonica_tem_de_soar() {
        use Qualidade::{Maior, Menor};
        // *Deus da Minha Vida* (2026-12-28): a cadência afirmou `F`, que soa
        // em 3% do tempo; a música é `Dm`, a relativa.
        let mut fim = 0.0;
        let acordes: Vec<ChordSegment> = [
            (10, Maior, 34.0), // Bb
            (2, Menor, 29.0),  // Dm
            (0, Maior, 14.0),  // C
            (9, Menor, 12.0),  // Am
            (7, Menor, 7.0),   // Gm
            (5, Maior, 3.0),   // F
        ]
        .into_iter()
        .map(|(t, q, s)| {
            fim += s;
            seg(t, q, fim - s, fim)
        })
        .collect();
        let c = confrontar(&acordes, &estimativa(5, false, 0.5, 0.1));
        assert_eq!(c.tom.nome, "Dm", "veio {}", c.tom.nome);
        assert!(c.ambiguo, "F e Dm explicam quase o mesmo");
    }

    #[test]
    fn a_relativa_nao_vence_quando_a_tonica_maior_soa() {
        use Qualidade::{Maior, Menor};
        let acordes = vec![
            seg(0, Maior, 0.0, 4.0),
            seg(5, Maior, 4.0, 6.0),
            seg(7, Maior, 6.0, 8.0),
            seg(9, Menor, 8.0, 9.0),
        ];
        let c = confrontar(&acordes, &estimativa(0, false, 0.5, 0.1));
        assert_eq!(c.tom.nome, "C", "veio {}", c.tom.nome);
    }

    #[test]
    fn o_iv_menor_e_do_tom_menor() {
        // `Gm` em ré menor é o `iv` da natural e da harmônica, não empréstimo.
        assert_eq!(grau_e_diatonico(7, Qualidade::Menor, 2, true), (5, true));
    }

    #[test]
    fn sem_terca_o_confronto_fica_ambiguo() {
        // Só potências: a evidência é a raiz, e o confronto avisa.
        let acordes = vec![
            seg(4, Qualidade::Potencia, 0.0, 1.0),
            seg(9, Qualidade::Potencia, 1.0, 2.0),
        ];
        let c = confrontar(&acordes, &afirmada(4));
        assert!(c.ambiguo);
    }
}
