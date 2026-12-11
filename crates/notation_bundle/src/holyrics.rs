//! Exportação no **JSON do Holyrics** — o formato que o consumidor importa.
//!
//! Medido em 2026-12-10: o Holyrics 2.30.0 **não importa** OpenLyrics 0.9 nem a
//! variante OpenLP por arrasto, e o caminho real é **Música → Importar → Outros**,
//! aceitando `.json`, `.txt` e `.mufl`. O `.mufl` é **serialização Java** (não se
//! gera de forma sã); o `.txt` perde seções; o `.json` é o modelo `Music` dele.
//!
//! O esquema foi copiado de um **arquivo exportado pelo próprio Holyrics** (o
//! melhor contrato que existe): `title`, `artist`, `author`, `note`, `copyright`,
//! `language`, `key`, `bpm`, `time_sig`, `midi`, `order`, `arrangements`,
//! `lyrics{full_text, paragraphs[{number, description, text, …}]}`, `streaming`
//! e `extras`.
//!
//! **O modelo não tem campo de acorde**: o Holyrics projeta **letra**. A cifra
//! executável continua no Kentron — aqui vão a letra e a ordem das seções.

use crate::chordpro::Song;

/// Escapa uma string para dentro de um literal JSON.
fn escapar(texto: &str) -> String {
    let mut saida = String::with_capacity(texto.len() + 8);
    for c in texto.chars() {
        match c {
            '"' => saida.push_str("\\\""),
            '\\' => saida.push_str("\\\\"),
            '\n' => saida.push_str("\\n"),
            '\r' => saida.push_str("\\r"),
            '\t' => saida.push_str("\\t"),
            _ => saida.push(c),
        }
    }
    saida
}

/// Extrai o texto de um parágrafo (linhas da seção, sem acordes).
fn texto_da_secao(secao: &crate::chordpro::Section) -> String {
    secao
        .lines
        .iter()
        .map(|l| l.text.trim_end().to_owned())
        .collect::<Vec<_>>()
        .join("\n")
}

/// Exporta o [`Song`] no JSON `Music` do Holyrics.
///
/// `id` é derivado do título (estável entre exportações da mesma obra): o
/// Holyrics usa um número, e um id aleatório duplicaria a música a cada import.
#[must_use]
pub fn export_json(song: &Song) -> String {
    let meta = |chave: &str| song.metadata.get(chave).cloned().unwrap_or_default();
    let titulo = meta("title");
    let artista = meta("artist");
    let id: u64 = titulo.bytes().fold(1_600_000_000_000u64, |acc, b| {
        acc.wrapping_mul(31).wrapping_add(u64::from(b))
    }) % 1_000_000_000_000;

    let mut paragrafos = Vec::new();
    for (i, secao) in song.sections.iter().enumerate() {
        let texto = texto_da_secao(secao);
        if texto.trim().is_empty() {
            continue;
        }
        paragrafos.push(format!(
            "      {{\n        \"number\": {},\n        \"description\": \"{}\",\n        \"text\": \"{}\",\n        \"text_with_comment\": null,\n        \"translations\": null\n      }}",
            i + 1,
            escapar(secao.name.as_deref().unwrap_or("")),
            escapar(&texto)
        ));
    }
    let completo = song
        .sections
        .iter()
        .map(texto_da_secao)
        .filter(|t| !t.trim().is_empty())
        .collect::<Vec<_>>()
        .join("\n\n");

    format!(
        "{{\n  \"id\": {id},\n  \"title\": \" {}\",\n  \"artist\": \"{}\",\n  \"author\": \"{}\",\n  \"note\": \"\",\n  \"copyright\": \"\",\n  \"language\": \"pt\",\n  \"key\": \"{}\",\n  \"bpm\": 0.0,\n  \"time_sig\": \"{}\",\n  \"midi\": null,\n  \"order\": \"\",\n  \"arrangements\": [],\n  \"lyrics\": {{\n    \"full_text\": \"{}\",\n    \"full_text_with_comment\": null,\n    \"paragraphs\": [\n{}\n    ]\n  }},\n  \"streaming\": {{\"audio\": {{\"spotify\": \"\", \"youtube\": \"\", \"deezer\": \"\", \"apple_music\": \"\", \"amazon_music\": \"\"}}, \"backing_track\": {{\"spotify\": \"\", \"youtube\": \"\", \"deezer\": \"\", \"apple_music\": \"\", \"amazon_music\": \"\"}}}},\n  \"extras\": {{\"extra\": \"\"}}\n}}\n",
        escapar(&titulo),
        escapar(&artista),
        escapar(&artista),
        escapar(&meta("key")),
        escapar(&meta("time")),
        escapar(&completo),
        paragrafos.join(",\n")
    )
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::chordpro::ChordProParser;

    fn amostra() -> Song {
        let input = "{title: Santo é o Senhor}\n{key: G}\n{artist: Kentron}\n{time: 4/4}\n\n[Verse]\n[G]Santo, [D]santo, [Em]santo é o Se[C]nhor\n[G]Toda a [D]terra o [C]louva\n\n[Chorus]\n[G]Cantai [D]todos, [Em]celebrai [C]com alegria\n";
        ChordProParser::parse(input).expect("parse")
    }

    #[test]
    fn usa_o_esquema_do_holyrics() {
        let json = export_json(&amostra());
        // Chaves do modelo `Music`, copiadas do export dele.
        for chave in [
            "\"id\":",
            "\"title\":",
            "\"artist\":",
            "\"key\": \"G\"",
            "\"time_sig\": \"4/4\"",
            "\"lyrics\":",
            "\"full_text\":",
            "\"paragraphs\":",
            "\"streaming\":",
            "\"extras\":",
        ] {
            assert!(json.contains(chave), "faltou {chave}:\n{json}");
        }
        assert!(json.contains("\"title\": \" Santo é o Senhor\""), "{json}");
        assert!(json.contains("\"artist\": \"Kentron\""), "{json}");
    }

    #[test]
    fn um_paragrafo_por_secao_e_sem_acorde() {
        let json = export_json(&amostra());
        assert_eq!(json.matches("\"number\":").count(), 2, "{json}");
        assert!(json.contains("\"description\": \"Verse\""), "{json}");
        assert!(json.contains("\"description\": \"Chorus\""), "{json}");
        // O modelo dele é de LETRA: acorde não entra no texto.
        assert!(!json.contains("[G]"), "{json}");
        assert!(json.contains("Santo, santo, santo é o Senhor"), "{json}");
    }

    #[test]
    fn aspas_e_quebras_sao_escapadas() {
        let song = ChordProParser::parse("{title: A \"obra\"}\n\n[Verse]\nLinha 1\nLinha 2\n")
            .expect("parse");
        let json = export_json(&song);
        assert!(json.contains("A \\\"obra\\\""), "{json}");
        assert!(json.contains("Linha 1\\nLinha 2"), "{json}");
    }

    #[test]
    fn id_e_estavel_para_a_mesma_obra() {
        assert_eq!(
            export_json(&amostra()).lines().nth(1),
            export_json(&amostra()).lines().nth(1)
        );
    }
}
