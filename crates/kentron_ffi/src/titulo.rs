//! Normalização de título de obra (E-007 A2).
//!
//! `(Ao Vivo)`, `(Live)` e `- Part. X` são **sufixo de versão, não de obra**: sem
//! tirá-los, a mesma obra aparece duas vezes e a ficha casa só com uma (no
//! export do dono, 299 títulos eram 295 obras). Este módulo é **só texto**: não
//! toca em disco, e o título que o músico vê continua o original — a forma
//! normalizada serve para **comparar**.
//!
//! A mesma regra existe em Dart (`titulo_da_obra.dart`) para o planejador da
//! planilha, que é síncrono e hermético; as duas leem a mesma tabela de casos
//! nos testes.

/// Tira acento das letras do português/espanhol e põe em minúscula.
fn dobrar(c: char) -> char {
    match c {
        'á' | 'à' | 'â' | 'ã' | 'ä' | 'Á' | 'À' | 'Â' | 'Ã' | 'Ä' => 'a',
        'é' | 'è' | 'ê' | 'ë' | 'É' | 'È' | 'Ê' | 'Ë' => 'e',
        'í' | 'ì' | 'î' | 'ï' | 'Í' | 'Ì' | 'Î' | 'Ï' => 'i',
        'ó' | 'ò' | 'ô' | 'õ' | 'ö' | 'Ó' | 'Ò' | 'Ô' | 'Õ' | 'Ö' => 'o',
        'ú' | 'ù' | 'û' | 'ü' | 'Ú' | 'Ù' | 'Û' | 'Ü' => 'u',
        'ç' | 'Ç' => 'c',
        'ñ' | 'Ñ' => 'n',
        _ => c.to_lowercase().next().unwrap_or(c),
    }
}

fn dobrado(texto: &str) -> String {
    texto.chars().map(dobrar).collect()
}

/// O conteúdo de um grupo entre parênteses/colchetes é marca de versão?
fn marca_de_versao(conteudo: &str) -> bool {
    let c = dobrado(conteudo.trim());
    let comeca = |prefixo: &str| {
        c.strip_prefix(prefixo)
            .is_some_and(|resto| resto.is_empty() || !resto.starts_with(char::is_alphabetic))
    };
    comeca("ao vivo")
        || comeca("live")
        || comeca("part")
        || c.starts_with("participacao")
        || c.starts_with("part.")
}

/// Tira, do fim do título, os grupos `(...)`/`[...]` e os trechos ` - Marca` que
/// são marca de versão, repetidamente. Nunca devolve vazio: um título que é só a
/// marca (a música "Ao Vivo") fica como está.
#[must_use]
pub fn titulo_sem_versao(titulo: &str) -> String {
    let original = titulo.trim();
    let mut atual = original.to_owned();
    loop {
        let aparado = atual.trim_end().to_owned();
        let mut mudou = false;
        // Grupo final entre (), [] ou {}.
        for (abre, fecha) in [('(', ')'), ('[', ']')] {
            if aparado.ends_with(fecha) {
                if let Some(pos) = aparado.rfind(abre) {
                    let dentro = &aparado[pos + abre.len_utf8()..aparado.len() - fecha.len_utf8()];
                    if marca_de_versao(dentro) {
                        atual = aparado[..pos].trim_end().to_owned();
                        mudou = true;
                        break;
                    }
                }
            }
        }
        if !mudou {
            // Sufixo " - Marca ..." (hífen, meia-risca ou travessão).
            for separador in [" - ", " – ", " — "] {
                if let Some(pos) = aparado.rfind(separador) {
                    let depois = &aparado[pos + separador.len()..];
                    if marca_de_versao(depois) {
                        atual = aparado[..pos].trim_end().to_owned();
                        mudou = true;
                        break;
                    }
                }
            }
        }
        if !mudou || atual.trim().is_empty() {
            break;
        }
    }
    let atual = atual.trim().to_owned();
    if atual.is_empty() {
        original.to_owned()
    } else {
        atual
    }
}

/// A chave de comparação de uma obra: sem marca de versão, sem acento, em
/// minúscula, só letras e números separados por um espaço.
#[must_use]
pub fn chave_de_titulo(titulo: &str) -> String {
    let sem = titulo_sem_versao(titulo);
    let mut chave = String::with_capacity(sem.len());
    let mut separador_pendente = false;
    for c in sem.chars().map(dobrar) {
        if c.is_alphanumeric() {
            if separador_pendente && !chave.is_empty() {
                chave.push(' ');
            }
            separador_pendente = false;
            chave.push(c);
        } else {
            separador_pendente = true;
        }
    }
    chave
}

/// Tira do **nome de arquivo** o que o `yt-dlp` e os baixadores acrescentam: o
/// id do vídeo entre colchetes (`[3GtFSFcQ4FU]`, 11 caracteres) e o sufixo de
/// bitrate `- (130k)`.
#[must_use]
pub fn titulo_do_arquivo(nome_sem_extensao: &str) -> String {
    let mut nome = nome_sem_extensao.trim().to_owned();
    loop {
        let antes = nome.clone();
        if nome.ends_with(']') {
            if let Some(pos) = nome.rfind('[') {
                let id = &nome[pos + 1..nome.len() - 1];
                if id.len() == 11
                    && id
                        .chars()
                        .all(|c| c.is_ascii_alphanumeric() || c == '-' || c == '_')
                {
                    nome.truncate(pos);
                }
            }
        }
        if nome.trim_end().ends_with(')') {
            let aparado = nome.trim_end().to_owned();
            if let Some(pos) = aparado.rfind('(') {
                let dentro = &aparado[pos + 1..aparado.len() - 1];
                if dentro.ends_with('k') || dentro.ends_with("kbps") {
                    nome = aparado[..pos].trim_end_matches([' ', '-', '_']).to_owned();
                }
            }
        }
        nome = nome.trim_end().to_owned();
        if nome == antes {
            break;
        }
    }
    nome.trim().to_owned()
}

/// Os casos que as duas implementações (Rust e Dart) têm de acertar: título,
/// título sem versão, chave.
#[cfg(test)]
pub(crate) const CASOS: &[(&str, &str, &str)] = &[
    ("Santo (Ao Vivo)", "Santo", "santo"),
    ("Santo (ao vivo)", "Santo", "santo"),
    ("Santo (Live)", "Santo", "santo"),
    ("Santo [Ao Vivo]", "Santo", "santo"),
    ("Santo - Ao Vivo", "Santo", "santo"),
    ("Santo – Live", "Santo", "santo"),
    ("Santo (Ao Vivo em Brasília)", "Santo", "santo"),
    ("Santo (Live at Hillsong)", "Santo", "santo"),
    ("Santo - Part. Ana Paula", "Santo", "santo"),
    ("Santo (Part. Ana Paula)", "Santo", "santo"),
    ("Santo (Participação Especial)", "Santo", "santo"),
    ("Santo - Part. Ana (Ao Vivo)", "Santo", "santo"),
    ("Santo (Ao Vivo) - Part. Ana", "Santo", "santo"),
    ("Ressuscita-me", "Ressuscita-me", "ressuscita me"),
    ("Aleluia (Hosana)", "Aleluia (Hosana)", "aleluia hosana"),
    (
        "Partitura de Amor",
        "Partitura de Amor",
        "partitura de amor",
    ),
    ("Alive", "Alive", "alive"),
    ("Ao Vivo", "Ao Vivo", "ao vivo"),
    ("Live", "Live", "live"),
    ("Coração (Ao Vivo)", "Coração", "coracao"),
    (
        "  Só  Tu   És Santo  ",
        "Só  Tu   És Santo",
        "so tu es santo",
    ),
    ("Santo (Acústico)", "Santo (Acústico)", "santo acustico"),
];

#[cfg(test)]
mod testes {
    use super::*;

    #[test]
    fn a_tabela_de_casos_da_normalizacao() {
        for (entrada, sem_versao, chave) in CASOS {
            assert_eq!(
                titulo_sem_versao(entrada),
                *sem_versao,
                "sem versão: {entrada:?}"
            );
            assert_eq!(chave_de_titulo(entrada), *chave, "chave: {entrada:?}");
        }
    }

    #[test]
    fn versoes_da_mesma_obra_tem_a_mesma_chave_e_obras_distintas_nao() {
        assert_eq!(
            chave_de_titulo("Santo (Ao Vivo)"),
            chave_de_titulo("Santo - Part. Fulano")
        );
        assert_ne!(chave_de_titulo("Santo"), chave_de_titulo("Santo Santo"));
        assert_ne!(
            chave_de_titulo("Santo (Acústico)"),
            chave_de_titulo("Santo")
        );
    }

    #[test]
    fn o_nome_de_arquivo_perde_o_id_do_video_e_o_bitrate() {
        assert_eq!(
            titulo_do_arquivo("Aleluia, Hosana (Ao Vivo) [3GtFSFcQ4FU]"),
            "Aleluia, Hosana (Ao Vivo)"
        );
        assert_eq!(titulo_do_arquivo("Santo - (130k)"), "Santo");
        assert_eq!(
            titulo_do_arquivo("Santo [abc]"),
            "Santo [abc]",
            "id curto não é id"
        );
        assert_eq!(
            titulo_do_arquivo("Santo (Ao Vivo) [3GtFSFcQ4FU] - (134k)"),
            "Santo (Ao Vivo)"
        );
    }
}
