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

use crate::chords::{ChordSegment, Qualidade};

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
    /// Distância para o melhor tom de **outra** tônica. Baixa = ambíguo.
    pub margem: f32,
    /// A **mediante** confirmou o modo: `Some(true)` = menor (o `III` maior
    /// apareceu), `Some(false)` = maior (o `iii` menor apareceu), `None` =
    /// ausente — o modo veio só da tríade.
    pub mediante: Option<bool>,
}

/// A tríade do método, em classes relativas à tônica: `(grau, qualidade, peso)`.
///
/// O **centro** pesa mais que os vizinhos (`I` 3,0 · `V` 2,0 · `IV` 1,8): é o
/// que faz o pedal da tônica vencer o `V` — medido no *Redemption*, onde o
/// `D5` de 47% é `I` de D e `V` de G ao mesmo tempo.
fn trindade(menor: bool) -> [(usize, Qualidade, f32); 3] {
    if menor {
        [
            (0, Qualidade::Menor, 3.0),
            (5, Qualidade::Menor, 1.8),
            (7, Qualidade::Maior, 2.0),
        ]
    } else {
        [
            (0, Qualidade::Maior, 3.0),
            (5, Qualidade::Maior, 1.8),
            (7, Qualidade::Maior, 2.0),
        ]
    }
}

/// A qualidade **de base** importa, não a extensão: `Am7` é o `i` de A menor,
/// `Fmaj7` é o `IV`, `G9` é o `V`. Comparar a enum exata fazia o acorde com
/// sétima/nona **não contar** — medido na sequência do dono (2026-12-03), em que
/// o `Am7` é a tônica e o ciclo não a via.
pub(crate) fn combina(qualidade: Qualidade, esperada: Qualidade) -> bool {
    use Qualidade::{
        Diminuto, Maior, MaiorSete, MeioDiminuto, Menor, MenorNona, MenorSete, Nona, Seis, Sete,
        SeteNona,
    };
    matches!(
        (qualidade, esperada),
        (Maior | Sete | MaiorSete | Seis | Nona | SeteNona, Maior)
            | (Menor | MenorSete | MenorNona, Menor)
            | (MeioDiminuto, Diminuto)
    )
}

/// O **modo** pela mediante: a **classe** da terça acima da tônica.
///
/// - raiz a uma **terça menor** (grau 3) → menor (`III`; em Dm, `F`);
/// - raiz a uma **terça maior** (grau 4) → maior (`iii`; em D, `F#m`).
///
/// A **qualidade do acorde não importa**: `Bb5` (potência) tem a raiz no
/// terceiro grau menor de G e já diz "menor" — é o caso do *Mountain Climbing*,
/// onde a guitarra em drop D toca quintas. Medido no *Redemption*: `F` maior 7%
/// × `F#m` 0% → `Dm`.
pub(crate) fn mediante(acordes: &[ChordSegment], tonica: usize) -> Option<bool> {
    let mut menor = 0.0_f32;
    let mut maior = 0.0_f32;
    for trecho in acordes {
        let grau = (trecho.tonica + 12 - tonica % 12) % 12;
        let duracao = (trecho.fim_s - trecho.inicio_s).max(0.0);
        if grau == 3 {
            menor += duracao;
        }
        if grau == 4 {
            maior += duracao;
        }
    }
    if (menor - maior).abs() < 1e-6 {
        None
    } else if menor > maior {
        Some(true)
    } else {
        Some(false)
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
                let Some((_, esperada, peso)) = alvo.iter().find(|(g, _, _)| *g == grau) else {
                    continue;
                };
                let duracao = (trecho.fim_s - trecho.inicio_s).max(0.0);
                // Potência e `sus` confirmam a **raiz**, não a qualidade: contam
                // **meia** (o dono: "riffs não definem acordes").
                if combina(trecho.qualidade, *esperada) {
                    forca += peso * duracao;
                } else if matches!(
                    trecho.qualidade,
                    Qualidade::Potencia | Qualidade::SusQuatro | Qualidade::SusDois
                ) {
                    forca += 0.5 * peso * duracao;
                }
            }
            candidatos.push((forca / total, tonica, menor));
        }
    }
    candidatos.sort_by(|a, b| b.0.partial_cmp(&a.0).unwrap_or(std::cmp::Ordering::Equal));
    let (forca, tonica, modo_triade) = candidatos[0];
    if forca <= 0.0 {
        return None; // só potência/sus: os acordes não definem o tom
    }
    // A **mediante** decide o modo quando aparece (o `I/IV/V` não separa maior de
    // menor quando o `IV` é maior); sem ela, vale o modo da tríade.
    let mediante = mediante(acordes, tonica);
    let menor = mediante.unwrap_or(modo_triade);
    let forca = candidatos
        .iter()
        .find(|(_, t, m)| *t == tonica && *m == menor)
        .map_or(candidatos[0].0, |c| c.0);
    // A margem é contra **outra tônica**: é a ambiguidade que interessa ao app.
    let concorrente = candidatos
        .iter()
        .filter(|(_, t, _)| *t != tonica)
        .map(|c| c.0)
        .fold(0.0_f32, f32::max);
    Some(Estimativa {
        tonica,
        menor,
        nome: crate::chords::nome_do_tom(tonica, menor),
        forca,
        margem: forca - concorrente,
        mediante,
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

    /// Cifra verdadeira, um acorde por compasso (repetições aproximam o pedal).
    fn sequencia(itens: &[(usize, Qualidade, f32)]) -> Vec<ChordSegment> {
        itens.iter().map(|&(t, q, d)| seg(t, q, d)).collect()
    }

    use Qualidade::{Maior, Menor, MenorSete, Potencia, Sete};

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
    fn a_mediante_decide_o_modo_do_redemption() {
        // Tríade de D maior: D (I), G (IV), A (V). A mediante é `F` maior (III),
        // não `F#m` — então o modo é **menor**, apesar da tríade.
        let acordes = sequencia(&[
            (2, Maior, 4.0),
            (7, Maior, 1.0),
            (9, Maior, 1.0),
            (5, Maior, 1.0),
        ]);
        let e = estimar(&acordes).expect("tom");
        assert_eq!(e.nome, "Dm", "veio {}", e.nome);
        assert_eq!(e.mediante, Some(true));
    }

    #[test]
    fn a_mediante_e_a_raiz_mesmo_em_potencia() {
        // `G5` (tônica) + `Bb5` (terça menor, potência): o modo é **menor**.
        let acordes = sequencia(&[(7, Potencia, 2.0), (10, Potencia, 1.0)]);
        let e = estimar(&acordes).expect("tom");
        assert_eq!(e.mediante, Some(true), "Bb5 é a III de Gm");
        assert_eq!(e.nome, "Gm", "veio {}", e.nome);
    }

    #[test]
    fn a_extensao_nao_esconde_a_triade() {
        // `Am7 · Dm7 · E7` — o `i`, o `iv` e o `V` com sétima. Antes, a
        // comparação exata da qualidade fazia o `Am7` não contar como `i`.
        let acordes = sequencia(&[(9, MenorSete, 2.0), (2, MenorSete, 2.0), (4, Sete, 2.0)]);
        let e = estimar(&acordes).expect("tom");
        assert_eq!(e.nome, "Am", "veio {}", e.nome);
    }

    #[test]
    fn sem_mediante_o_modo_vem_da_triade() {
        // `C G Am F` não tem mediante: fica maior.
        let acordes = sequencia(&[
            (0, Maior, 1.0),
            (7, Maior, 1.0),
            (9, Menor, 1.0),
            (5, Maior, 1.0),
        ]);
        let e = estimar(&acordes).expect("tom");
        assert_eq!(e.nome, "C");
        assert_eq!(e.mediante, None);
    }

    #[test]
    fn potencia_sozinha_nao_decide() {
        // Riff de quintas: a raiz conta, a qualidade não — a margem fica baixa.
        let acordes = sequencia(&[(2, Potencia, 1.0), (9, Potencia, 1.0)]);
        let e = estimar(&acordes).expect("tom fraco");
        assert!(e.margem < 0.2, "margem alta demais: {}", e.margem);
    }

    #[test]
    fn sem_acorde_nao_estima() {
        assert!(estimar(&[]).is_none());
    }
}
