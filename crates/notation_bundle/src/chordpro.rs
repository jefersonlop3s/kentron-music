//! ChordPro parser and model.
//!
//! This module implements the parsing of .cho files into a canonical
//! song representation.

use std::collections::HashMap;

/// Valida o compasso que o músico digita: `N/D` na **notação convencional** —
/// `D ∈ {2, 4, 8, 16, 32}` e `N` inteiro de 1 a 32.
///
/// O número de baixo **é a figura de nota** que vale um tempo — 2 = semibreve,
/// 4 = semínima, 8 = colcheia, 16 = semicolcheia —, e é isso que a cifra grafa.
///
/// **O que este validador recusa existe, e a recusa diz onde** (a lista completa
/// das oito categorias de compasso está em
/// `docs/insights/2026-11-29-taxonomia-dos-compassos-e-o-que-o-motor-cobre.md`):
///
/// - **denominador não diádico** (`7/5`, `3/10`, `2/5`, `7/12`): é o **compasso
///   irracional** — o número de baixo deixa de ser figura de nota e passa a ser
///   divisão de quiáltera. Sistema de **Henry Cowell** (*New Musical Resources*,
///   1930), usado por **Thomas Adès** e **Brian Ferneyhough**. A cifra do app
///   **não grafa** essa notação, então a recusa é de **produto** — mas ela
///   **diz isso**, em vez de negar que o compasso exista.
/// - **numerador fracionário** (`2½/4`, `3½/8`, `4⅓/4`): o **compasso
///   fracionário**, também da notação contemporânea.
/// - **amétrico** (sem barras, guiado pelo fraseado): não é recusa de diretiva —
///   o compasso simplesmente **não é declarado**, e o motor fica
///   `indeterminado` em vez de inventar uma grade.
///
/// Quem quer **sete tempos** na notação convencional escreve `7/8` (a partitura
/// usa a forma aditiva, `2+2+3`). E o motor **não inventa** o nome do compasso:
/// ele sugere em comentário, porque acerta 1 de 8 no gabarito independente —
/// quem grava `{time: …}` é o músico, e validar aqui é o que impede o app de
/// gravar um compasso que ele não pode desenhar.
///
/// # Errors
///
/// Devolve a **razão** — e, quando é o caso, a saída (`7/8`) — para o músico
/// saber o que digitar.
pub fn metro_valido(valor: &str) -> Result<(u8, u8), String> {
    const FIGURAS: [u8; 5] = [2, 4, 8, 16, 32];
    let texto = valor.trim();
    let (cima, baixo) = texto.split_once('/').ok_or_else(|| {
        format!(
            "compasso {texto:?}: use `N/D`, com o número de baixo sendo a figura de nota \
             (2, 4, 8, 16 ou 32)"
        )
    })?;
    let n: u8 = cima.trim().parse().map_err(|_| {
        format!(
            "compasso {texto:?}: o número de cima tem de ser um inteiro na notação desta \
             cifra — compassos **fracionários** ({cima:?}/…) são notação contemporânea, \
             que a cifra não grafa"
        )
    })?;
    let d: u8 = baixo.trim().parse().map_err(|_| {
        format!(
            "compasso {texto:?}: o número de baixo tem de ser a figura de nota \
             (2, 4, 8, 16 ou 32), veio {baixo:?}"
        )
    })?;
    if !FIGURAS.contains(&d) {
        return Err(format!(
            "compasso {texto:?}: {d} não é figura de nota na notação convencional (2 = \
             semibreve, 4 = semínima, 8 = colcheia, 16 = semicolcheia). Denominadores assim \
             são o **compasso irracional** (Cowell), que a cifra não grafa. Se você quer \
             sete tempos, escreva `7/8`"
        ));
    }
    if n == 0 {
        return Err(format!(
            "compasso {texto:?}: o número de cima tem de ser de 1 a 32"
        ));
    }
    if n > 32 {
        return Err(format!(
            "compasso {texto:?}: {n} tempos por compasso não é leitura — confira o número de cima"
        ));
    }
    Ok((n, d))
}

/// A representation of a song in ChordPro format.
///
/// The model carries no serialization attributes on purpose: the persisted
/// content is the `.cho` text itself (ADR-0006), written by [`write`], and the
/// JSON files hold only identity. See `crate::bundle_store`.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Song {
    pub metadata: HashMap<String, String>,
    pub sections: Vec<Section>,
}

/// A section of a song (e.g., Verse, Chorus, Bridge).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Section {
    pub name: Option<String>,
    pub lines: Vec<Line>,
}

/// A single line of a song, containing lyrics and chords.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Line {
    pub chords: Vec<ChordPlacement>,
    pub text: String,
}

/// A articulação anotada no acorde — a notação brasileira de cifra
/// (guia de cifras avançadas, 2026-12-08).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Articulacao {
    /// `[^C]` — antecipa o acorde (push).
    Push,
    /// `[>C]` — acentua o ataque.
    Acento,
    /// `[C<>]` — deixa soar (let ring).
    LetRing,
}

/// The position and value of a chord within a line.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ChordPlacement {
    pub position: usize,
    pub chord: String,
    /// `None` quando o acorde não traz marca. Guardar a articulação é o que
    /// impede um arquivo do usuário de perder `^`, `>` e `<>` ao reabrir.
    pub articulacao: Option<Articulacao>,
}

pub struct ChordProParser;

impl ChordProParser {
    pub fn parse(input: &str) -> Result<Song, String> {
        let mut metadata = HashMap::new();
        let mut sections = Vec::new();
        let mut current_section = Section {
            name: None,
            lines: Vec::new(),
        };

        for line in input.lines() {
            let trimmed = line.trim();
            if trimmed.is_empty() {
                continue;
            }

            if trimmed.starts_with("{") && trimmed.ends_with("}") {
                let content = &trimmed[1..trimmed.len() - 1];
                if let Some((key, value)) = content.split_once(":") {
                    let chave = key.trim();
                    let valor = value.trim();
                    // O compasso é a única diretiva com **regra**: quem digita
                    // `{time: 7/5}` digitou um compasso que não existe (o número
                    // de baixo é a figura de nota). Recusar **aqui**, com a
                    // razão e com a saída, é mais honesto que gravar e o músico
                    // descobrir na hora de tocar.
                    if chave.eq_ignore_ascii_case("time") {
                        metro_valido(valor)?;
                    }
                    metadata.insert(chave.to_string(), valor.to_string());
                }
            } else if trimmed.starts_with('#') || trimmed.starts_with("[comment:") {
                continue;
            } else if trimmed.starts_with('[')
                && trimmed.ends_with(']')
                && Self::is_single_block(trimmed)
                && !Self::is_chord(trimmed)
                // `[G7M(9)]` sozinho na linha também é acorde, não nome de seção.
                && !crate::texto_colado::e_acorde(&trimmed[1..trimmed.len() - 1])
            {
                if !current_section.lines.is_empty() || current_section.name.is_some() {
                    sections.push(current_section);
                }

                current_section = Section {
                    name: Some(trimmed[1..trimmed.len() - 1].to_string()),
                    lines: Vec::new(),
                };
            } else {
                let line_data = Self::parse_line(line);
                current_section.lines.push(line_data);
            }
        }

        if !current_section.lines.is_empty() || current_section.name.is_some() {
            sections.push(current_section);
        }

        Ok(Song { metadata, sections })
    }

    /// Um **único** bloco `[Nome]` ocupando a linha inteira — é o que
    /// distingue o nome de seção de uma linha só de acordes.
    ///
    /// A versão anterior contava colchetes sem exigir um bloco só: `[Bb][C][F]`
    /// passava como "um bloco", o conteúdo `Bb][C][F` não era acorde e a linha
    /// virava **seção** — a cifra mostrava `Bb][C][F` como título e perdia os
    /// acordes (visto no E2E de 2026-12-06).
    fn is_single_block(s: &str) -> bool {
        if !(s.starts_with('[') && s.ends_with(']')) || s.len() < 2 {
            return false;
        }
        let interno = &s[1..s.len() - 1];
        !interno.contains('[') && !interno.contains(']')
    }

    fn is_chord(s: &str) -> bool {
        if s.len() > 12 {
            return false;
        }
        let content = &s[1..s.len() - 1];
        if content.is_empty() {
            return false;
        }

        // Mais tolerante que [`crate::texto_colado::e_acorde`]: fundamental
        // minúscula (`[am]`) e baixo sozinho (`[/F#]`). A tolerância para na
        // **grafia**: conferir só as letras fazia `[Ending]`, `[Fim]` e
        // `[Banda]` virarem acorde e serem transpostos.
        let e_nota = |c: char| matches!(c.to_ascii_uppercase(), 'A'..='G');
        let mut resto = if content.starts_with('/') {
            content
        } else {
            match content.strip_prefix(e_nota) {
                Some(depois) => depois,
                None => return false,
            }
        };
        while !resto.is_empty() {
            let depois = if let Some(baixo) = resto.strip_prefix('/') {
                baixo.strip_prefix(|c: char| e_nota(c) || c.is_ascii_digit())
            } else {
                ["maj", "min", "dim", "aug", "sus", "add", "m", "j"]
                    .iter()
                    .find_map(|palavra| resto.strip_prefix(palavra))
                    .or_else(|| {
                        resto.strip_prefix(|c: char| c.is_ascii_digit() || "#b♭♯+-".contains(c))
                    })
            };
            match depois {
                Some(depois) => resto = depois,
                None => return false,
            }
        }
        true
    }

    fn parse_line(input: &str) -> Line {
        let mut chords = Vec::new();
        let mut text = String::new();
        let mut current_pos = 0;
        let mut chars = input.chars().peekable();

        while let Some(c) = chars.next() {
            if c == '[' {
                let mut chord_val = String::new();
                while let Some(&next) = chars.peek() {
                    if next == ']' {
                        chars.next();
                        break;
                    }
                    chord_val.push(chars.next().unwrap());
                }
                let (limpo, articulacao) = separar_articulacao(&chord_val);
                if limpo.is_empty() {
                    continue; // `[X]` é stop, não acorde
                }
                chords.push(ChordPlacement {
                    position: current_pos,
                    chord: limpo,
                    articulacao,
                });
            } else {
                text.push(c);
                current_pos += 1;
            }
        }

        Line { chords, text }
    }
}

/// Separa a marca de **articulação** do texto do acorde: `^` (push), `>`
/// (acento) e `<>` (let ring, no fim). `[X]` é stop: sobra string vazia e o
/// chamador o descarta — stop não é acorde.
fn separar_articulacao(texto: &str) -> (String, Option<Articulacao>) {
    let mut t = texto.trim();
    let mut articulacao = None;
    for (marca, valor) in [("^", Articulacao::Push), (">", Articulacao::Acento)] {
        if let Some(resto) = t.strip_prefix(marca) {
            t = resto.trim();
            articulacao = Some(valor);
            break;
        }
    }
    if articulacao.is_none() {
        if let Some(resto) = t.strip_suffix("<>") {
            t = resto.trim();
            articulacao = Some(Articulacao::LetRing);
        }
    }
    if let Some(resto) = t.strip_prefix('X') {
        t = resto.trim();
        articulacao = None;
    }
    (t.to_owned(), articulacao)
}

/// Serializes a song back to ChordPro text.
///
/// Metadata keys are written in sorted order so the output is deterministic —
/// `metadata` is a `HashMap` and iteration order is not stable. Sections are
/// separated by a blank line. `write` followed by [`ChordProParser::parse`]
/// returns an equal model: comments and blank lines are not part of the model,
/// so they are not part of the round-trip.
#[must_use]
pub fn write(song: &Song) -> String {
    let mut out = String::new();

    let mut keys: Vec<&String> = song.metadata.keys().collect();
    keys.sort();
    for key in keys {
        if let Some(value) = song.metadata.get(key) {
            out.push('{');
            out.push_str(key);
            out.push_str(": ");
            out.push_str(value);
            out.push_str("}\n");
        }
    }

    for section in &song.sections {
        out.push('\n');
        if let Some(name) = &section.name {
            out.push('[');
            out.push_str(name);
            out.push_str("]\n");
        }
        for line in &section.lines {
            out.push_str(&write_line(line));
            out.push('\n');
        }
    }

    out
}

/// Writes one line, reinserting each chord before the character it was
/// attached to. `ChordPlacement::position` counts characters of the lyric, as
/// the parser counted them.
fn write_line(line: &Line) -> String {
    let mut out = String::new();
    let mut chords: Vec<&ChordPlacement> = line.chords.iter().collect();
    chords.sort_by_key(|placement| placement.position);

    let mut next = 0;
    for (position, character) in line.text.chars().enumerate() {
        while next < chords.len() && chords[next].position <= position {
            push_chord(&mut out, chords[next]);
            next += 1;
        }
        out.push(character);
    }
    while next < chords.len() {
        push_chord(&mut out, chords[next]);
        next += 1;
    }

    out
}

fn push_chord(out: &mut String, placement: &ChordPlacement) {
    out.push('[');
    match placement.articulacao {
        Some(Articulacao::Push) => out.push('^'),
        Some(Articulacao::Acento) => out.push('>'),
        Some(Articulacao::LetRing) | None => {}
    }
    out.push_str(&placement.chord);
    if placement.articulacao == Some(Articulacao::LetRing) {
        out.push_str("<>");
    }
    out.push(']');
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_basic_parsing() {
        let input = "{title: Test Song}\n{artist: Artist Name}\n\n[C] Hello [G] world";
        let song = ChordProParser::parse(input).unwrap();

        assert_eq!(song.metadata.get("title").unwrap(), "Test Song");
        assert_eq!(song.metadata.get("artist").unwrap(), "Artist Name");
        assert_eq!(song.sections[0].lines[0].text, " Hello  world");
        assert_eq!(song.sections[0].lines[0].chords[0].chord, "C");
        assert_eq!(song.sections[0].lines[0].chords[0].position, 0);
        assert_eq!(song.sections[0].lines[0].chords[1].chord, "G");
        assert_eq!(song.sections[0].lines[0].chords[1].position, 7);
    }

    #[test]
    fn uma_linha_so_de_acordes_nao_vira_secao() {
        // `[Bb][C][F]` é uma linha de três acordes — não o nome de uma seção.
        // O E2E de 2026-12-06 mostrou a cifra exibindo `Bb][C][F` como título.
        let song = ChordProParser::parse("{title: X}\n\n[Verse]\n[Bb][C][F]\n")
            .expect("fixture should parse");
        let secao = &song.sections[0];
        assert_eq!(secao.name.as_deref(), Some("Verse"));
        assert_eq!(secao.lines.len(), 1);
        assert_eq!(secao.lines[0].text, "");
        let acordes: Vec<&str> = secao.lines[0]
            .chords
            .iter()
            .map(|c| c.chord.as_str())
            .collect();
        assert_eq!(acordes, vec!["Bb", "C", "F"]);
    }

    #[test]
    fn acorde_unico_com_extensao_nao_vira_secao() {
        // `A5`, `Asus2` e `C6` são acordes; antes, `5`/`2`/`6` não estavam na
        // lista de caracteres e a linha virava seção (mesma classe do caso
        // `[Bb][C][F]` que o E2E de 2026-12-06 mostrou).
        for acorde in ["A5", "Asus2", "C6", "Fmaj7", "C7b5", "G7M(9)", "Bm7(11)"] {
            let input = format!("{{title: X}}\n\n[{acorde}]\n");
            let song = ChordProParser::parse(&input).expect("fixture should parse");
            assert_eq!(song.sections[0].name, None, "{acorde} virou seção");
            assert_eq!(song.sections[0].lines[0].chords[0].chord, acorde);
        }
    }

    #[test]
    fn nome_de_secao_com_um_bloco_continua_sendo_secao() {
        let song = ChordProParser::parse("{title: X}\n\n[Chorus 1]\n[C]la\n")
            .expect("fixture should parse");
        assert_eq!(song.sections[0].name.as_deref(), Some("Chorus 1"));
    }

    #[test]
    fn palavra_de_secao_com_cara_de_acorde_continua_sendo_secao() {
        // Todas as letras destas palavras cabem em um acorde; `[Ending]` virava
        // `F#nding` ao subir um tom.
        for nome in [
            "Ending", "Fim", "Bis", "Banda", "Fade", "Guia", "Bajada", "Cadencia",
        ] {
            let input = format!("{{title: X}}\n\n[{nome}]\n[C]la\n");
            let song = ChordProParser::parse(&input).expect("fixture should parse");
            assert_eq!(
                song.sections[0].name.as_deref(),
                Some(nome),
                "{nome} virou acorde"
            );
        }
    }

    #[test]
    fn as_grafias_de_acorde_sozinho_na_linha_continuam_acordes() {
        for acorde in [
            "am", "bm7", "/F#", "A/C#", "C6/9", "C7/4", "Cadd9", "Bdim7", "Gaug", "Emin", "E7♭9",
            "F♯m", "Gj7", "D/f#",
        ] {
            let input = format!("{{title: X}}\n\n[{acorde}]\n");
            let song = ChordProParser::parse(&input).expect("fixture should parse");
            assert_eq!(song.sections[0].name, None, "{acorde} virou seção");
        }
    }

    #[test]
    fn write_round_trips_through_the_parser() {
        let input = "{title: Santo}\n{key: C}\n\n[Verse]\n[C]Santo, [G]santo, [Am]santo\n[F]Deus do [C]universo\n\n[Chorus]\n[Dm]Toda a [G]terra te a[C]dora\n";
        let song = ChordProParser::parse(input).expect("fixture should parse");

        let written = write(&song);
        let reparsed = ChordProParser::parse(&written).expect("written text should parse");

        assert_eq!(reparsed, song, "round-trip must preserve the model");
    }

    #[test]
    fn o_compasso_escolhido_sobrevive_ao_round_trip() {
        // O motor sabe a barra mas não sempre o nome; quando não sabe, o músico
        // escolhe e registra `{time: ...}` na cifra. **A escolha tem de
        // sobreviver** ao parse e à escrita — senão o app pergunta de novo toda
        // vez, e a feature vira incômodo.
        let song = ChordProParser::parse("{title: T}\n{key: C}\n{time: 6/8}\n\n[C]x\n")
            .expect("fixture should parse");
        assert_eq!(song.metadata.get("time").map(String::as_str), Some("6/8"));

        let escrito = write(&song);
        let relido = ChordProParser::parse(&escrito).expect("a própria saída tem de reparsear");
        assert_eq!(
            relido.metadata.get("time").map(String::as_str),
            Some("6/8"),
            "a escolha do compasso se perdeu: {escrito:?}"
        );
    }

    #[test]
    fn metro_valido_aceita_as_figuras_de_nota() {
        // O denominador é a figura: semibreve (2), semínima (4), colcheia (8),
        // semicolcheia (16) e fusa (32). Os compostos (6/8, 9/8, 12/8) e o 7/8
        // do rock progressivo entram todos aqui.
        for (texto, esperado) in [
            ("4/4", (4, 4)),
            ("6/8", (6, 8)),
            ("3/4", (3, 4)),
            ("2/2", (2, 2)),
            ("7/8", (7, 8)),
            ("9/8", (9, 8)),
            ("12/8", (12, 8)),
            ("5/4", (5, 4)),
            ("16/16", (16, 16)),
            (" 6/8 ", (6, 8)),
        ] {
            assert_eq!(
                metro_valido(texto),
                Ok(esperado),
                "faltou aceitar {texto:?}"
            );
        }
    }

    #[test]
    fn metro_invalido_e_recusado_com_a_razao() {
        // `7/5` é do **compasso irracional** (Cowell): o número de baixo deixa de
        // ser figura de nota. A recusa tem de **dizer onde ele existe** e
        // **apontar a saída** (7/8) — negar que o compasso exista seria mentir, e
        // deixar o músico sem saída seria inútil.
        for texto in ["7/5", "4/3", "4/0"] {
            assert!(
                metro_valido(texto).is_err(),
                "{texto:?} não é notação da cifra e passou"
            );
        }
        let erro = metro_valido("7/5").expect_err("7/5 não é notação da cifra");
        assert!(
            erro.contains("não é figura de nota"),
            "o erro tem de explicar a regra, veio {erro:?}"
        );
        assert!(
            erro.contains("irracional"),
            "a recusa tem de nomear o sistema onde o compasso EXISTE, veio {erro:?}"
        );
        assert!(
            erro.contains("7/8"),
            "o erro tem de dar a saída, veio {erro:?}"
        );
        // O fracionário (numerador misto) é recusado com a mesma clareza: existe,
        // e é notação contemporânea.
        let fracionario =
            metro_valido("2½/4").expect_err("numerador fracionário não é notação da cifra");
        assert!(fracionario.contains("fracion"), "veio {fracionario:?}");
        for texto in ["4", "", "x/4", "0/4", "40/4"] {
            assert!(metro_valido(texto).is_err(), "{texto:?} passou");
        }
    }

    #[test]
    fn a_cifra_recusa_um_compasso_que_nao_existe() {
        // O músico digita; o app não pode gravar o que ele não pode tocar. A
        // recusa é **na leitura**, com a razão — não silenciosa, e não depois.
        let erro = ChordProParser::parse("{title: T}\n{time: 7/5}\n\n[C]x\n")
            .expect_err("7/5 não é compasso");
        assert!(erro.contains("figura de nota"), "veio {erro:?}");

        // E o que existe continua passando — inclusive com espaço sobrando.
        for texto in ["4/4", "6/8", "7/8", "12/8", " 6/8 "] {
            assert!(
                ChordProParser::parse(&format!("{{title: T}}\n{{time: {texto}}}\n\n[C]x\n"))
                    .is_ok(),
                "a cifra recusou {texto:?}, que é compasso"
            );
        }
    }

    #[test]
    fn write_is_deterministic_and_sorts_metadata() {
        let song = ChordProParser::parse("{title: T}\n{artist: A}\n{key: C}\n\n[C]x\n")
            .expect("fixture should parse");

        let first = write(&song);
        let second = write(&song);

        assert_eq!(first, second, "same model, same bytes");
        let artist = first.find("{artist:").expect("artist line");
        let key = first.find("{key:").expect("key line");
        let title = first.find("{title:").expect("title line");
        assert!(
            artist < key && key < title,
            "metadata must be sorted: {first:?}"
        );
    }

    #[test]
    fn write_keeps_chords_attached_to_their_character() {
        let song = ChordProParser::parse("[C]a[G]b\n").expect("fixture should parse");
        assert_eq!(write(&song), "\n[C]a[G]b\n");
    }

    #[test]
    fn write_puts_chords_past_the_end_after_the_lyric() {
        let song = Song {
            metadata: HashMap::new(),
            sections: vec![Section {
                name: None,
                lines: vec![Line {
                    chords: vec![ChordPlacement {
                        position: 99,
                        chord: "C".to_owned(),
                        articulacao: None,
                    }],
                    text: "abc".to_owned(),
                }],
            }],
        };

        assert_eq!(write(&song), "\nabc[C]\n");
    }

    #[test]
    fn articulacao_nao_quebra_a_cifra() {
        // Guia de cifras avançadas (2026-12-08): `^` push, `>` acento, `<>` let
        // ring. Sem a limpeza, `[^Em7]` não era acorde e a linha virava seção.
        let song = ChordProParser::parse("[^Em7]Quan-do\n[Am9<>]o som\n[>G]vem\n").expect("parse");
        let linhas = &song.sections[0].lines;
        assert_eq!(linhas[0].chords[0].chord, "Em7");
        assert_eq!(linhas[1].chords[0].chord, "Am9");
        assert_eq!(linhas[2].chords[0].chord, "G");
        assert_eq!(linhas[0].text, "Quan-do");
    }

    #[test]
    fn articulacao_e_guardada_e_escrita_de_volta() {
        // Antes de 2026-12-09 a marca era descartada: o arquivo do usuário
        // reabria sem `^`, `>` e `<>` — perda silenciosa no round-trip.
        let fonte = "[^Em7]Quan-do\n[Am9<>]o som\n[>G]vem\n";
        let song = ChordProParser::parse(fonte).expect("parse");
        let linhas = &song.sections[0].lines;
        assert_eq!(linhas[0].chords[0].articulacao, Some(Articulacao::Push));
        assert_eq!(linhas[1].chords[0].articulacao, Some(Articulacao::LetRing));
        assert_eq!(linhas[2].chords[0].articulacao, Some(Articulacao::Acento));
        assert_eq!(write(&song), format!("\n{fonte}"));
    }

    #[test]
    fn acorde_sem_marca_continua_sem_articulacao() {
        let song = ChordProParser::parse("[C]a\n").expect("parse");
        assert_eq!(song.sections[0].lines[0].chords[0].articulacao, None);
        assert_eq!(write(&song), "\n[C]a\n");
    }

    #[test]
    fn stop_nao_vira_acorde() {
        let song = ChordProParser::parse("silencio [X] total\n").expect("parse");
        assert!(song.sections[0].lines[0].chords.is_empty());
    }
}
