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

use std::collections::BTreeMap;

use notation_bundle::bundle::minutos_de_hora;
use serde::{Deserialize, Serialize};

/// Marcador de agenda Kentron (ADR-0068): outros calendários ignoram `X-`.
pub const MARCADOR: &str = "X-KENTRON-AGENDA:1";
/// Versão do esquema dos metadados Kentron no `.ics`.
pub const MARCADOR_ESQUEMA: &str = "X-KENTRON-SCHEMA:1";
const INICIO_META: &str = "--- KENTRON METADADOS v1 ---";
const FIM_META: &str = "--- FIM KENTRON ---";

/// Identificação de uma música/cifra no bloco de metadados (sha256 do que já
/// existe; nunca o conteúdo da cifra/áudio).
#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct MusicaNoFootprint {
    pub id: String,
    pub titulo: String,
    #[serde(default)]
    pub cifra_sha256: Option<String>,
    #[serde(default)]
    pub audio_sha256: Option<String>,
    #[serde(default)]
    pub tom: Option<String>,
}

/// Contato/integrante compartilhado explicitamente (opt-in).
#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct ContatoNoFootprint {
    pub nome: String,
    #[serde(default)]
    pub telefones: Vec<String>,
    #[serde(default)]
    pub emails: Vec<String>,
}

/// Metadados Kentron na descrição de um evento.
#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct MetaDoEvento {
    #[serde(default)]
    pub musicas: Vec<MusicaNoFootprint>,
    #[serde(default)]
    pub contatos: Vec<ContatoNoFootprint>,
}

/// Evento lido de um `.ics` Kentron.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct EventoImportado {
    pub id: String,
    pub nome: String,
    pub data: Option<String>,
    pub tipo: Option<String>,
    pub hora_inicio: Option<String>,
    pub hora_fim: Option<String>,
    pub links: Vec<String>,
    pub meta: MetaDoEvento,
}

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

pub(crate) fn partes_da_data(data: &str) -> Option<(i32, u32, u32)> {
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

fn descricao(execucoes: &[ExecucaoAgenda], meta: Option<&MetaDoEvento>) -> String {
    let mut linhas = Vec::new();
    if !execucoes.is_empty() {
        linhas.push("Repertório:".to_owned());
        for (i, e) in execucoes.iter().enumerate() {
            let tom = e
                .tom
                .as_deref()
                .map(|t| format!(" ({t})"))
                .unwrap_or_default();
            linhas.push(format!("{}. {}{tom}", i + 1, e.titulo));
        }
    }
    linhas.push("Kentron Music Hub".to_owned());
    let meta = meta.cloned().unwrap_or_default();
    let json = serde_json::to_string(&meta).unwrap_or_else(|_| "{}".to_owned());
    linhas.push(INICIO_META.to_owned());
    linhas.push(json);
    linhas.push(FIM_META.to_owned());
    linhas.join("\n")
}

fn links_do_evento(evento: &EventoAgenda) -> Vec<String> {
    evento
        .links_reuniao
        .as_deref()
        .unwrap_or("")
        .lines()
        .map(str::trim)
        .filter(|linha| !linha.is_empty())
        .map(str::to_owned)
        .collect()
}

/// Gera o `.ics` sem metadados de footprint/contatos (chamada de compatibilidade;
/// a ponte usa [`gerar_com_meta`]).
#[must_use]
pub fn gerar(eventos: &[EventoAgenda]) -> String {
    gerar_com_meta(eventos, &BTreeMap::new())
}

/// Gera o `.ics` da agenda com o marcador Kentron, marca visível, links e o
/// bloco de metadados (footprint das músicas e contatos opt-in).
#[must_use]
pub fn gerar_com_meta(eventos: &[EventoAgenda], metas: &BTreeMap<String, MetaDoEvento>) -> String {
    let mut saida = String::from(
        "BEGIN:VCALENDAR\r\nVERSION:2.0\r\nPRODID:-//Kentron Music Hub//Agenda//PT\r\nCALSCALE:GREGORIAN\r\n",
    );
    saida.push_str(&format!("{MARCADOR}\r\n{MARCADOR_ESQUEMA}\r\n"));
    for evento in eventos {
        let Some(data) = evento.data.as_deref().and_then(data_ics) else {
            continue;
        };
        let meta = metas.get(&evento.id);
        let descricao = descricao(&evento.execucoes, meta);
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
        saida.push_str(&format!("DESCRIPTION:{}\r\n", escapar(&descricao)));
        if let Some(tipo) = evento.tipo.as_deref().filter(|t| !t.trim().is_empty()) {
            saida.push_str(&format!("CATEGORIES:{}\r\n", escapar(tipo)));
        }
        let links = links_do_evento(evento);
        if let Some(primeiro) = links.first() {
            saida.push_str(&format!("URL:{}\r\n", escapar(primeiro)));
        }
        for link in &links {
            saida.push_str(&format!(
                "CONFERENCE;VALUE=URI;FEATURE=VIDEO:{}\r\n",
                escapar(link)
            ));
        }
        saida.push_str("END:VEVENT\r\n");
    }
    saida.push_str("END:VCALENDAR\r\n");
    saida
}

fn desescapar(texto: &str) -> String {
    let mut saida = String::with_capacity(texto.len());
    let mut chars = texto.chars();
    while let Some(c) = chars.next() {
        if c != '\\' {
            saida.push(c);
            continue;
        }
        match chars.next() {
            Some('n') | Some('N') => saida.push('\n'),
            Some(',') => saida.push(','),
            Some(';') => saida.push(';'),
            Some('\\') => saida.push('\\'),
            Some(outro) => {
                saida.push('\\');
                saida.push(outro);
            }
            None => saida.push('\\'),
        }
    }
    saida
}

fn desdobrar_linhas(texto: &str) -> Vec<String> {
    let mut linhas: Vec<String> = Vec::new();
    for bruta in texto.lines() {
        let linha = bruta.trim_end_matches('\r');
        if let Some(resto) = linha.strip_prefix(' ').or_else(|| linha.strip_prefix('\t')) {
            if let Some(ultima) = linhas.last_mut() {
                ultima.push_str(resto);
                continue;
            }
        }
        linhas.push(linha.to_owned());
    }
    linhas
}

fn data_de_ics(valor: &str) -> Option<String> {
    if valor.len() < 8 {
        return None;
    }
    let bytes = valor.as_bytes();
    if !bytes[..8].iter().all(u8::is_ascii_digit) {
        return None;
    }
    Some(format!(
        "{}-{}-{}",
        &valor[0..4],
        &valor[4..6],
        &valor[6..8]
    ))
}

fn hora_de_ics(valor: &str) -> Option<String> {
    if valor.len() < 15 {
        return None;
    }
    let bytes = valor.as_bytes();
    if bytes[8] != b'T' || !bytes[9..13].iter().all(u8::is_ascii_digit) {
        return None;
    }
    Some(format!("{}:{}", &valor[9..11], &valor[11..13]))
}

/// Lê um `.ics` Kentron. Exige marcador próprio e bloco de metadados; recusa
/// `.ics` de terceiros, metadados malformados, data/hora inválida e UID vazio.
///
/// # Errors
///
/// Texto sem marcador/versão suportada, sem VEVENT, metadado ausente/inválido
/// ou evento com data/hora/UUID inválido.
pub fn ler(texto: &str) -> Result<(Vec<EventoImportado>, Vec<ContatoNoFootprint>), String> {
    if texto.len() > 8 * 1024 * 1024 {
        return Err("arquivo .ics grande demais (limite 8 MiB)".to_owned());
    }
    let linhas = desdobrar_linhas(texto);
    if !linhas.iter().any(|l| l.trim() == MARCADOR) {
        return Err("não é uma agenda Kentron: marcador X-KENTRON-AGENDA:1 ausente".to_owned());
    }
    if !linhas.iter().any(|l| l.trim() == MARCADOR_ESQUEMA) {
        return Err("versão de agenda Kentron não suportada".to_owned());
    }
    let mut eventos = Vec::new();
    let mut contatos = Vec::new();
    let mut dentro = false;
    let mut bloco: Vec<&str> = Vec::new();
    for linha in &linhas {
        let limpa = linha.trim();
        if limpa == "BEGIN:VEVENT" {
            dentro = true;
            bloco.clear();
            continue;
        }
        if limpa == "END:VEVENT" {
            if !dentro {
                return Err("VEVENT sem BEGIN".to_owned());
            }
            dentro = false;
            let evento = evento_de_bloco(&bloco)?;
            contatos.extend(evento.meta.contatos.clone());
            eventos.push(evento);
            continue;
        }
        if dentro {
            bloco.push(limpa);
        }
    }
    if dentro {
        return Err("VEVENT sem END".to_owned());
    }
    if eventos.is_empty() {
        return Err("agenda Kentron sem eventos".to_owned());
    }
    Ok((eventos, contatos))
}

fn evento_de_bloco(linhas: &[&str]) -> Result<EventoImportado, String> {
    let mut id = String::new();
    let mut nome = String::new();
    let mut data: Option<String> = None;
    let mut tipo: Option<String> = None;
    let mut hora_inicio: Option<String> = None;
    let mut hora_fim: Option<String> = None;
    let mut links: Vec<String> = Vec::new();
    let mut meta: Option<MetaDoEvento> = None;
    for linha in linhas {
        let Some(corte) = linha.find(':') else {
            continue;
        };
        let (cabecalho, valor) = linha.split_at(corte);
        let valor = &valor[1..];
        let chave = cabecalho
            .split(';')
            .next()
            .unwrap_or("")
            .to_ascii_uppercase();
        let params = cabecalho.to_ascii_uppercase();
        match chave.as_str() {
            "UID" => {
                let uid = desescapar(valor);
                id = uid
                    .strip_suffix("@kentron")
                    .unwrap_or(&uid)
                    .trim()
                    .to_owned();
            }
            "SUMMARY" => nome = desescapar(valor).trim().to_owned(),
            "CATEGORIES" => {
                let t = desescapar(valor).trim().to_owned();
                if !t.is_empty() {
                    tipo = Some(t);
                }
            }
            "DTSTART" => {
                if params.contains("VALUE=DATE") && !params.contains("VALUE=DATE-TIME") {
                    data = data_de_ics(valor);
                } else {
                    data = data_de_ics(valor);
                    hora_inicio = hora_de_ics(valor);
                }
            }
            "DTEND" => {
                if !(params.contains("VALUE=DATE") && !params.contains("VALUE=DATE-TIME")) {
                    hora_fim = hora_de_ics(valor);
                }
            }
            "URL" | "CONFERENCE" => {
                let link = desescapar(valor).trim().to_owned();
                if (link.starts_with("https://") || link.starts_with("http://"))
                    && !links.contains(&link)
                {
                    links.push(link);
                }
            }
            "DESCRIPTION" => {
                let texto = desescapar(valor);
                let Some(ini) = texto.find(INICIO_META) else {
                    return Err("DESCRIPTION sem bloco de metadados Kentron".to_owned());
                };
                let resto = &texto[ini + INICIO_META.len()..];
                let Some(fim) = resto.find(FIM_META) else {
                    return Err("bloco de metadados Kentron sem fechamento".to_owned());
                };
                let json = resto[..fim].trim();
                let lido: MetaDoEvento = serde_json::from_str(json)
                    .map_err(|erro| format!("metadados Kentron inválidos: {erro}"))?;
                meta = Some(lido);
            }
            _ => {}
        }
    }
    if id.is_empty() || nome.is_empty() {
        return Err("evento Kentron sem id ou nome".to_owned());
    }
    if let Some(d) = &data {
        data_ics(d).ok_or_else(|| format!("data inválida no evento {id}: {d}"))?;
    }
    if hora_inicio.is_some() && data.is_none() {
        return Err(format!("evento {id} tem hora sem data"));
    }
    if let Some(meta) = meta {
        Ok(EventoImportado {
            id,
            nome,
            data,
            tipo,
            hora_inicio,
            hora_fim,
            links,
            meta,
        })
    } else {
        Err(format!("evento {id} sem metadados Kentron"))
    }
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
            links_reuniao: None,
            ancora: None,
            substitutos: None,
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

    #[test]
    fn ics_tem_marcador_marca_e_volta_com_metadados() {
        let mut metas = BTreeMap::new();
        metas.insert(
            "a".to_owned(),
            MetaDoEvento {
                musicas: vec![MusicaNoFootprint {
                    id: "santo".to_owned(),
                    titulo: "Santo".to_owned(),
                    cifra_sha256: Some("abc".to_owned()),
                    audio_sha256: None,
                    tom: Some("G".to_owned()),
                }],
                contatos: vec![ContatoNoFootprint {
                    nome: "Jeferson".to_owned(),
                    telefones: vec!["1199".to_owned()],
                    emails: vec!["j@exemplo.test".to_owned()],
                }],
            },
        );
        let mut e = evento_com_hora(
            "a",
            "Culto",
            Some("2026-12-27"),
            Some("culto"),
            Some("17:00"),
            None,
        );
        e.links_reuniao = Some("https://meet.google.com/abc\nhttps://zoom.us/j/1".to_owned());
        let ics = gerar_com_meta(&[e], &metas);
        assert!(ics.contains("X-KENTRON-AGENDA:1"), "{ics}");
        assert!(ics.contains("X-KENTRON-SCHEMA:1"), "{ics}");
        assert!(ics.contains("Kentron Music Hub"), "{ics}");
        assert!(ics.contains("URL:https://meet.google.com/abc"), "{ics}");
        assert!(
            ics.contains("CONFERENCE;VALUE=URI;FEATURE=VIDEO:https://zoom.us/j/1"),
            "{ics}"
        );
        let (eventos, contatos) = ler(&ics).expect("ler de volta");
        assert_eq!(eventos.len(), 1);
        assert_eq!(eventos[0].id, "a");
        assert_eq!(eventos[0].data.as_deref(), Some("2026-12-27"));
        assert_eq!(eventos[0].hora_inicio.as_deref(), Some("17:00"));
        assert_eq!(eventos[0].hora_fim.as_deref(), Some("21:00"));
        assert_eq!(eventos[0].links.len(), 2);
        assert_eq!(
            eventos[0].meta.musicas[0].cifra_sha256.as_deref(),
            Some("abc")
        );
        assert_eq!(contatos.len(), 1);
        assert_eq!(contatos[0].emails, vec!["j@exemplo.test"]);
    }

    #[test]
    fn ics_sem_marcador_ou_corrompido_e_recusado() {
        let comum = "BEGIN:VCALENDAR\r\nBEGIN:VEVENT\r\nUID:x\r\nSUMMARY:X\r\nEND:VEVENT\r\nEND:VCALENDAR\r\n";
        let erro = ler(comum).expect_err("ics de terceiro");
        assert!(erro.contains("marcador"), "{erro}");
        let mut ics = gerar(&[evento("a", "Culto", Some("2026-12-27"))]);
        ics = ics.replace("--- FIM KENTRON ---", "--- QUEBRADO ---");
        assert!(ler(&ics).is_err());
    }
}
