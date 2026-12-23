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

use notation_bundle::bundle::minutos_de_hora;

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

fn bissexto(ano: i32) -> bool {
    (ano % 4 == 0 && ano % 100 != 0) || ano % 400 == 0
}

fn dias_no_mes(ano: i32, mes: u32) -> u32 {
    match mes {
        1 | 3 | 5 | 7 | 8 | 10 | 12 => 31,
        4 | 6 | 9 | 11 => 30,
        2 if bissexto(ano) => 29,
        2 => 28,
        _ => 0,
    }
}

fn partes_da_data(data: &str) -> Option<(i32, u32, u32)> {
    let partes: Vec<&str> = data.trim().split('-').collect();
    if partes.len() != 3 || partes[0].len() != 4 {
        return None;
    }
    let ano: i32 = partes[0].parse().ok()?;
    let mes: u32 = partes[1].parse().ok()?;
    let dia: u32 = partes[2].parse().ok()?;
    if (1..=12).contains(&mes) && (1..=dias_no_mes(ano, mes)).contains(&dia) {
        Some((ano, mes, dia))
    } else {
        None
    }
}

/// `AAAA-MM-DD` → `AAAAMMDD`. Data inválida é **ignorada** (o evento sai do
/// arquivo em vez de virar um compromisso no dia errado).
fn data_ics(data: &str) -> Option<String> {
    let (ano, mes, dia) = partes_da_data(data)?;
    Some(format!("{ano:04}{mes:02}{dia:02}"))
}

/// `AAAA-MM-DD` → `AAAAMMDD` do dia seguinte (o fim padrão de 4 h pode
/// atravessar a meia-noite).
fn data_ics_seguinte(data: &str) -> Option<String> {
    let (ano, mut mes, mut dia) = partes_da_data(data)?;
    let mut ano = ano;
    dia += 1;
    if dia > dias_no_mes(ano, mes) {
        dia = 1;
        mes += 1;
        if mes > 12 {
            mes = 1;
            ano += 1;
        }
    }
    Some(format!("{ano:04}{mes:02}{dia:02}"))
}

fn hhmmss(minutos: u16) -> String {
    format!("{:02}{:02}00", minutos / 60, minutos % 60)
}

fn eh_evento_livre(evento: &EventoAgenda) -> bool {
    evento
        .tipo
        .as_deref()
        .is_some_and(|tipo| tipo.eq_ignore_ascii_case("evento"))
}

/// Início em minutos e fim efetivo em minutos (pode passar de 1440).
///
/// `culto`/`ensaio` (ou tipo vazio/desconhecido): fim declarado ou início + 4 h,
/// cortado no início do próximo evento com hora do mesmo dia (de qualquer
/// tipo), mesmo que o fim declarado seja maior. `evento`: início e fim livres,
/// sem corte; ainda assim corta o culto/ensaio anterior por ser o próximo.
fn horario_efetivo(evento: &EventoAgenda, eventos: &[EventoAgenda]) -> Option<(u16, Option<u16>)> {
    let inicio = minutos_de_hora(evento.hora_inicio.as_deref()?)?;
    let fim_declarado = evento
        .hora_fim
        .as_deref()
        .and_then(minutos_de_hora)
        .filter(|fim| *fim > inicio);
    if eh_evento_livre(evento) {
        return Some((inicio, fim_declarado));
    }
    let base = fim_declarado.unwrap_or(inicio + 240);
    let proximo = eventos
        .iter()
        .filter(|outro| outro.id != evento.id && outro.data == evento.data)
        .filter_map(|outro| minutos_de_hora(outro.hora_inicio.as_deref()?))
        .filter(|inicio_outro| *inicio_outro > inicio)
        .min();
    let fim = match proximo {
        Some(proximo) if proximo < base => proximo,
        _ => base,
    };
    Some((inicio, Some(fim)))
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
/// calendário um compromisso sem dia. Com hora (ADR-0066), emite `DATE-TIME`
/// local (floating) e `DTEND` com o fim efetivo (4 h/corte automático); sem
/// hora continua `VALUE=DATE`.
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
        match horario_efetivo(evento, eventos) {
            None => {
                saida.push_str(&format!("DTSTART;VALUE=DATE:{data}\r\n"));
            }
            Some((inicio, fim)) => {
                saida.push_str(&format!("DTSTART:{data}T{}\r\n", hhmmss(inicio)));
                if let Some(fim) = fim {
                    let (end_data, fim_min) = if fim >= 1440 {
                        let Some(seguinte) = evento
                            .data
                            .as_deref()
                            .and_then(data_ics_seguinte)
                            .filter(|_| fim < 2880)
                        else {
                            continue;
                        };
                        (seguinte, fim - 1440)
                    } else {
                        (data.clone(), fim)
                    };
                    saida.push_str(&format!("DTEND:{end_data}T{}\r\n", hhmmss(fim_min)));
                }
            }
        }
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
            hora_inicio: None,
            hora_fim: None,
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

    fn evento_com_hora(
        id: &str,
        nome: &str,
        data: Option<&str>,
        tipo: Option<&str>,
        inicio: Option<&str>,
        fim: Option<&str>,
    ) -> EventoAgenda {
        let mut e = evento(id, nome, data);
        e.tipo = tipo.map(str::to_owned);
        e.hora_inicio = inicio.map(str::to_owned);
        e.hora_fim = fim.map(str::to_owned);
        e
    }

    #[test]
    fn evento_com_hora_emite_datetime_e_fim_padrao_de_quatro_horas() {
        let ics = gerar(&[evento_com_hora(
            "a",
            "Culto da noite",
            Some("2026-12-27"),
            Some("culto"),
            Some("17:00"),
            None,
        )]);
        assert!(ics.contains("DTSTART:20261227T170000"), "{ics}");
        assert!(ics.contains("DTEND:20261227T210000"), "{ics}");
        assert!(!ics.contains("DTSTART;VALUE=DATE"), "{ics}");
    }

    #[test]
    fn ensaio_encerra_no_inicio_do_culto_do_mesmo_dia() {
        let ics = gerar(&[
            evento_com_hora(
                "ensaio",
                "Ensaio",
                Some("2026-12-27"),
                Some("ensaio"),
                Some("17:00"),
                None,
            ),
            evento_com_hora(
                "culto",
                "Culto",
                Some("2026-12-27"),
                Some("culto"),
                Some("18:00"),
                None,
            ),
        ]);
        assert!(ics.contains("DTSTART:20261227T170000"), "{ics}");
        assert!(ics.contains("DTEND:20261227T180000"), "{ics}");
        assert!(ics.contains("DTSTART:20261227T180000"), "{ics}");
        assert!(ics.contains("DTEND:20261227T220000"), "{ics}");
    }

    #[test]
    fn fim_declarado_maior_e_cortado_pelo_proximo() {
        let ics = gerar(&[
            evento_com_hora(
                "ensaio",
                "Ensaio",
                Some("2026-12-27"),
                Some("ensaio"),
                Some("17:00"),
                Some("19:00"),
            ),
            evento_com_hora(
                "culto",
                "Culto",
                Some("2026-12-27"),
                Some("culto"),
                Some("18:00"),
                None,
            ),
        ]);
        assert!(ics.contains("DTSTART:20261227T170000"), "{ics}");
        assert!(ics.contains("DTEND:20261227T180000"), "{ics}");
    }

    #[test]
    fn evento_livre_nao_e_cortado_mas_corta_o_anterior() {
        let ics = gerar(&[
            evento_com_hora(
                "ensaio",
                "Ensaio",
                Some("2026-12-27"),
                Some("ensaio"),
                Some("17:00"),
                None,
            ),
            evento_com_hora(
                "evento",
                "Evento",
                Some("2026-12-27"),
                Some("evento"),
                Some("18:00"),
                Some("19:30"),
            ),
        ]);
        assert!(ics.contains("DTEND:20261227T180000"), "{ics}");
        assert!(ics.contains("DTSTART:20261227T180000"), "{ics}");
        assert!(ics.contains("DTEND:20261227T193000"), "{ics}");

        // Evento sem fim: só início, sem corte nem 4 h inventadas.
        let livre = gerar(&[evento_com_hora(
            "evento",
            "Evento",
            Some("2026-12-27"),
            Some("evento"),
            Some("18:00"),
            None,
        )]);
        assert!(livre.contains("DTSTART:20261227T180000"), "{livre}");
        assert!(!livre.contains("DTEND:"), "{livre}");
    }

    #[test]
    fn sem_hora_nao_corta_e_continua_dia_inteiro() {
        let ics = gerar(&[
            evento_com_hora(
                "a",
                "Culto da noite",
                Some("2026-12-27"),
                Some("culto"),
                Some("17:00"),
                None,
            ),
            evento_com_hora(
                "b",
                "Outro dia inteiro",
                Some("2026-12-27"),
                Some("culto"),
                None,
                None,
            ),
        ]);
        assert!(ics.contains("DTSTART:20261227T170000"), "{ics}");
        assert!(ics.contains("DTEND:20261227T210000"), "{ics}");
        assert!(ics.contains("DTSTART;VALUE=DATE:20261227"), "{ics}");
    }

    #[test]
    fn outro_dia_nao_corta_e_fim_padrao_pode_virar_a_meia_noite() {
        let ics = gerar(&[
            evento_com_hora(
                "a",
                "Culto",
                Some("2026-12-27"),
                Some("culto"),
                Some("22:00"),
                None,
            ),
            evento_com_hora(
                "b",
                "Culto de segunda",
                Some("2026-12-28"),
                Some("culto"),
                Some("01:00"),
                None,
            ),
        ]);
        assert!(ics.contains("DTSTART:20261227T220000"), "{ics}");
        assert!(ics.contains("DTEND:20261228T020000"), "{ics}");
        assert!(ics.contains("DTSTART:20261228T010000"), "{ics}");
        assert!(ics.contains("DTEND:20261228T050000"), "{ics}");
    }
}
