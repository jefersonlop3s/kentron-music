use super::agudo::{SOLO_ALTURAS, notas_do_solo};
use super::escrita::{Anotacoes, armadura, grafia, musicxml};
use super::leitura::{ataques, dividir_nos_ataques, notas_do_acorde};
use super::{Grade, Nota, Parte, parar_em};
use crate::pitch_polifonico::NotaPolifonica;

fn nota(inicio_s: f32, fim_s: f32, midi: u8) -> NotaPolifonica {
    NotaPolifonica {
        inicio_s,
        fim_s,
        midi,
        amplitude: 1.0,
        ataque: 0.0,
        pico: 0.0,
        preenchimento: 0.0,
    }
}

#[test]
fn a_nota_repetida_e_partida_nos_ataques() {
    let taxa = 8_000u32;
    // Duas palhetadas: silêncio, tom, cai, tom de novo.
    let sinal: Vec<f32> = (0..taxa)
        .map(|i| {
            let t = i as f32 / taxa as f32;
            let forte = (0.2..0.45).contains(&t) || t >= 0.6;
            let volume = if forte { 0.5 } else { 0.001 };
            volume * (std::f32::consts::TAU * 220.0 * t).sin()
        })
        .collect();
    let achados = ataques(&sinal, taxa);
    assert_eq!(achados.len(), 2, "{achados:?}");
    let partes = dividir_nos_ataques(&[nota(0.2, 0.9, 34)], &achados);
    assert_eq!(partes.len(), 2);
    assert!((partes[1].inicio_s - 0.6).abs() < 0.03);
}

#[test]
fn o_que_dois_acordes_tem_em_comum_fica_na_mesma_altura() {
    let db = notas_do_acorde("Db").unwrap();
    let bbm = notas_do_acorde("Bbm").unwrap();
    assert_eq!(db.iter().filter(|m| bbm.contains(m)).count(), 2);
}

#[test]
fn o_meio_diminuto_tem_as_quatro_notas() {
    let notas = notas_do_acorde("Bm7(b5)").unwrap();
    let mut classes: Vec<u8> = notas.iter().map(|m| m % 12).collect();
    classes.sort_unstable();
    assert_eq!(classes, [2, 5, 9, 11]);
}

#[test]
fn no_solo_vale_a_altura_que_acabou_de_subir() {
    // A primeira nota continua forte quando a segunda ataca.
    let mut quadros = vec![[0.0f32; SOLO_ALTURAS]; 16];
    for (f, q) in quadros.iter_mut().enumerate() {
        if f >= 4 {
            q[6] = if f == 4 { 1.0 } else { 0.9 };
        }
        if f >= 9 {
            q[8] = if f == 9 { 0.6 } else { 0.5 };
        }
    }
    let alturas: Vec<u8> = notas_do_solo(&quadros, 0.06, 0.0)
        .iter()
        .map(|n| n.midi)
        .collect();
    assert_eq!(alturas, [85, 87]);
}

#[test]
fn a_grafia_segue_a_armadura() {
    assert_eq!(armadura(Some("Gb")), -6);
    assert_eq!(armadura(Some("Bbm")), -5);
    assert_eq!(armadura(Some("F#m")), 3);
    assert_eq!(armadura(None), 0);
    // Si em Sol bemol é Dó bemol, na oitava de cima.
    assert_eq!(grafia(71, -6), ('C', -1, 5));
    assert_eq!(grafia(61, -6), ('D', -1, 4));
    assert_eq!(grafia(61, 2), ('C', 1, 4));
    assert_eq!(grafia(60, 0), ('C', 0, 4));
    assert_eq!(grafia(69, -5), ('A', 0, 4));
}

#[test]
fn a_partitura_traz_as_marcas_e_a_bateria() {
    let grade = Grade {
        inicio_s: 0.0,
        tick_s: 0.125,
        ticks_compasso: 16,
        compassos: 2,
        tempos: &[],
        ticks_batida: 4,
    };
    let bateria = Parte {
        nome: "Bateria",
        sigla: "Bat.",
        som: "drum.group.set",
        clave: ("percussion", 0),
        oitava_abaixo: false,
        timbre: 1,
        sustenta: false,
        percussao: true,
        dinamicas: Vec::new(),
        notas: vec![Nota {
            inicio: 0,
            fim: 5,
            midis: vec![36, 42],
        }],
    };
    let marcas = [(0, "Introdução · solo: piano".to_owned())];
    let anotacoes = Anotacoes {
        marcas: &marcas,
        ..Anotacoes::default()
    };
    let xml = musicxml(&[bateria], &anotacoes, &grade, (4, 4), 90.0, 0);
    let conta = |nome: &str| {
        xml.matches(&format!("<{nome}>")).count() + xml.matches(&format!("<{nome}/>")).count()
    };
    assert_eq!(conta("rehearsal"), 1);
    // Bumbo e chimbal juntos; o que sobra da duração vira pausa, sem ligadura.
    assert_eq!(conta("unpitched"), 2);
    assert_eq!(conta("notehead"), 1);
    assert_eq!(xml.matches("<tie ").count(), 0);
    assert!(xml.contains("<instrument id=\"P1-I36\"/>"), "{xml}");
    assert!(xml.contains("<sign>percussion</sign></clef>"), "{xml}");
    // Sem isto o editor adivinha pelo nome, e erra.
    assert!(
        xml.contains("<instrument-sound>drum.group.set</instrument-sound>"),
        "{xml}"
    );
    assert!(
        xml.contains("<part-abbreviation>Bat.</part-abbreviation>"),
        "{xml}"
    );
}

#[test]
fn nada_passa_do_fim_da_musica() {
    let nota = |inicio, fim| Nota {
        inicio,
        fim,
        midis: vec![60],
    };
    let mut notas = vec![nota(0, 4), nota(14, 20), nota(16, 18)];
    parar_em(&mut notas, 16);
    let restam: Vec<_> = notas.iter().map(|n| (n.inicio, n.fim)).collect();
    assert_eq!(restam, [(0, 4), (14, 16)]);
}
