//! A cadência como estimador de tom: o **padrão em graus**, com o peso na chegada.
//!
//! O dono formulou (2026-12-02): cadência é o **gesto de fechamento** — não se
//! casa só a transição, casa-se **onde a frase descansa**. Medido contra a
//! verdade confirmada (9 obras): 0,833 de MIREX — o melhor método isolado.
//!
//! O catálogo é o estudo do dono ("Cadências e progressões por estilo, em
//! graus"), com peso por nível de uso. Duas armadilhas declaradas:
//!
//! - **`VI–VII–i` não separa a relativa** (é `IV–V–vi` na maior): testado e
//!   recusado como padrão (caía de 0,833 para 0,756 no *Faz Chover*).
//! - **O `V` como chegada** pode virar tônica falsa: ver o GAP
//!   `2026-12-03-v-como-tonica.md`.

use crate::chords::{ChordSegment, Qualidade};
use crate::ciclo::Estimativa;
use crate::structure::Section;

type Grau = (usize, Qualidade);
use Qualidade::{Maior as M, Menor as m};

/// Catálogo de padrões em graus (classe relativa à tônica) e peso por nível.
fn padroes() -> Vec<(&'static str, Vec<Grau>, f32)> {
    vec![
        ("I-IV-V", vec![(0, M), (5, M), (7, M)], 1.0),
        ("I-V-vi-IV", vec![(0, M), (7, M), (9, m), (5, M)], 1.0),
        ("vi-IV-I-V", vec![(9, m), (5, M), (0, M), (7, M)], 1.0),
        ("I-vi-IV-V", vec![(0, M), (9, m), (5, M), (7, M)], 0.9),
        ("ii-V-I", vec![(2, m), (7, M), (0, M)], 0.9),
        ("I-IV-vi-V", vec![(0, M), (5, M), (9, m), (7, M)], 0.7),
        ("I-vi-ii-V", vec![(0, M), (9, m), (2, m), (7, M)], 0.7),
        ("IV-I-V-vi", vec![(5, M), (0, M), (7, M), (9, m)], 0.6),
        ("V-vi-IV-I", vec![(7, M), (9, m), (5, M), (0, M)], 0.6),
        (
            "blues 12",
            vec![(0, M), (5, M), (0, M), (7, M), (0, M)],
            0.5,
        ),
        ("IV-V-vi-I", vec![(5, M), (7, M), (9, m), (0, M)], 0.4),
        ("I-bVII-IV", vec![(0, M), (10, M), (5, M)], 0.4),
        ("I-V-bVII-IV", vec![(0, M), (7, M), (10, M), (5, M)], 0.4),
        ("bVII-IV-I", vec![(10, M), (5, M), (0, M)], 0.4),
        ("i-bVII-bVI-V", vec![(0, m), (10, M), (8, M), (7, M)], 0.4),
        ("i-bVI-bVII", vec![(0, m), (8, M), (10, M)], 0.4),
        (
            "i-bVI-bIII-bVII",
            vec![(0, m), (8, M), (3, M), (10, M)],
            0.3,
        ),
        ("i-bII", vec![(0, m), (1, M)], 0.3),
        ("i-iv-bVI-V", vec![(0, m), (5, m), (8, M), (7, M)], 0.3),
        ("Im7-V7-Im7", vec![(0, m), (7, M), (0, m)], 0.3),
        ("iv7-bVII7-I", vec![(5, m), (10, M), (0, M)], 0.3),
        ("I-iii-bVII-ii", vec![(0, M), (4, m), (10, M), (2, m)], 0.15),
        ("I-IV-bVII-IV", vec![(0, M), (5, M), (10, M), (5, M)], 0.15),
    ]
}

fn qualidade(tonica: usize, q: Qualidade, chave: usize) -> Grau {
    let grau = (tonica + 12 - chave % 12) % 12;
    match q {
        Qualidade::Menor | Qualidade::MenorSete | Qualidade::Diminuto | Qualidade::MeioDiminuto => {
            (grau, Qualidade::Menor)
        }
        _ => (grau, Qualidade::Maior),
    }
}

fn peso_do_bigrama(a: Grau, b: Grau, catalogo: &[(&str, Vec<Grau>, f32)]) -> f32 {
    let mut peso = 0.0_f32;
    for (_, seq, w) in catalogo {
        for par in seq.windows(2) {
            if par[0] == a && par[1] == b {
                peso = peso.max(*w);
            }
        }
    }
    peso
}

/// Estima o tom pela **chegada** de cada seção e pelos padrões do catálogo.
#[must_use]
pub fn estimar(acordes: &[ChordSegment], secoes: &[Section]) -> Option<Estimativa> {
    let faixas: Vec<(f32, f32)> = if secoes.is_empty() {
        acordes
            .iter()
            .map(|t| (t.inicio_s, t.fim_s))
            .fold(Vec::new(), |mut v, (a, b)| {
                if let Some(ultimo) = v.last_mut() {
                    ultimo.1 = ultimo.1.max(b);
                } else {
                    v.push((a, b));
                }
                v
            })
    } else {
        secoes
            .iter()
            .map(|s| (s.inicio_s, s.fim_s))
            .filter(|(a, b)| b > a)
            .collect()
    };
    if faixas.is_empty() {
        return None;
    }
    let total: f32 = faixas.iter().map(|(a, b)| (b - a).max(0.0)).sum();
    if total <= 0.0 {
        return None;
    }
    let catalogo = padroes();
    let mut candidatos: Vec<(f32, usize, bool)> = Vec::with_capacity(24);
    for chave in 0..12 {
        for menor in [false, true] {
            let alvo = if menor {
                Qualidade::Menor
            } else {
                Qualidade::Maior
            };
            let mut forca = 0.0;
            for (ini, fim) in &faixas {
                let dentro: Vec<&ChordSegment> = acordes
                    .iter()
                    .filter(|t| {
                        let meio = (t.inicio_s + t.fim_s) / 2.0;
                        meio >= *ini && meio < *fim
                    })
                    .collect();
                if dentro.len() < 2 {
                    continue;
                }
                let peso_secao = (fim - ini).max(0.5);
                let (penultimo, ultimo) = (dentro[dentro.len() - 2], dentro[dentro.len() - 1]);
                let gb = (ultimo.tonica + 12 - chave % 12) % 12;
                if gb == 0 {
                    forca += peso_secao
                        * if ultimo.qualidade == alvo {
                            1.0
                        } else if matches!(
                            ultimo.qualidade,
                            Qualidade::Potencia | Qualidade::SusQuatro | Qualidade::SusDois
                        ) {
                            0.5
                        } else {
                            0.0
                        };
                }
                forca += peso_secao
                    * peso_do_bigrama(
                        qualidade(penultimo.tonica, penultimo.qualidade, chave),
                        qualidade(ultimo.tonica, ultimo.qualidade, chave),
                        &catalogo,
                    );
                let p0 = dentro[0];
                if (p0.tonica + 12 - chave % 12) % 12 == 0 && p0.qualidade == alvo {
                    forca += 0.25 * peso_secao;
                }
            }
            candidatos.push((forca / total, chave, menor));
        }
    }
    candidatos.sort_by(|a, b| b.0.partial_cmp(&a.0).unwrap_or(std::cmp::Ordering::Equal));
    let (forca, tonica, modo_triade) = candidatos[0];
    // A **mediante** decide o modo (o mesmo critério do ciclo: o `I/IV/V` não
    // separa maior de menor quando o `IV` é maior).
    let mediante = crate::ciclo::mediante(acordes, tonica);
    let menor = mediante.unwrap_or(modo_triade);
    let concorrente = candidatos
        .iter()
        .filter(|(_, t, _)| *t != tonica)
        .map(|c| c.0)
        .fold(0.0_f32, f32::max);
    let margem = forca - concorrente;
    Some(Estimativa {
        tonica,
        menor,
        nome: crate::chords::nome_do_tom(tonica, menor),
        forca,
        margem,
        mediante,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::chords::OrigemDaTerca;
    use crate::structure::Section;

    fn seg(tonica: usize, qualidade: Qualidade, ini: f32, fim: f32) -> ChordSegment {
        ChordSegment {
            inicio_s: ini,
            fim_s: fim,
            acorde: String::new(),
            confianca: 1.0,
            tonica,
            qualidade,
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

    fn secao(fim: f32) -> Section {
        Section {
            inicio_s: 0.0,
            fim_s: fim,
            rotulo: "A".to_owned(),
            papel: "secao_repetida".to_owned(),
            energia_relativa: 1.0,
        }
    }

    use Qualidade::{Maior, Menor};

    #[test]
    fn redemption_fecha_em_dm() {
        // Refrão F C G Bb Dm + instrumental Dm F G + A + Dm: a chegada é Dm.
        let mut acordes = Vec::new();
        let mut t = 0.0;
        for (r, q) in [
            (5, Maior),
            (0, Maior),
            (7, Maior),
            (10, Maior),
            (2, Menor),
            (2, Menor),
            (5, Maior),
            (7, Maior),
            (2, Menor),
            (2, Menor),
            (9, Maior),
            (2, Menor),
        ] {
            acordes.push(seg(r, q, t, t + 1.0));
            t += 1.0;
        }
        let e = estimar(&acordes, &[secao(t)]).expect("tom");
        assert_eq!(e.nome, "Dm", "veio {}", e.nome);
    }

    #[test]
    fn agnus_fecha_em_c() {
        // Refrão C F Am G Dm G F C: a chegada é C.
        let mut acordes = Vec::new();
        let mut t = 0.0;
        for (r, q) in [
            (0, Maior),
            (5, Maior),
            (9, Menor),
            (7, Maior),
            (2, Menor),
            (7, Maior),
            (5, Maior),
            (0, Maior),
        ] {
            acordes.push(seg(r, q, t, t + 1.0));
            t += 1.0;
        }
        let e = estimar(&acordes, &[secao(t)]).expect("tom");
        assert_eq!(e.nome, "C", "veio {}", e.nome);
    }

    #[test]
    fn a_sequencia_do_dono_funde_em_am() {
        // Am7 · G9(4,7) · D9/F# · Fmaj7 · Esus4(7,9) — a sequência do dono
        // (2026-12-03). O ciclo empata (G/D/C); a cadência fecha em `Am`; a
        // fusão escolhe `Am` **sem consenso** — a verdade fica com a chegada.
        let acordes = vec![
            seg(9, Qualidade::MenorSete, 0.0, 2.0),
            seg(7, Qualidade::Maior, 2.0, 4.0),
            seg(2, Qualidade::Maior, 4.0, 6.0),
            seg(5, Qualidade::MaiorSete, 6.0, 8.0),
            seg(4, Qualidade::SusQuatro, 8.0, 10.0),
        ];
        let ciclo = crate::ciclo::estimar(&acordes);
        let cadencia = estimar(&acordes, &[secao(10.0)]).expect("cadência");
        let fundida =
            crate::fusao::fundir(ciclo.as_ref(), Some(&cadencia), &acordes).expect("fusão");
        assert_eq!(fundida.tom.nome, "Am", "veio {}", fundida.tom.nome);
    }

    #[test]
    fn sem_secao_nao_estima() {
        assert!(estimar(&[], &[]).is_none());
    }
}
