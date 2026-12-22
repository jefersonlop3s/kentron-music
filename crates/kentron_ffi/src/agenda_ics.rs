//! Exporta a agenda no **iCalendar (`.ics`)** — para o calendário do celular.
//!
//! O músico já tem a agenda no Kentron; o compromisso tem de existir também no
//! calendário do aparelho, com as músicas do culto na descrição. Um `.ics` é o
//! formato que Android, iOS e Google Calendar importam sem app nosso no meio.
//!
//! Regras do formato que importam aqui: `DTSTART;VALUE=DATE:AAAAMMDD` (evento de
//! dia inteiro, sem fuso — a agenda não tem hora), `SUMMARY` e `DESCRIPTION`
//! escapados (`\\`, `;`, `,` e quebra de linha), e um `UID` **estável** por evento
//! para o calendário não duplicar quando o arquivo for importado duas vezes.

use crate::bridge::{EventoAgenda, ExecucaoAgenda};

/// Escapa um texto para um campo do iCalendar (RFC 5545 §3.3.11).
fn escapar(texto: &str) -> String {
    let mut saida = String::with_capacity(texto.len() + 8);
    for c in texto.chars() {
        match c {
            '\\' => saida.push_str("\\\\"),
            ';' => saida.push_str("\\;"),
            ',' => saida.push_str("\\,"),
            '\n' => saida.push_str("\\n"),
            '\r' => {}
            _ => saida.push(c),
        }
    }
    saida
}

/// `AAAA-MM-DD` → `AAAAMMDD`. Data inválida é **ignorada** (o evento sai do
/// arquivo em vez de virar um compromisso no dia errado).
fn data_ics(data: &str) -> Option<String> {
    let partes: Vec<&str> = data.trim().split('-').collect();
    if partes.len() != 3 {
        return None;
    }
    let ano = partes[0];
    let mes = format!("{:0>2}", partes[1]);
    let dia = format!("{:0>2}", partes[2]);
    if ano.len() != 4 || mes.parse::<u8>().ok()? > 12 || dia.parse::<u8>().ok()? > 31 {
        return None;
    }
    Some(format!("{ano}{mes}{dia}"))
}

fn descricao(execucoes: &[ExecucaoAgenda]) -> String {
    if execucoes.is_empty() {
        return String::new();
    }
    let mut linhas = vec!["Repertório:".to_owned()];
    for (i, e) in execucoes.iter().enumerate() {
        let tom = e
            .tom
            .as_deref()
            .map(|t| format!(" ({t})"))
            .unwrap_or_default();
        linhas.push(format!("{}. {}{tom}", i + 1, e.titulo));
    }
    linhas.join("\n")
}

/// Gera o `.ics` da agenda. Evento **sem data** fica de fora: não há como pôr no
/// calendário um compromisso sem dia.
#[must_use]
pub fn gerar(eventos: &[EventoAgenda]) -> String {
    let mut saida = String::from(
        "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//Kentron Music Hub//Agenda//PT\r\nCALSCALE:GREGORIAN\r\n",
    );
    for evento in eventos {
        let Some(data) = evento.data.as_deref().and_then(data_ics) else {
            continue;
        };
        let descricao = descricao(&evento.execucoes);
        saida.push_str("BEGIN:VEVENT\r\n");
        saida.push_str(&format!("UID:{}@kentron\r\n", escapar(&evento.id)));
        saida.push_str(&format!("DTSTAMP:{data}T000000Z\r\n"));
        saida.push_str(&format!("DTSTART;VALUE=DATE:{data}\r\n"));
        saida.push_str(&format!("SUMMARY:{}\r\n", escapar(&evento.nome)));
        if !descricao.is_empty() {
            saida.push_str(&format!("DESCRIPTION:{}\r\n", escapar(&descricao)));
        }
        if let Some(tipo) = evento.tipo.as_deref().filter(|t| !t.trim().is_empty()) {
            saida.push_str(&format!("CATEGORIES:{}\r\n", escapar(tipo)));
        }
        saida.push_str("END:VEVENT\r\n");
    }
    saida.push_str("END:VCALENDAR\r\n");
    saida
}

#[cfg(test)]
mod tests {
    use super::*;

    fn evento(id: &str, nome: &str, data: Option<&str>) -> EventoAgenda {
        EventoAgenda {
            id: id.to_owned(),
            nome: nome.to_owned(),
            data: data.map(str::to_owned),
            tipo: Some("culto".to_owned()),
            execucoes: vec![ExecucaoAgenda {
                song_id: "1".to_owned(),
                titulo: "Eu Sou Livre".to_owned(),
                versao: None,
                tom: Some("G".to_owned()),
                capo: None,
                bpm: None,
                compasso: None,
                medley: None,
                nota_transicao: None,
                atribuicoes: Vec::new(),
            }],
            participantes: Vec::new(),
            core: "kentron_ffi 0.0.0".to_owned(),
        }
    }

    #[test]
    fn um_vevent_por_evento_com_data() {
        let ics = gerar(&[
            evento("a", "Culto de domingo", Some("2026-12-13")),
            evento("b", "Ensaio", Some("2026-12-16")),
        ]);
        assert_eq!(ics.matches("BEGIN:VEVENT").count(), 2, "{ics}");
        assert!(ics.contains("DTSTART;VALUE=DATE:20261213"), "{ics}");
        assert!(ics.contains("SUMMARY:Culto de domingo"), "{ics}");
        assert!(ics.contains("UID:a@kentron"), "{ics}");
        assert!(ics.ends_with("END:VCALENDAR\r\n"), "{ics}");
    }

    #[test]
    fn descricao_tem_o_repertorio_com_tom() {
        let ics = gerar(&[evento("a", "Culto", Some("2026-12-13"))]);
        assert!(ics.contains("Repertório:"), "{ics}");
        assert!(ics.contains("1. Eu Sou Livre (G)"), "{ics}");
    }

    #[test]
    fn evento_sem_data_fica_fora() {
        let ics = gerar(&[evento("a", "Sem dia", None)]);
        assert_eq!(ics.matches("BEGIN:VEVENT").count(), 0, "{ics}");
        assert!(ics.contains("END:VCALENDAR"), "{ics}");
    }

    #[test]
    fn caracteres_do_formato_sao_escapados() {
        let ics = gerar(&[evento(
            "a;b",
            "Culto, domingo; especial",
            Some("2026-12-13"),
        )]);
        assert!(
            ics.contains("SUMMARY:Culto\\, domingo\\; especial"),
            "{ics}"
        );
        assert!(ics.contains("UID:a\\;b@kentron"), "{ics}");
    }

    #[test]
    fn data_invalida_nao_vira_compromisso() {
        for ruim in ["2026-13-01", "2026-12-40", "13/12/2026", ""] {
            let ics = gerar(&[evento("a", "X", Some(ruim))]);
            assert_eq!(ics.matches("BEGIN:VEVENT").count(), 0, "{ruim}: {ics}");
        }
    }
}
