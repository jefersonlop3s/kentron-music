//! Escrita de partitura (MusicXML) e tablatura (GPIF/ATEX) — corte B do R4.

use notation_bundle::notacao::{
    CompassoNotado, EventoNotado, Instrumento, NotaNotada, Partitura, TICKS_POR_SEMINIMA,
    TRASTE_MAX,
};
use notation_bundle::{atex, musicxml};

fn contrabaixo() -> Instrumento {
    Instrumento {
        nome: "Contrabaixo".to_owned(),
        cordas: Some(vec![28, 33, 38, 43]),
    }
}

fn base() -> Partitura {
    Partitura {
        titulo: "Titulo & <Teste>".to_owned(),
        artista: Some("Artista".to_owned()),
        tom: Some("C".to_owned()),
        compasso: (4, 4),
        bpm: 120.0,
        instrumento: contrabaixo(),
        compassos: Vec::new(),
    }
}

#[test]
fn musicxml_escreve_e_o_parser_le_de_volta() {
    let mut p = base();
    p.compassos = vec![
        CompassoNotado {
            eventos: vec![
                EventoNotado {
                    inicio_ticks: 0,
                    duracao_ticks: 0,
                    notas: Vec::new(),
                    acorde: Some("C".to_owned()),
                },
                EventoNotado {
                    inicio_ticks: 0,
                    duracao_ticks: 4,
                    notas: vec![NotaNotada {
                        midi: 36,
                        corda: Some(3),
                        traste: Some(3),
                    }],
                    acorde: None,
                },
                EventoNotado {
                    inicio_ticks: 4,
                    duracao_ticks: 0,
                    notas: Vec::new(),
                    acorde: Some("G/B".to_owned()),
                },
                EventoNotado {
                    inicio_ticks: 4,
                    duracao_ticks: 4,
                    notas: vec![NotaNotada {
                        midi: 43,
                        corda: Some(1),
                        traste: Some(0),
                    }],
                    acorde: None,
                },
                EventoNotado {
                    inicio_ticks: 8,
                    duracao_ticks: 0,
                    notas: Vec::new(),
                    acorde: Some("Am".to_owned()),
                },
                EventoNotado {
                    inicio_ticks: 8,
                    duracao_ticks: 8,
                    notas: vec![NotaNotada {
                        midi: 33,
                        corda: Some(3),
                        traste: Some(0),
                    }],
                    acorde: None,
                },
            ],
        },
        CompassoNotado {
            eventos: vec![
                EventoNotado {
                    inicio_ticks: 0,
                    duracao_ticks: 0,
                    notas: Vec::new(),
                    acorde: Some("F".to_owned()),
                },
                EventoNotado {
                    inicio_ticks: 8,
                    duracao_ticks: 0,
                    notas: Vec::new(),
                    acorde: Some("C/E".to_owned()),
                },
            ],
        },
    ];
    let xml = musicxml::write(&p).expect("escrita MusicXML");
    assert!(xml.contains("<score-partwise version=\"4.0\">"));
    assert!(xml.contains("<divisions>4</divisions>"));
    assert!(xml.contains("<kind>major</kind>"));
    assert!(!xml.contains("<root-alter>0</root-alter>"));
    assert!(xml.contains("<work-title>Titulo &amp; &lt;Teste&gt;</work-title>"));

    let song = musicxml::parse(&xml).expect("o próprio parser lê a saída");
    assert_eq!(
        song.metadata.get("title").map(String::as_str),
        Some("Titulo & <Teste>")
    );
    assert_eq!(
        song.metadata.get("composer").map(String::as_str),
        Some("Artista")
    );
    assert_eq!(song.metadata.get("key").map(String::as_str), Some("C"));
    assert_eq!(song.metadata.get("time").map(String::as_str), Some("4/4"));

    let line = &song.sections[0].lines[0];
    let acordes: Vec<&str> = line.chords.iter().map(|c| c.chord.as_str()).collect();
    assert_eq!(acordes, vec!["C", "G/B", "Am", "F", "C/E"]);
    assert_eq!(TICKS_POR_SEMINIMA, 4);
}

#[test]
fn musicxml_escreve_a_clave_do_instrumento() {
    let com = |cordas: Option<Vec<u8>>, midi: u8| {
        let mut p = base();
        p.instrumento.cordas = cordas;
        p.compassos = vec![CompassoNotado {
            eventos: vec![EventoNotado {
                inicio_ticks: 0,
                duracao_ticks: 4,
                notas: vec![NotaNotada {
                    midi,
                    corda: None,
                    traste: None,
                }],
                acorde: None,
            }],
        }];
        musicxml::write(&p).expect("escrita MusicXML")
    };
    let oito_abaixo = "<clef-octave-change>-1</clef-octave-change>";

    let baixo = com(contrabaixo().cordas, 34);
    assert!(baixo.contains("<sign>F</sign>") && baixo.contains(oito_abaixo));
    // A clave não mexe na altura: Si bemol 1 continua sendo oitava 1.
    assert!(baixo.contains("<octave>1</octave>"));

    let violao = com(Some(vec![40, 45, 50, 55, 59, 64]), 52);
    assert!(violao.contains("<sign>G</sign>") && violao.contains(oito_abaixo));

    let grave = com(None, 43);
    assert!(grave.contains("<sign>F</sign>") && !grave.contains(oito_abaixo));
    let agudo = com(None, 72);
    assert!(agudo.contains("<sign>G</sign>") && !agudo.contains(oito_abaixo));

    let mut vazia = base();
    vazia.compassos = Vec::new();
    let xml = musicxml::write(&vazia).expect("partitura sem compassos");
    assert!(xml.contains("<sign>F</sign>"));
}

#[test]
fn musicxml_recusa_cifra_fora_do_vocabulario() {
    let mut p = base();
    p.compassos = vec![CompassoNotado {
        eventos: vec![EventoNotado {
            inicio_ticks: 0,
            duracao_ticks: 0,
            notas: Vec::new(),
            acorde: Some("Cqualsquer".to_owned()),
        }],
    }];
    let erro = musicxml::write(&p).expect_err("sufixo desconhecido tem de falhar");
    assert!(erro.contains("sufixo"), "{erro}");
}

#[test]
fn musicxml_escreve_acorde_com_bemol_e_sustenido() {
    let mut p = base();
    p.compassos = vec![CompassoNotado {
        eventos: vec![
            EventoNotado {
                inicio_ticks: 0,
                duracao_ticks: 0,
                notas: Vec::new(),
                acorde: Some("Bb".to_owned()),
            },
            EventoNotado {
                inicio_ticks: 8,
                duracao_ticks: 0,
                notas: Vec::new(),
                acorde: Some("F#m7".to_owned()),
            },
        ],
    }];
    let xml = musicxml::write(&p).expect("acordes com acidente");
    let song = musicxml::parse(&xml).expect("parse");
    let acordes: Vec<&str> = song.sections[0].lines[0]
        .chords
        .iter()
        .map(|c| c.chord.as_str())
        .collect();
    assert_eq!(acordes, vec!["Bb", "F#m7"]);
}

#[test]
fn atex_escreve_gpif_com_tablatura_e_o_parser_le() {
    let mut p = base();
    p.compassos = vec![CompassoNotado {
        eventos: vec![
            EventoNotado {
                inicio_ticks: 0,
                duracao_ticks: 4,
                notas: vec![NotaNotada {
                    midi: 36,
                    corda: Some(3),
                    traste: Some(3),
                }],
                acorde: Some("C".to_owned()),
            },
            EventoNotado {
                inicio_ticks: 4,
                duracao_ticks: 4,
                notas: vec![NotaNotada {
                    midi: 43,
                    corda: Some(1),
                    traste: Some(0),
                }],
                acorde: None,
            },
            EventoNotado {
                inicio_ticks: 8,
                duracao_ticks: 4,
                notas: vec![NotaNotada {
                    midi: 33,
                    corda: Some(3),
                    traste: Some(0),
                }],
                acorde: None,
            },
            EventoNotado {
                inicio_ticks: 12,
                duracao_ticks: 4,
                notas: vec![NotaNotada {
                    midi: 29,
                    corda: Some(4),
                    traste: Some(1),
                }],
                acorde: None,
            },
        ],
    }];
    let gpif = atex::write(&p).expect("escrita GPIF");
    assert!(gpif.contains("<Pitches>28 33 38 43</Pitches>"));
    assert!(gpif.contains("<String>3</String>"));
    assert!(gpif.contains("<Fret>3</Fret>"));
    assert!(gpif.contains("<Pitch>36</Pitch>"));
    assert!(gpif.contains("<TimeNumerator>4</TimeNumerator>"));
    assert!(gpif.contains("<Pitch>29</Pitch>"));

    let song = atex::parse(&gpif).expect("o parser ATEX lê a saída");
    assert_eq!(
        song.metadata.get("title").map(String::as_str),
        Some("Titulo & <Teste>")
    );
    assert_eq!(
        song.metadata.get("artist").map(String::as_str),
        Some("Artista")
    );
    assert_eq!(song.metadata.get("time").map(String::as_str), Some("4/4"));
    assert_eq!(song.metadata.get("tempo").map(String::as_str), Some("120"));
    assert_eq!(song.metadata.get("key").map(String::as_str), Some("C"));
    assert_eq!(song.sections[0].lines[0].chords[0].chord, "C");
    assert_eq!(TRASTE_MAX, 24);
}

#[test]
fn atex_recusa_tablatura_incoerente_ou_vazia() {
    let mut p = base();
    p.compassos = vec![CompassoNotado {
        eventos: vec![EventoNotado {
            inicio_ticks: 0,
            duracao_ticks: 4,
            notas: vec![NotaNotada {
                midi: 36,
                corda: Some(3),
                traste: Some(4),
            }],
            acorde: None,
        }],
    }];
    let erro = atex::write(&p).expect_err("traste errado");
    assert!(erro.contains("não 36"), "{erro}");

    let mut p = base();
    p.compassos = vec![CompassoNotado {
        eventos: vec![EventoNotado {
            inicio_ticks: 0,
            duracao_ticks: 0,
            notas: Vec::new(),
            acorde: Some("C".to_owned()),
        }],
    }];
    let erro = atex::write(&p).expect_err("sem notas não é tablatura");
    assert!(
        erro.contains("sem notas") || erro.contains("afinação"),
        "{erro}"
    );

    let mut p = base();
    p.compassos = vec![CompassoNotado {
        eventos: vec![EventoNotado {
            inicio_ticks: 0,
            duracao_ticks: 4,
            notas: vec![NotaNotada {
                midi: 36,
                corda: Some(3),
                traste: Some(3),
            }],
            acorde: None,
        }],
    }];
    p.instrumento.cordas = None;
    let erro = atex::write(&p).expect_err("tablatura sem afinação");
    assert!(erro.contains("afinação"), "{erro}");
}
