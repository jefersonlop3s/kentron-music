//! Leitor mínimo de ID3v2 para os links de áudio (`WOAS`/`WOAF`).
//!
//! Por que existe: quem **tem** o áudio original pode carregar o link oficial no
//! próprio arquivo (`WOAS` — página de origem do áudio; `WOAF` — página do
//! arquivo). A obra importa esse link para `Song.metadata` quando o arquivo já
//! traz, sem escrever nada no arquivo do usuário.
//!
//! **Escopo deliberado:** lê o cabeçalho e os quadros de link (v2.2/v2.3/v2.4);
//! não interpreta o resto das tags, não toca em ID3v1 e **nunca escreve**. Host
//! desconhecido é ignorado: o Kentron não adivinha o significado de uma URL.
//! O arquivo é lido inteiro (um áudio de repertório cabe em memória com folga).

use std::path::Path;

use crate::bridge::LinksDaObra;

/// Quadros de link que carregam a URL oficial: `WOAS`/`WOAF` na v2.3+, e
/// `WAS`/`WAF` na v2.2 (mesma semântica, nome de três letras).
const QUADROS_DE_LINK: [&[u8]; 4] = [b"WOAS", b"WOAF", b"WAS", b"WAF"];

/// Lê os links de áudio oficiais de um arquivo com ID3v2.
///
/// Arquivo **sem** ID3 não é erro: devolve os campos vazios (o chamador decide se
/// cai na busca). Erro é só arquivo ilegível. URL de host desconhecido é
/// ignorada — não há plataforma para onde mandar.
///
/// # Errors
///
/// Devolve erro quando o arquivo não pode ser lido do disco.
pub fn ler_links(caminho: &Path) -> Result<LinksDaObra, String> {
    let bytes = std::fs::read(caminho)
        .map_err(|erro| format!("erro ao ler {}: {erro}", caminho.display()))?;
    Ok(ler_links_dos_bytes(&bytes))
}

/// O miolo puro: os bytes do arquivo → os três links (testável sem disco).
#[must_use]
pub fn ler_links_dos_bytes(bytes: &[u8]) -> LinksDaObra {
    let mut links = LinksDaObra::default();
    for dado in quadros_de_link(bytes) {
        let url = texto_do_quadro(&dado);
        if url.is_empty() {
            continue;
        }
        match chave_do_link(&url) {
            Some("audio_youtube") => links.youtube = Some(url),
            Some("audio_spotify") => links.spotify = Some(url),
            Some("audio_deezer") => links.deezer = Some(url),
            // Host desconhecido: não adivinha.
            _ => {}
        }
    }
    links
}

/// Em qual plataforma a URL oficial mora — a única decisão que o leitor toma.
fn chave_do_link(url: &str) -> Option<&'static str> {
    let baixo = url.to_lowercase();
    if baixo.contains("youtube.com") || baixo.contains("youtu.be") {
        Some("audio_youtube")
    } else if baixo.contains("spotify.com") {
        Some("audio_spotify")
    } else if baixo.contains("deezer.com") {
        Some("audio_deezer")
    } else {
        None
    }
}

/// Os corpos dos quadros de link encontrados no ID3v2 do arquivo.
fn quadros_de_link(bytes: &[u8]) -> Vec<Vec<u8>> {
    const CABECALHO: usize = 10;
    if bytes.len() < CABECALHO || &bytes[0..3] != b"ID3" {
        return Vec::new();
    }
    let versao = bytes[3];
    if !(2..=4).contains(&versao) {
        return Vec::new();
    }
    let flags = bytes[5];
    let Some(tamanho) = syncsafe(&bytes[6..10]) else {
        return Vec::new();
    };

    let mut offset = CABECALHO;
    let fim = (CABECALHO + tamanho).min(bytes.len());
    // Cabeçalho estendido (flag 0x40): na v2.3 o tamanho não se inclui; na v2.4
    // já se inclui.
    if flags & 0x40 != 0 {
        if offset + 4 > fim {
            return Vec::new();
        }
        let extensao = if versao == 4 {
            match syncsafe(&bytes[offset..offset + 4]) {
                Some(valor) => valor,
                None => return Vec::new(),
            }
        } else {
            u32::from_be_bytes([
                bytes[offset],
                bytes[offset + 1],
                bytes[offset + 2],
                bytes[offset + 3],
            ]) as usize
        };
        offset += if versao == 4 { extensao } else { 4 + extensao };
    }

    let mut achados = Vec::new();
    while offset < fim {
        let (id_len, cabeca, tamanho_quadro) = if versao == 2 {
            (3usize, 6usize, 3usize)
        } else {
            (4usize, 10usize, 4usize)
        };
        if offset + cabeca > fim {
            break;
        }
        let id = &bytes[offset..offset + id_len];
        if id.iter().all(|b| *b == 0) {
            break;
        }
        let bruto = &bytes[offset + id_len..offset + id_len + tamanho_quadro];
        let tamanho = if versao == 4 && tamanho_quadro == 4 {
            match syncsafe(bruto) {
                Some(valor) => valor,
                None => break,
            }
        } else if tamanho_quadro == 3 {
            ((bruto[0] as usize) << 16) | ((bruto[1] as usize) << 8) | bruto[2] as usize
        } else {
            u32::from_be_bytes([bruto[0], bruto[1], bruto[2], bruto[3]]) as usize
        };
        let inicio = offset + cabeca;
        let fim_quadro = inicio + tamanho;
        if tamanho == 0 || fim_quadro > fim {
            break;
        }
        if QUADROS_DE_LINK.contains(&id) {
            achados.push(bytes[inicio..fim_quadro].to_vec());
        }
        offset = fim_quadro;
    }
    achados
}

/// O texto de um quadro de URL: `[encoding][texto]`.
///
/// Quadros `W*` são, por norma, ISO-8859-1 **sem** byte de codificação; na
/// prática muitos gravadores põem o byte, e ele é reconhecido e removido (URL
/// começa com ASCII imprimível, então um byte 0..=3 na frente é codificação).
fn texto_do_quadro(dado: &[u8]) -> String {
    let Some(primeiro) = dado.first() else {
        return String::new();
    };
    let (codificacao, corpo) = if *primeiro <= 3 {
        (*primeiro, &dado[1..])
    } else {
        (0u8, dado)
    };
    let texto = match codificacao {
        0 => corpo.iter().map(|b| *b as char).collect::<String>(),
        1 => {
            let (resto, little_endian) = if corpo.starts_with(&[0xFF, 0xFE]) {
                (&corpo[2..], true)
            } else if corpo.starts_with(&[0xFE, 0xFF]) {
                (&corpo[2..], false)
            } else {
                (corpo, true)
            };
            decodificar_utf16(resto, little_endian)
        }
        2 => decodificar_utf16(corpo, false),
        _ => String::from_utf8_lossy(corpo).into_owned(),
    };
    texto.trim_end_matches('\0').trim().to_owned()
}

fn decodificar_utf16(bytes: &[u8], little_endian: bool) -> String {
    let unidades: Vec<u16> = bytes
        .chunks_exact(2)
        .map(|par| {
            if little_endian {
                u16::from_le_bytes([par[0], par[1]])
            } else {
                u16::from_be_bytes([par[0], par[1]])
            }
        })
        .collect();
    String::from_utf16_lossy(&unidades)
}

/// Tamanho "syncsafe" do ID3v2 (7 bits por byte).
fn syncsafe(bytes: &[u8]) -> Option<usize> {
    let quatro: [u8; 4] = bytes.get(..4)?.try_into().ok()?;
    if quatro.iter().any(|b| b & 0x80 != 0) {
        return None;
    }
    Some(
        ((quatro[0] as usize) << 21)
            | ((quatro[1] as usize) << 14)
            | ((quatro[2] as usize) << 7)
            | quatro[3] as usize,
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Um ID3v2.3 com quadros, do jeito que um gravador real escreve.
    fn id3_v23(quadros: &[(&str, &[u8])]) -> Vec<u8> {
        let mut corpo = Vec::new();
        for (id, dados) in quadros {
            corpo.extend_from_slice(id.as_bytes());
            corpo.extend_from_slice(&(dados.len() as u32).to_be_bytes());
            corpo.extend_from_slice(&[0, 0]);
            corpo.extend_from_slice(dados);
        }
        let mut bytes = b"ID3\x03\x00\x00".to_vec();
        let mut tamanho = corpo.len();
        let mut sync = [0u8; 4];
        for slot in sync.iter_mut().rev() {
            *slot = (tamanho & 0x7F) as u8;
            tamanho >>= 7;
        }
        bytes.extend_from_slice(&sync);
        bytes.extend_from_slice(&corpo);
        bytes
    }

    #[test]
    fn le_woas_e_woaf_e_roteia_por_host() {
        let arquivo = id3_v23(&[
            ("TIT2", b"\x03Santo"),
            ("WOAS", b"https://open.spotify.com/track/abc"),
            ("WOAF", b"https://www.youtube.com/watch?v=xyz"),
        ]);
        let links = ler_links_dos_bytes(&arquivo);
        assert_eq!(
            links.spotify.as_deref(),
            Some("https://open.spotify.com/track/abc")
        );
        assert_eq!(
            links.youtube.as_deref(),
            Some("https://www.youtube.com/watch?v=xyz")
        );
        assert_eq!(links.deezer, None, "sem link do Deezer no arquivo");
    }

    #[test]
    fn aceita_o_byte_de_codificacao_quando_o_gravador_poe() {
        let arquivo = id3_v23(&[("WOAS", b"\x00https://www.deezer.com/track/1")]);
        let links = ler_links_dos_bytes(&arquivo);
        assert_eq!(
            links.deezer.as_deref(),
            Some("https://www.deezer.com/track/1"),
            "o 0x00 de ISO-8859-1 não entra na URL"
        );
    }

    #[test]
    fn host_desconhecido_e_ignorado_e_arquivo_sem_tag_nao_e_erro() {
        let arquivo = id3_v23(&[("WOAS", b"https://exemplo.com/musica")]);
        let links = ler_links_dos_bytes(&arquivo);
        assert!(
            links.youtube.is_none() && links.spotify.is_none() && links.deezer.is_none(),
            "não adivinha a plataforma"
        );
        assert!(ler_links_dos_bytes(b"RIFF....WAVE").youtube.is_none());
        assert!(ler_links_dos_bytes(&[]).youtube.is_none());
    }
}
