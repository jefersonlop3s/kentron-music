//! A partitura em MusicXML: várias partes, cifra, marcas de seção e bateria.

use std::fmt::Write as _;

use super::{Grade, Nota, POR_SEMINIMA, Parte, barras};

/// As peças que se escrevem: nota do canal de percussão, nome, lugar na pauta e
/// cabeça em `x`.
pub(super) const PECAS: [(u8, &str, char, u8, bool); 7] = [
    (36, "Bumbo", 'F', 4, false),
    (38, "Caixa", 'C', 5, false),
    (45, "Tom", 'D', 5, false),
    (42, "Chimbal", 'G', 5, true),
    (46, "Chimbal aberto", 'G', 5, true),
    (49, "Prato de ataque", 'A', 5, true),
    (51, "Prato de condução", 'F', 5, true),
];

/// Armadura (quintas) do tom lido pelo motor; sem tom, nenhuma.
pub(super) fn armadura(nome: Option<&str>) -> i8 {
    let Some(nome) = nome else { return 0 };
    let mut letras = nome.chars();
    let base: i8 = match letras.next() {
        Some('F') => -1,
        Some('G') => 1,
        Some('D') => 2,
        Some('A') => 3,
        Some('E') => 4,
        Some('B') => 5,
        _ => 0,
    };
    let resto = letras.as_str();
    let alteracao = match resto.chars().next() {
        Some('#') => 7,
        Some('b') => -7,
        _ => 0,
    };
    let menor = if resto.ends_with('m') { -3 } else { 0 };
    match base + alteracao + menor {
        q if q > 7 => q - 12,
        q if q < -7 => q + 12,
        q => q,
    }
}

/// Passo, alteração e oitava de uma nota na grafia da armadura: das doze
/// posições no ciclo de quintas, as mais próximas do tom.
pub(super) fn grafia(midi: u8, quintas: i8) -> (char, i8, i8) {
    let grave = i32::from(quintas) - 4;
    let mut posicao = grave + (i32::from(midi % 12) * 7 - grave).rem_euclid(12);
    // Dobrado bemol ou sustenido atrapalha a leitura: vale o nome simples.
    match (posicao + 1).div_euclid(7) {
        ..=-2 => posicao += 12,
        2.. => posicao -= 12,
        _ => {}
    }
    let passo = b"FCGDAEB"[(posicao + 1).rem_euclid(7) as usize] as char;
    let alteracao = (posicao + 1).div_euclid(7);
    // A oitava é a da letra: Dó bemol 5 soa como Si 4.
    let oitava = (i32::from(midi) - alteracao).div_euclid(12) - 1;
    (passo, alteracao as i8, oitava as i8)
}

/// Clave de Sol com o 8 embaixo quando deixa a voz mais dentro da pauta.
pub(super) fn pede_oitava_abaixo(notas: &[Nota]) -> bool {
    let fora = |sobe: i32| -> i32 {
        notas
            .iter()
            .flat_map(|n| &n.midis)
            .map(|&m| {
                let escrita = i32::from(m) + sobe;
                (64 - escrita).max(0) + (escrita - 77).max(0)
            })
            .sum()
    };
    fora(12) < fora(0)
}

/// Quebra uma duração em figuras que existem (com ponto onde cabe).
pub(super) fn figuras(mut ticks: u32) -> Vec<(u32, &'static str, bool)> {
    const FIGURAS: [(u32, &str, bool); 8] = [
        (16, "whole", false),
        (12, "half", true),
        (8, "half", false),
        (6, "quarter", true),
        (4, "quarter", false),
        (3, "eighth", true),
        (2, "eighth", false),
        (1, "16th", false),
    ];
    let mut saida = Vec::new();
    while ticks > 0 {
        let figura = FIGURAS
            .iter()
            .find(|f| f.0 <= ticks)
            .copied()
            .unwrap_or(FIGURAS[7]);
        ticks -= figura.0;
        saida.push(figura);
    }
    saida
}

pub(super) fn escrever_notas(
    x: &mut String,
    percussao: bool,
    midis: &[u8],
    quintas: i8,
    ticks: u32,
    antes: &[u8],
    depois: &[u8],
) {
    let figuras = figuras(ticks);
    let ultima = figuras.len() - 1;
    for (i, (duracao, tipo, ponto)) in figuras.into_iter().enumerate() {
        let pausa = midis.is_empty();
        for k in 0..midis.len().max(1) {
            let ligada = |lado: &[u8]| midis.get(k).is_some_and(|m| lado.contains(m));
            // Peça de bateria não se liga: o que sobra da figura é pausa.
            let chega = !pausa && !percussao && (i > 0 || ligada(antes));
            let sai = !pausa && !percussao && (i < ultima || ligada(depois));
            let pausa = pausa || percussao && i > 0;
            if pausa && k > 0 {
                continue;
            }
            x.push_str("<note>");
            if k > 0 {
                x.push_str("<chord/>");
            }
            let peca = midis
                .get(k)
                .filter(|_| percussao && !pausa)
                .and_then(|m| PECAS.iter().find(|p| p.0 == *m));
            if let Some(&(_, _, passo, oitava, _)) = peca {
                let _ = write!(
                    x,
                    "<unpitched><display-step>{passo}</display-step><display-octave>{oitava}</display-octave></unpitched>"
                );
            } else if let Some(&midi) = midis.get(k).filter(|_| !pausa) {
                let (passo, alter, oitava) = grafia(midi, quintas);
                let _ = write!(x, "<pitch><step>{passo}</step>");
                if alter != 0 {
                    let _ = write!(x, "<alter>{alter}</alter>");
                }
                let _ = write!(x, "<octave>{oitava}</octave></pitch>");
            } else {
                x.push_str("<rest/>");
            }
            let _ = write!(x, "<duration>{duracao}</duration>");
            if chega {
                x.push_str("<tie type=\"stop\"/>");
            }
            if sai {
                x.push_str("<tie type=\"start\"/>");
            }
            if let Some(&(midi, ..)) = peca {
                let _ = write!(x, "<instrument id=\"PECA-I{midi}\"/>");
            }
            let _ = write!(x, "<type>{tipo}</type>");
            if ponto {
                x.push_str("<dot/>");
            }
            if peca.is_some_and(|p| p.4) {
                x.push_str("<notehead>x</notehead>");
            }
            if chega || sai {
                x.push_str("<notations>");
                if chega {
                    x.push_str("<tied type=\"stop\"/>");
                }
                if sai {
                    x.push_str("<tied type=\"start\"/>");
                }
                x.push_str("</notations>");
            }
            x.push_str("</note>\n");
        }
    }
}

/// O nome da música no cabeçalho; sem nome, nada.
fn obra(titulo: &str) -> String {
    let titulo = titulo.trim();
    if titulo.is_empty() {
        return String::new();
    }
    let texto = titulo
        .replace('&', "&amp;")
        .replace('<', "&lt;")
        .replace('>', "&gt;");
    format!("<work><work-title>{texto}</work-title></work>\n")
}

/// O que vai escrito sobre as pautas, por tick, e o nome da música.
#[derive(Default)]
pub(super) struct Anotacoes<'a> {
    pub titulo: &'a str,
    pub cifras: &'a [(u32, String)],
    pub marcas: &'a [(u32, String)],
}

pub(super) fn musicxml(
    partes: &[Parte],
    anotacoes: &Anotacoes,
    grade: &Grade,
    metro: (u8, u8),
    bpm: f32,
    quintas: i8,
) -> String {
    let &Anotacoes {
        titulo,
        cifras,
        marcas,
    } = anotacoes;
    let mut x = format!(
        "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<score-partwise version=\"3.1\">\n{}<part-list>\n",
        obra(titulo)
    );
    for (i, p) in partes.iter().enumerate() {
        let (n, nome, sigla, som) = (i + 1, p.nome, p.sigla, p.som);
        if p.percussao {
            let _ = write!(
                x,
                "<score-part id=\"P{n}\"><part-name>{nome}</part-name><part-abbreviation>{sigla}</part-abbreviation>"
            );
            for (midi, peca, ..) in PECAS {
                let _ = write!(
                    x,
                    "<score-instrument id=\"P{n}-I{midi}\"><instrument-name>{peca}</instrument-name><instrument-sound>{som}</instrument-sound></score-instrument>"
                );
            }
            for (midi, ..) in PECAS {
                // O MusicXML conta as peças do canal 10 a partir de 1.
                let _ = write!(
                    x,
                    "<midi-instrument id=\"P{n}-I{midi}\"><midi-channel>10</midi-channel><midi-unpitched>{}</midi-unpitched></midi-instrument>",
                    midi + 1
                );
            }
            x.push_str("</score-part>\n");
        } else {
            let _ = writeln!(
                x,
                "<score-part id=\"P{n}\"><part-name>{nome}</part-name><part-abbreviation>{sigla}</part-abbreviation><score-instrument id=\"P{n}-I1\"><instrument-name>{nome}</instrument-name><instrument-sound>{som}</instrument-sound></score-instrument><midi-instrument id=\"P{n}-I1\"><midi-program>{}</midi-program></midi-instrument></score-part>",
                p.timbre
            );
        }
    }
    x.push_str("</part-list>\n");
    for (i, p) in partes.iter().enumerate() {
        let _ = writeln!(x, "<part id=\"P{}\">", i + 1);
        for c in 0..grade.compassos {
            let (de, ate) = (c * grade.ticks_compasso, (c + 1) * grade.ticks_compasso);
            let _ = writeln!(x, "<measure number=\"{}\">", c + 1);
            if c == 0 {
                let _ = write!(
                    x,
                    "<attributes><divisions>{POR_SEMINIMA}</divisions><key><fifths>{quintas}</fifths></key><time><beats>{}</beats><beat-type>{}</beat-type></time><clef><sign>{}</sign>",
                    metro.0, metro.1, p.clave.0
                );
                if p.clave.1 > 0 {
                    let _ = write!(x, "<line>{}</line>", p.clave.1);
                }
                if p.oitava_abaixo {
                    x.push_str("<clef-octave-change>-1</clef-octave-change>");
                }
                x.push_str("</clef></attributes>\n");
                if i == 0 {
                    let _ = writeln!(x, "<direction><sound tempo=\"{bpm:.0}\"/></direction>");
                }
            }
            if i == 0 {
                for (_, texto) in marcas.iter().filter(|(t, _)| (de..ate).contains(t)) {
                    let _ = writeln!(
                        x,
                        "<direction placement=\"above\"><direction-type><rehearsal>{texto}</rehearsal></direction-type></direction>"
                    );
                }
            }
            for (tick, marca) in p.dinamicas.iter().filter(|(t, _)| (de..ate).contains(t)) {
                // Porcentagem do forte padrão, que é o que o editor toca.
                let volume = match *marca {
                    "f" => 106,
                    "mf" => 89,
                    "mp" => 71,
                    _ => 54,
                };
                let _ = writeln!(
                    x,
                    "<direction placement=\"below\"><direction-type><dynamics><{marca}/></dynamics></direction-type><offset>{}</offset><sound dynamics=\"{volume}\"/></direction>",
                    tick - de
                );
            }
            if p.nome == "Harmonia" {
                for (tick, nome) in cifras.iter().filter(|(t, _)| (de..ate).contains(t)) {
                    let _ = writeln!(
                        x,
                        "<direction placement=\"above\"><direction-type><words>{nome}</words></direction-type><offset>{}</offset></direction>",
                        tick - de
                    );
                }
            }
            let inicio_das_notas = x.len();
            let mut cursor = de;
            for (k, n) in p.notas.iter().enumerate() {
                if n.inicio >= ate || n.fim <= de {
                    continue;
                }
                let (a, b) = (n.inicio.max(de), n.fim.min(ate));
                if a > cursor {
                    escrever_notas(&mut x, p.percussao, &[], quintas, a - cursor, &[], &[]);
                }
                // Liga o que foi partido pela barra e, na parte sustentada, a
                // altura que a nota encostada repete.
                let vizinha = |v: Option<&Nota>| match v {
                    Some(v) if p.sustenta && (v.fim == n.inicio || v.inicio == n.fim) => {
                        v.midis.clone()
                    }
                    _ => Vec::new(),
                };
                let antes = if n.inicio < a {
                    n.midis.clone()
                } else {
                    vizinha(k.checked_sub(1).and_then(|i| p.notas.get(i)))
                };
                let depois = if n.fim > b {
                    n.midis.clone()
                } else {
                    vizinha(p.notas.get(k + 1))
                };
                escrever_notas(
                    &mut x,
                    p.percussao,
                    &n.midis,
                    quintas,
                    b - a,
                    &antes,
                    &depois,
                );
                cursor = b;
            }
            if cursor < ate {
                escrever_notas(&mut x, p.percussao, &[], quintas, ate - cursor, &[], &[]);
            }
            // Em compasso composto o tempo é a semínima pontuada.
            let por_tempo = if metro.1 == 8 && metro.0 % 3 == 0 {
                POR_SEMINIMA * 3 / 2
            } else {
                POR_SEMINIMA
            };
            let ligado = barras::marcar(&x[inicio_das_notas..], por_tempo);
            x.truncate(inicio_das_notas);
            x.push_str(&ligado);
            x.push_str("</measure>\n");
        }
        if p.percussao {
            x = x.replace("\"PECA-I", &format!("\"P{}-I", i + 1));
        }
        x.push_str("</part>\n");
    }
    x.push_str("</score-partwise>\n");
    x
}

#[cfg(test)]
mod testes_do_nome {
    use super::obra;

    #[test]
    fn o_nome_da_musica_vai_no_cabecalho_sem_quebrar_o_xml() {
        assert_eq!(
            obra(" Fé & <Graça> "),
            "<work><work-title>Fé &amp; &lt;Graça&gt;</work-title></work>\n"
        );
        assert_eq!(obra("  "), "");
    }
}
