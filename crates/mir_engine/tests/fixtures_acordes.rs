//! Fixtures de **nomes de acorde** (R1-A): inversões, `6/9` e acidentes duplos.
//!
//! O item da R1-A dizia "a nomeação já os cobre". Estes fixtures existem para
//! **provar**, não para repetir a frase: cada caso é uma entrada com o resultado
//! esperado, e o que falhar vira defeito com nome (medido em 2026-12-10).

use mir_engine::chords::{self, Qualidade};

/// Inversão escrita como o músico escreve: `G/B`, `C/E`, `D/F#`, `Am7/G`.
#[test]
fn inversoes_pelo_baixo() {
    // G/B — tônica G (7), baixo B (35 = B2).
    assert_eq!(
        chords::com_baixo(7, Qualidade::Maior, 35),
        Some("G/B".to_owned())
    );
    // C/E — baixo E (40 = E2).
    assert_eq!(
        chords::com_baixo(0, Qualidade::Maior, 40),
        Some("C/E".to_owned())
    );
    // D/F# — baixo F# (42 = F#2). A grafia vem do **tom**: sem ela a função
    // neutra devolve `D/Gb` (o mesmo som, outro nome) — por isso aqui se usa
    // `com_baixo_com` com sustenidos, que é o caminho do produto.
    assert_eq!(
        chords::com_baixo_com(
            2,
            Qualidade::Maior,
            42,
            chords::Grafia {
                tom: 2, // D
                menor: false,
                pratica: true,
                acidentes: chords::Acidentes::Sustenidos,
            }
        ),
        Some("D/F#".to_owned())
    );
    // Am7/G — baixo G (43 = G2).
    assert_eq!(
        chords::com_baixo(9, Qualidade::MenorSete, 43),
        Some("Am7/G".to_owned())
    );
    // Baixo que **não é nota do acorde** não é inversão: devolve `None`.
    assert_eq!(chords::com_baixo(0, Qualidade::Maior, 38), None); // C/D
}

/// `6/9` — o acorde que o repertório usa e que a nomeação precisa **transpor**
/// sem comer o sufixo.
#[test]
fn seis_nona_sobrevive_a_transposicao() {
    assert_eq!(
        mir_engine::sheet::transpor_por_intervalo("C6/9", 2),
        "D6/9",
        "6/9 é sufixo e não pode virar acidente da raiz"
    );
    assert_eq!(
        mir_engine::sheet::transpor_por_intervalo("Bb6/9", 2),
        "C6/9"
    );
}

/// Acidentes **duplos** (`Bbb`, `F##`, `Cbb`, `E#`): a classe tem de ser lida, e
/// a transposição **respella** para o enarmônico simples (é o contrato do
/// módulo: `Bbb` sai `A`, como o músico lê).
#[test]
fn acidentes_duplos_sao_lidos() {
    // A classe, que é o som — foi o defeito que o fixture achou (a tabela de
    // nomes não lia acidente duplo e caía em C).
    assert_eq!(chords::classe_do_nome("Bbb"), Some(9)); // A
    assert_eq!(chords::classe_do_nome("F##"), Some(7)); // G
    assert_eq!(chords::classe_do_nome("Cbb"), Some(10)); // Bb
    assert_eq!(chords::classe_do_nome("E#"), Some(5)); // F
    assert_eq!(chords::classe_do_nome("G##"), Some(9)); // A
    // A transposição respella: o nome teórico vira o prático.
    assert_eq!(mir_engine::sheet::transpor_por_intervalo("Bbb", 0), "A");
    assert_eq!(mir_engine::sheet::transpor_por_intervalo("F##", 0), "G");
    // E sobe certo a partir da classe lida: Bbb + 2 = B.
    assert_eq!(mir_engine::sheet::transpor_por_intervalo("Bbb", 2), "B");
}

/// **Propriedade**: subir `k` e descer `k` volta à **mesma classe**. O nome pode
/// mudar de grafia (o módulo respella para o enarmônico simples: `C#` sobe e
/// volta como `Db`) — o som, não.
#[test]
fn transpor_ida_e_volta_preserva_a_classe() {
    let raizes = [
        "C", "C#", "Db", "D", "Eb", "E", "F", "F#", "Gb", "G", "Ab", "A", "Bb", "B",
    ];
    let sufixos = ["", "m", "7", "m7", "7M", "sus4", "dim", "5", "6", "9", "m9"];
    for raiz in raizes {
        for sufixo in sufixos {
            let nome = format!("{raiz}{sufixo}");
            for k in 0..12 {
                let ida = mir_engine::sheet::transpor_por_intervalo(&nome, k);
                let volta = mir_engine::sheet::transpor_por_intervalo(&ida, 12 - k);
                let classe = |n: &str| {
                    let len = n
                        .char_indices()
                        .find(|(_, c)| !c.is_ascii_alphabetic() && *c != '#' && *c != 'b')
                        .map_or(n.len(), |(i, _)| i);
                    chords::classe_do_nome(&n[..len])
                };
                assert_eq!(
                    classe(&volta),
                    classe(&nome),
                    "ida e volta mudou a classe de {nome} com k={k} (passou por {ida}, voltou {volta})"
                );
            }
        }
    }
}

/// **Propriedade**: transpor preserva a **classe do acorde** — a raiz transposta
/// é a raiz original mais `k`, módulo 12. Se a enarmonia mudar a classe, a cifra
/// mente sobre o som.
#[test]
fn transpor_preserva_a_classe() {
    let raizes = [
        "C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B",
    ];
    for raiz in raizes {
        let base = chords::classe_do_nome(raiz).expect("raiz válida");
        for k in 0..12u8 {
            let ida = mir_engine::sheet::transpor_por_intervalo(raiz, k.into());
            let classe = chords::classe_do_nome(&ida).expect("raiz transposta válida");
            assert_eq!(
                classe,
                (base + usize::from(k)) % 12,
                "{raiz} + {k} = {ida} com classe errada"
            );
        }
    }
}
