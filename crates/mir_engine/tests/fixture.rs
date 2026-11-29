//! Fixture dourada da cifra com letra, e os negativos do alinhamento.
//!
//! O arquivo `.cho` gerado aqui é o **mesmo** que o teste de Flutter desenha
//! (`apps/kentron_app/test/cifra_com_letra_test.dart` lê este caminho): uma fonte
//! só, e os dois lados quebram juntos se o formato mudar.

use mir_engine::lyrics;
use mir_engine::sheet;
use mir_engine::{Opts, analyze_com_letra};
use notation_bundle::chordpro::write;

mod common;
use common::{cantar_quatro_frases, ruido};

/// Caminho da fixture, única para os dois lados (Rust e Flutter).
fn caminho_da_fixture() -> std::path::PathBuf {
    std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures/cifra-com-letra.cho")
}

#[test]
fn fixture_dourada_da_cifra_com_letra() {
    let audio = cantar_quatro_frases();
    let letra = lyrics::do_corpus("amazing").expect("corpus de domínio público");
    let (relatorio, alinhadas) =
        analyze_com_letra(&audio, &Opts::default(), Some(&letra), None, None);
    let musica = sheet::montar(
        &relatorio,
        &alinhadas,
        &sheet::Ficha {
            titulo: "Amazing Grace".to_owned(),
            origem: letra.origem.clone(),
            // A fixture declara a gravação: ela é sintética, e como toda gravação
            // tem dono próprio — o eixo do fonograma existe para dizer isso.
            fonograma: Some(lyrics::Fonograma {
                descricao: "áudio sintetizado pelo próprio teste".to_owned(),
                ano: Some(2026),
                titular: Some("kentron (fixture)".to_owned()),
            }),
            ano_corrente: 2026,
        },
    );
    let texto = write(&musica);

    let caminho = caminho_da_fixture();
    if std::env::var("MIR_ATUALIZAR_FIXTURE").is_ok() {
        std::fs::create_dir_all(caminho.parent().expect("diretório")).expect("criar diretório");
        std::fs::write(&caminho, &texto).expect("escrever fixture");
        return;
    }
    let esperado = std::fs::read_to_string(&caminho).unwrap_or_else(|erro| {
        panic!(
            "fixture ausente em {caminho:?} ({erro}). Gere com MIR_ATUALIZAR_FIXTURE=1 cargo test -p mir_engine fixture"
        )
    });
    assert_eq!(
        texto, esperado,
        "a cifra mudou de forma: confira se o app ainda desenha, e só então rode com MIR_ATUALIZAR_FIXTURE=1"
    );
}

/// A grade da cifra: **só sai quando é confiável**, e sai na régua dos acordes.
#[test]
fn a_grade_da_cifra_so_sai_quando_e_confiavel() {
    let audio = cantar_quatro_frases();
    let letra = lyrics::do_corpus("amazing").expect("corpus de domínio público");
    let (mut relatorio, alinhadas) =
        analyze_com_letra(&audio, &Opts::default(), Some(&letra), None, None);
    assert!(!alinhadas.is_empty(), "a fixture tem linhas");

    // O sintético desta casa **é** confiável: o `Tempo` dele nasce do próprio
    // analisador, então o tempo e a grade concordam — e a grade sai.
    assert!(
        relatorio.compasso.grade_confiavel(),
        "regra: {}",
        relatorio.compasso.regra
    );
    let linha = &alinhadas[0];
    let barras = sheet::barras_da_linha(&relatorio, linha);
    assert!(!barras.is_empty(), "grade confiável tem de produzir barra");
    let limite = linha.texto.chars().count();
    for par in barras.windows(2) {
        assert!(
            par[0] <= par[1],
            "as barras têm de vir em ordem: {barras:?}"
        );
    }
    for &posicao in &barras {
        assert!(
            posicao <= limite,
            "barra fora do texto ({posicao} > {limite})"
        );
    }

    // E o comentário da cifra **carrega a grade**: é o que o músico lê para
    // contar a barra, sem o motor afirmar um nome que ele não sabe.
    let ficha = sheet::Ficha {
        titulo: "Amazing Grace".to_owned(),
        origem: letra.origem.clone(),
        fonograma: None,
        ano_corrente: 2026,
    };
    let musica = sheet::montar(&relatorio, &alinhadas, &ficha);
    let comentario = musica
        .metadata
        .get("comment")
        .expect("a grade confiável entra no comentário");
    assert!(comentario.contains("compassos de"), "{comentario}");

    // Com o nível **discordando** (o aviso entre o `tempo.bpm` e a grade), nada
    // de barra nem de grade: contar errado é pior que não contar.
    relatorio.compasso.aviso_de_nivel = Some("razão 2.00 — a oitava".to_owned());
    assert!(!relatorio.compasso.grade_confiavel());
    assert!(
        sheet::barras_da_linha(&relatorio, linha).is_empty(),
        "sem grade confiável não pode haver barra"
    );
    let sem_grade = sheet::montar(&relatorio, &alinhadas, &ficha);
    let comentario = sem_grade.metadata.get("comment").map_or("", String::as_str);
    assert!(
        !comentario.contains("compassos de"),
        "grade não confiável não entra: {comentario}"
    );
}

#[test]
fn sem_voz_no_audio_a_confianca_cai_e_o_motor_nao_inventa() {
    let audio = ruido(6);
    let letra = lyrics::do_corpus("rock of ages").expect("corpus");
    let (_, alinhadas) = analyze_com_letra(&audio, &Opts::default(), Some(&letra), None, None);
    assert_eq!(
        alinhadas.len(),
        letra.linhas.len(),
        "sem frase vocal, a letra ainda precisa aparecer — só que com confiança baixa"
    );
    for linha in &alinhadas {
        assert!(
            linha.confianca <= 0.35,
            "confiança alta sem voz no áudio: {} em {:?}",
            linha.confianca,
            linha.texto
        );
    }
}

#[test]
fn sem_letra_nao_ha_linha_nenhuma() {
    let audio = cantar_quatro_frases();
    let (_, alinhadas) = analyze_com_letra(&audio, &Opts::default(), None, None, None);
    assert!(alinhadas.is_empty(), "sem letra, nada de linha");
}

/// Cifra nascida de **extração pelo usuário** não publica (ADR-0012): é o
/// portão, provado no sentido negativo.
#[test]
fn extracao_do_usuario_bloqueia_publicacao() {
    let audio = cantar_quatro_frases();
    let letra = lyrics::Letra {
        origem: lyrics::Origem::ExtraidaPeloUsuario {
            responsavel: "o próprio músico".to_owned(),
            obra: None,
        },
        linhas: vec!["linha extraída do áudio".to_owned()],
    };
    let (relatorio, alinhadas) =
        analyze_com_letra(&audio, &Opts::default(), Some(&letra), None, None);
    let musica = sheet::montar(
        &relatorio,
        &alinhadas,
        &sheet::Ficha {
            titulo: "extraída".to_owned(),
            origem: letra.origem.clone(),
            fonograma: None,
            ano_corrente: 2026,
        },
    );
    assert_eq!(
        musica.metadata.get("lyrics_scope").map(String::as_str),
        Some("grupo")
    );
    let erro = sheet::pode_publicar(&musica).expect_err("escopo grupo tem de reprovar");
    assert!(erro.contains("escopo privado do grupo"), "{erro}");
    // E a cifra diz de quem é o ato, para quem ler saber.
    let origem = musica
        .metadata
        .get("lyrics_source")
        .expect("procedência declarada");
    assert!(origem.contains("o próprio músico"), "{origem}");
}
