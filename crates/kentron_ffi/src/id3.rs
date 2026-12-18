//! Leitor mínimo de ID3v2 para os links de áudio (`WOAS`/`WOAF`).
//!
//! Por que existe: quem **tem** o áudio original pode carregar o link oficial no
//! próprio arquivo (`WOAS` — página de origem do áudio; `WOAF` — página do
//! arquivo). A obra importa esse link para `Song.metadata` quando o arquivo já
//! traz, sem escrever nada no arquivo do usuário.
//!
//! **Escopo deliberado:** lê o cabeçalho e os quadros de link (v2.2/v2.3/v2.4);
//! não interpreta o resto das tags e não toca em ID3v1. Host desconhecido é
//! ignorado: o Kentron não adivinha o significado de uma URL. A **escrita**
//! existe só sob comando explícito (`escrever_links`): preserva todos os outros
//! quadros, substitui/remove apenas os quadros de link de plataforma conhecida e
//! grava num temporário da mesma pasta antes de trocar o arquivo (falha não
//! corrompe o original).

use std::fs::{self, File, OpenOptions};
use std::io::{Read, Seek, SeekFrom, Write};
use std::path::{Path, PathBuf};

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

// ── Leitura de tags de catálogo (título/artista/álbum/ano/faixa) ──────────

/// Tags mínimas do arquivo para a importação em lote (sem tocar no áudio).
#[derive(Debug, Clone, Default)]
pub struct TagsDeAudio {
    pub titulo: Option<String>,
    pub artista: Option<String>,
    pub album: Option<String>,
    pub ano: Option<String>,
    pub faixa: Option<String>,
}

/// Lê os quadros de texto comuns do ID3v2 (`TIT2`/`TPE1`/`TALB`/`TDRC`/`TYER`/
/// `TRCK`; também as formas curtas da v2.2). Sem ID3 — ou sem os quadros — os
/// campos ficam `None`; arquivo ilegível é erro para o chamador contar falha.
///
/// # Errors
///
/// Devolve erro quando o arquivo não pode ser lido do disco.
pub fn ler_tags(caminho: &Path) -> Result<TagsDeAudio, String> {
    let bytes = std::fs::read(caminho)
        .map_err(|erro| format!("erro ao ler {}: {erro}", caminho.display()))?;
    Ok(ler_tags_dos_bytes(&bytes))
}

/// O miolo puro (testável sem disco).
#[must_use]
pub fn ler_tags_dos_bytes(bytes: &[u8]) -> TagsDeAudio {
    let mut tags = TagsDeAudio::default();
    let mut cabecalho = 10usize;
    if bytes.len() < cabecalho || &bytes[0..3] != b"ID3" {
        return tags;
    }
    let versao = bytes[3];
    if !(2..=4).contains(&versao) {
        return tags;
    }
    let flags = bytes[5];
    let Some(tamanho) = syncsafe(&bytes[6..10]) else {
        return tags;
    };
    let fim = (cabecalho + tamanho).min(bytes.len());
    if flags & 0x40 != 0 {
        if cabecalho + 4 > fim {
            return tags;
        }
        let extensao = if versao == 4 {
            match syncsafe(&bytes[cabecalho..cabecalho + 4]) {
                Some(v) => v,
                None => return tags,
            }
        } else {
            u32::from_be_bytes([
                bytes[cabecalho],
                bytes[cabecalho + 1],
                bytes[cabecalho + 2],
                bytes[cabecalho + 3],
            ]) as usize
        };
        cabecalho += if versao == 4 { extensao } else { 4 + extensao };
    }
    let mut offset = cabecalho;
    while offset < fim {
        let (id_len, cabeca, tam_len) = if versao == 2 {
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
        let bruto = &bytes[offset + id_len..offset + id_len + tam_len];
        let tamanho_quadro = if versao == 4 && tam_len == 4 {
            match syncsafe(bruto) {
                Some(v) => v,
                None => break,
            }
        } else if tam_len == 3 {
            ((bruto[0] as usize) << 16) | ((bruto[1] as usize) << 8) | bruto[2] as usize
        } else {
            u32::from_be_bytes([bruto[0], bruto[1], bruto[2], bruto[3]]) as usize
        };
        let inicio = offset + cabeca;
        let fim_quadro = inicio + tamanho_quadro;
        if tamanho_quadro == 0 || fim_quadro > fim {
            break;
        }
        let valor = texto_do_quadro(&bytes[inicio..fim_quadro]);
        let valor = valor.trim().to_owned();
        match id {
            b"TIT2" | b"TT2" => tags.titulo = Some(valor),
            b"TPE1" | b"TP1" => tags.artista = Some(valor),
            b"TALB" | b"TAL" => tags.album = Some(valor),
            b"TDRC" | b"TYER" | b"TYE" => tags.ano = Some(valor),
            b"TRCK" | b"TRK" => tags.faixa = Some(valor),
            _ => {}
        }
        offset = fim_quadro;
    }
    tags
}

// ── Escrita (ação explícita) ─────────────────────────────────────────────

/// Grava os links oficiais no ID3v2 do arquivo de áudio (WOAS para as
/// plataformas de streaming, WOAF para o YouTube).
///
/// `None`/vazio remove apenas os quadros de link de **plataforma conhecida**
/// daquela família (não apaga quadros de host desconhecido nem qualquer outra
/// tag). Sem tag, cria ID3v2.3. ID3v2.2, unsynchronisation e tag truncada são
/// recusados com erro legível — nunca reescrevem às cegas. A troca do arquivo é
/// feita por um temporário da mesma pasta e só substitui no fim; erro antes do
/// rename deixa o arquivo original intacto.
///
/// # Errors
///
/// Arquivo ilegível/escrita negada, tag existente inválida ou link fora do host
/// da plataforma (não grava URL arbitrária).
pub fn escrever_links(caminho: &Path, links: &LinksDaObra) -> Result<LinksDaObra, String> {
    let eh_mp3 = caminho
        .extension()
        .and_then(|ext| ext.to_str())
        .is_some_and(|ext| ext.eq_ignore_ascii_case("mp3"));
    if !eh_mp3 {
        return Err("a escrita de ID3v2 só é suportada em arquivos .mp3".into());
    }
    let youtube = validar_link(links.youtube.as_deref(), "audio_youtube")?;
    let deezer = validar_link(links.deezer.as_deref(), "audio_deezer")?;
    let spotify = validar_link(links.spotify.as_deref(), "audio_spotify")?;

    let mut origem = File::open(caminho)
        .map_err(|erro| format!("erro ao abrir {}: {erro}", caminho.display()))?;
    let permissao = origem
        .metadata()
        .map_err(|erro| format!("erro ao ler metadados de {}: {erro}", caminho.display()))?
        .permissions();
    let tamanho_arquivo = origem
        .metadata()
        .map_err(|erro| format!("erro ao ler tamanho de {}: {erro}", caminho.display()))?
        .len();

    let mut cabecalho = [0u8; 10];
    let lidos = origem
        .read(&mut cabecalho)
        .map_err(|erro| format!("erro ao ler {}: {erro}", caminho.display()))?;
    let tag = if lidos == 10 && &cabecalho[0..3] == b"ID3" {
        let total = total_do_tag(&cabecalho, tamanho_arquivo)?;
        origem
            .seek(SeekFrom::Start(0))
            .map_err(|erro| format!("erro ao posicionar {}: {erro}", caminho.display()))?;
        let mut bytes = vec![0u8; total];
        origem
            .read_exact(&mut bytes)
            .map_err(|erro| format!("erro ao ler a tag de {}: {erro}", caminho.display()))?;
        let lida = ler_tag_existente(&bytes)?;
        Some(lida)
    } else {
        origem
            .seek(SeekFrom::Start(0))
            .map_err(|erro| format!("erro ao posicionar {}: {erro}", caminho.display()))?;
        None
    };

    let versao = tag.as_ref().map_or(3, |t| t.versao);
    let mut quadros: Vec<Vec<u8>> = Vec::new();
    if let Some(existente) = &tag {
        for quadro in &existente.quadros {
            if !quadro_e_link_de_plataforma_conhecida(quadro) {
                quadros.push(quadro.clone());
            }
        }
    }
    let mut novo = |id: &[u8; 4], url: &Option<String>| -> Result<(), String> {
        if let Some(url) = url {
            quadros.push(quadro_de_url(versao, id, url)?);
        }
        Ok(())
    };
    novo(b"WOAF", &youtube)?;
    novo(b"WOAS", &deezer)?;
    novo(b"WOAS", &spotify)?;

    let mut novo_bytes = Vec::new();
    if !quadros.is_empty() {
        let mut corpo = Vec::new();
        for quadro in &quadros {
            corpo.extend_from_slice(quadro);
        }
        if corpo.len() > 0x0FFF_FFFF {
            return Err("tag ID3 resultante grande demais".into());
        }
        novo_bytes.extend_from_slice(b"ID3");
        novo_bytes.push(versao);
        novo_bytes.extend_from_slice(&[0, 0]);
        novo_bytes.extend_from_slice(&syncsafe_escrever(corpo.len())?);
        novo_bytes.extend_from_slice(&corpo);
    }

    let temp = criar_temporario(caminho)?;
    let resultado = (|| -> Result<(), String> {
        let mut saida = OpenOptions::new()
            .write(true)
            .truncate(true)
            .open(&temp)
            .map_err(|erro| format!("erro ao abrir temporário {}: {erro}", temp.display()))?;
        if !novo_bytes.is_empty() {
            saida
                .write_all(&novo_bytes)
                .map_err(|erro| format!("erro ao escrever a tag: {erro}"))?;
        }
        std::io::copy(&mut origem, &mut saida)
            .map_err(|erro| format!("erro ao copiar o áudio: {erro}"))?;
        saida
            .sync_all()
            .map_err(|erro| format!("erro ao sincronizar o temporário: {erro}"))?;
        drop(saida);
        fs::set_permissions(&temp, permissao).map_err(|erro| {
            format!(
                "erro ao preservar a permissão de {}: {erro}",
                caminho.display()
            )
        })?;
        substituir_arquivo(&temp, caminho)
    })();
    if let Err(erro) = resultado {
        let _ = fs::remove_file(&temp);
        return Err(erro);
    }
    ler_links(caminho)
}

/// O total (cabeçalho + corpo + rodapé, se houver) da tag ID3 no começo do
/// arquivo. Recusa v2.2, unsynchronisation e tag que passa do fim do arquivo.
fn total_do_tag(cabecalho: &[u8; 10], tamanho_arquivo: u64) -> Result<usize, String> {
    let versao = cabecalho[3];
    if versao == 2 {
        return Err("ID3v2.2 não é suportado para escrita".into());
    }
    if versao != 3 && versao != 4 {
        return Err(format!("versão ID3 desconhecida: {versao}"));
    }
    let flags = cabecalho[5];
    if flags & 0x80 != 0 {
        return Err("ID3 com unsynchronisation não é suportado para escrita".into());
    }
    let tamanho = syncsafe(&cabecalho[6..10]).ok_or("tamanho da tag ID3 inválido")?;
    let rodape = if versao == 4 && flags & 0x10 != 0 {
        10usize
    } else {
        0
    };
    let total = 10 + tamanho + rodape;
    if total as u64 > tamanho_arquivo {
        return Err("tag ID3 truncada (maior que o arquivo)".into());
    }
    Ok(total)
}

struct TagExistente {
    versao: u8,
    quadros: Vec<Vec<u8>>,
}

/// Lê os quadros crus de um ID3v2.3/v2.4 válido. Qualquer inconsistência é
/// erro: reescrever uma tag que não se entendeu poderia perder metadados.
fn ler_tag_existente(bytes: &[u8]) -> Result<TagExistente, String> {
    if bytes.len() < 10 || &bytes[0..3] != b"ID3" {
        return Err("arquivo sem cabeçalho ID3".into());
    }
    let versao = bytes[3];
    if versao == 2 {
        return Err("ID3v2.2 não é suportado para escrita".into());
    }
    if versao != 3 && versao != 4 {
        return Err(format!("versão ID3 desconhecida: {versao}"));
    }
    let flags = bytes[5];
    if flags & 0x80 != 0 {
        return Err("ID3 com unsynchronisation não é suportado para escrita".into());
    }
    let tamanho = syncsafe(&bytes[6..10]).ok_or("tamanho da tag ID3 inválido")?;
    let rodape = if versao == 4 && flags & 0x10 != 0 {
        10usize
    } else {
        0
    };
    let total = 10 + tamanho + rodape;
    if total > bytes.len() {
        return Err("tag ID3 truncada".into());
    }
    let corpo = &bytes[10..10 + tamanho];
    let mut offset = 0usize;
    if flags & 0x40 != 0 {
        if corpo.len() < 4 {
            return Err("cabeçalho estendido ID3 truncado".into());
        }
        let extensao = if versao == 4 {
            syncsafe(&corpo[..4]).ok_or("cabeçalho estendido ID3 inválido")?
        } else {
            u32::from_be_bytes([corpo[0], corpo[1], corpo[2], corpo[3]]) as usize
        };
        offset = if versao == 4 { extensao } else { 4 + extensao };
        if offset > corpo.len() {
            return Err("cabeçalho estendido ID3 passou do corpo".into());
        }
    }
    let mut quadros = Vec::new();
    while offset < corpo.len() {
        if corpo[offset] == 0 {
            break;
        }
        if offset + 10 > corpo.len() {
            return Err("quadro ID3 truncado".into());
        }
        let id = &corpo[offset..offset + 4];
        if !id.iter().all(|b| b.is_ascii_alphanumeric()) {
            return Err("identificador de quadro ID3 inválido".into());
        }
        let tamanho_quadro = if versao == 4 {
            syncsafe(&corpo[offset + 4..offset + 8]).ok_or("tamanho de quadro ID3v2.4 inválido")?
        } else {
            u32::from_be_bytes([
                corpo[offset + 4],
                corpo[offset + 5],
                corpo[offset + 6],
                corpo[offset + 7],
            ]) as usize
        };
        let inicio = offset + 10;
        let fim = inicio
            .checked_add(tamanho_quadro)
            .ok_or("tamanho de quadro ID3 estourou")?;
        if tamanho_quadro == 0 || fim > corpo.len() {
            return Err("quadro ID3 inválido".into());
        }
        quadros.push(corpo[offset..fim].to_vec());
        offset = fim;
    }
    Ok(TagExistente { versao, quadros })
}

/// Um quadro `WOAS`/`WOAF` (ou `WAS`/`WAF`) cujo texto é um link de plataforma
/// conhecida — só esses são substituídos; host desconhecido fica como está.
fn quadro_e_link_de_plataforma_conhecida(quadro: &[u8]) -> bool {
    if quadro.len() < 10 {
        return false;
    }
    let id = &quadro[0..4];
    if !matches!(id, b"WOAS" | b"WOAF" | b"WAS" | b"WAF") {
        return false;
    }
    let url = texto_do_quadro(&quadro[10..]);
    chave_do_link(&url).is_some()
}

fn quadro_de_url(versao: u8, id: &[u8; 4], url: &str) -> Result<Vec<u8>, String> {
    let tamanho = url.len();
    let mut quadro = Vec::with_capacity(10 + tamanho);
    quadro.extend_from_slice(id);
    if versao == 4 {
        quadro.extend_from_slice(&syncsafe_escrever(tamanho)?);
    } else {
        if tamanho > u32::MAX as usize {
            return Err("link grande demais".into());
        }
        quadro.extend_from_slice(&(tamanho as u32).to_be_bytes());
    }
    quadro.extend_from_slice(&[0, 0]);
    quadro.extend_from_slice(url.as_bytes());
    Ok(quadro)
}

fn syncsafe_escrever(tamanho: usize) -> Result<[u8; 4], String> {
    if tamanho > 0x0FFF_FFFF {
        return Err("tamanho ID3 grande demais (limite 28 bits)".into());
    }
    Ok([
        ((tamanho >> 21) & 0x7F) as u8,
        ((tamanho >> 14) & 0x7F) as u8,
        ((tamanho >> 7) & 0x7F) as u8,
        (tamanho & 0x7F) as u8,
    ])
}

/// O link precisa ser ASCII imprimível e ter o host da plataforma do campo:
/// gravar URL arbitrária em `WOAS`/`WOAF` seria mentir para outros players.
fn validar_link(valor: Option<&str>, chave: &str) -> Result<Option<String>, String> {
    let Some(url) = valor.map(str::trim).filter(|v| !v.is_empty()) else {
        return Ok(None);
    };
    if !url.starts_with("https://") && !url.starts_with("http://") {
        return Err(format!(
            "link de {chave} precisa começar com http(s)://: {url}"
        ));
    }
    if !url.is_ascii() || url.chars().any(|c| c.is_control()) {
        return Err(format!("link de {chave} não é ASCII imprimível: {url}"));
    }
    if chave_do_link(url) != Some(chave) {
        return Err(format!(
            "link de {chave} não aponta para o host da plataforma: {url}"
        ));
    }
    Ok(Some(url.to_owned()))
}

/// Um temporário na **mesma pasta** (rename atômico no mesmo sistema de
/// arquivos), com nome novo por tentativa — nunca reusa resíduo de outra sessão.
fn criar_temporario(caminho: &Path) -> Result<PathBuf, String> {
    let pai = caminho
        .parent()
        .filter(|p| !p.as_os_str().is_empty())
        .unwrap_or_else(|| Path::new("."));
    let nome = caminho
        .file_name()
        .and_then(|n| n.to_str())
        .ok_or_else(|| format!("arquivo sem nome utilizável: {}", caminho.display()))?;
    for tentativa in 0..100u32 {
        let candidato = pai.join(format!(
            ".{nome}.kentron-{}-{tentativa}.tmp",
            std::process::id()
        ));
        match OpenOptions::new()
            .write(true)
            .create_new(true)
            .open(&candidato)
        {
            Ok(_) => return Ok(candidato),
            Err(erro) if erro.kind() == std::io::ErrorKind::AlreadyExists => continue,
            Err(erro) => {
                return Err(format!(
                    "erro ao criar temporário em {}: {erro}",
                    pai.display()
                ));
            }
        }
    }
    Err("não foi possível criar um temporário único ao lado do áudio".into())
}

#[cfg(not(windows))]
fn substituir_arquivo(temp: &Path, destino: &Path) -> Result<(), String> {
    fs::rename(temp, destino)
        .map_err(|erro| format!("erro ao substituir {}: {erro}", destino.display()))
}

/// No Windows `rename` não sobrescreve: remove o destino (já há a cópia nova
/// completa e sincronizada no temporário) e renomeia. Se o rename falhar, o
/// temporário é preservado para não perder os bytes escritos.
#[cfg(windows)]
fn substituir_arquivo(temp: &Path, destino: &Path) -> Result<(), String> {
    fs::remove_file(destino)
        .map_err(|erro| format!("erro ao preparar a troca de {}: {erro}", destino.display()))?;
    fs::rename(temp, destino).map_err(|erro| {
        format!(
            "erro ao substituir {} (bytes novos em {}): {erro}",
            destino.display(),
            temp.display()
        )
    })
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

    #[test]
    fn escreve_do_zero_preserva_audio_e_e_idempotente() {
        let dir = std::env::temp_dir().join(format!("kentron-id3-{}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir).expect("dir");
        let caminho = dir.join("tom.mp3");
        let audio = b"RIFF\x00\x00\x00\x00WAVEformato-de-teste-sem-tag";
        fs::write(&caminho, audio).expect("arquivo");
        let links = LinksDaObra {
            youtube: Some("https://www.youtube.com/watch?v=xyz".into()),
            deezer: Some("https://www.deezer.com/track/1".into()),
            spotify: Some("  ".into()),
            gravacao: None,
        };
        let lidos = escrever_links(&caminho, &links).expect("escrever");
        assert_eq!(
            lidos.youtube.as_deref(),
            Some("https://www.youtube.com/watch?v=xyz")
        );
        assert_eq!(
            lidos.deezer.as_deref(),
            Some("https://www.deezer.com/track/1")
        );
        assert_eq!(lidos.spotify, None);
        let bytes = fs::read(&caminho).expect("ler");
        assert_eq!(&bytes[0..3], b"ID3");
        assert!(bytes.ends_with(audio), "o áudio depois da tag fica intacto");
        // Escrever de novo os mesmos links não duplica nem altera o áudio.
        let antes = bytes.len();
        escrever_links(&caminho, &links).expect("reescrever");
        let depois = fs::read(&caminho).expect("ler");
        assert_eq!(depois.len(), antes, "idempotente no tamanho");
        assert!(depois.ends_with(audio));
        // Limpar tudo remove a tag que criamos (o arquivo volta ao áudio puro).
        escrever_links(&caminho, &LinksDaObra::default()).expect("limpar");
        assert_eq!(fs::read(&caminho).expect("ler"), audio);
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn preserva_outras_tags_e_quadro_de_host_desconhecido() {
        let dir = std::env::temp_dir().join(format!("kentron-id3-preserva-{}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir).expect("dir");
        let caminho = dir.join("com-tag.mp3");
        let mut arquivo = id3_v23(&[
            ("TIT2", b"\x03Santo"),
            ("WOAS", b"https://www.spotify.com/track/velho"),
            ("WOAS", b"https://exemplo.com/musica"),
        ]);
        let audio = b"AUDIO-DEPOIS";
        arquivo.extend_from_slice(audio);
        fs::write(&caminho, &arquivo).expect("arquivo");
        let links = LinksDaObra {
            youtube: Some("https://youtu.be/novo".into()),
            deezer: None,
            spotify: Some("https://open.spotify.com/track/novo".into()),
            gravacao: None,
        };
        let lidos = escrever_links(&caminho, &links).expect("escrever");
        assert_eq!(
            lidos.spotify.as_deref(),
            Some("https://open.spotify.com/track/novo")
        );
        assert_eq!(lidos.youtube.as_deref(), Some("https://youtu.be/novo"));
        let bytes = fs::read(&caminho).expect("ler");
        let contem = |agulha: &[u8]| bytes.windows(agulha.len()).any(|j| j == agulha);
        assert!(contem(b"TIT2"), "outra tag preservada");
        assert!(
            contem(b"https://exemplo.com/musica"),
            "quadro de host desconhecido fica"
        );
        assert!(bytes.ends_with(audio));
        assert!(!contem(b"track/velho"), "o link antigo da plataforma sai");
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn recusa_link_de_outro_host_e_nao_toca_no_arquivo() {
        let dir = std::env::temp_dir().join(format!("kentron-id3-recusa-{}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir).expect("dir");
        let caminho = dir.join("x.mp3");
        let original = b"RIFF....WAVE";
        fs::write(&caminho, original).expect("arquivo");
        let links = LinksDaObra {
            youtube: Some("https://open.spotify.com/track/1".into()),
            deezer: None,
            spotify: None,
            gravacao: None,
        };
        assert!(escrever_links(&caminho, &links).is_err());
        assert_eq!(
            fs::read(&caminho).expect("ler"),
            original,
            "original intacto"
        );
        let links = LinksDaObra {
            youtube: Some("https://www.youtube.com/watch?v=ok\ninjetado".into()),
            deezer: None,
            spotify: None,
            gravacao: None,
        };
        assert!(escrever_links(&caminho, &links).is_err());
        // Sem temporários sobrando.
        let sobras: Vec<_> = fs::read_dir(&dir)
            .expect("dir")
            .filter_map(Result::ok)
            .filter(|e| e.file_name().to_string_lossy().ends_with(".tmp"))
            .collect();
        assert!(sobras.is_empty());
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn recusa_tag_truncada_e_v22_sem_corromper() {
        let dir = std::env::temp_dir().join(format!("kentron-id3-ruim-{}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir).expect("dir");
        let caminho = dir.join("trunc.mp3");
        // Tag v2.3 que declara 100 bytes, mas o arquivo só tem 14.
        let mut trunc = b"ID3\x03\x00\x00\x00\x00\x00\x64".to_vec();
        trunc.extend_from_slice(b"abcd");
        fs::write(&caminho, &trunc).expect("arquivo");
        let links = LinksDaObra {
            youtube: Some("https://youtu.be/x".into()),
            deezer: None,
            spotify: None,
            gravacao: None,
        };
        assert!(escrever_links(&caminho, &links).is_err());
        assert_eq!(fs::read(&caminho).expect("ler"), trunc);
        // Container que não é MP3 recusa a escrita em vez de prefixar ID3 nele.
        let m4a = dir.join("audio.m4a");
        fs::write(&m4a, b"....ftypM4A ").expect("arquivo");
        let erro = escrever_links(&m4a, &links).expect_err("não-MP3 recusado");
        assert!(erro.contains("mp3"), "{erro}");
        assert_eq!(fs::read(&m4a).expect("ler"), b"....ftypM4A ");
        // v2.2 é recusado explicitamente.
        let mut v22 = b"ID3\x02\x00\x00\x00\x00\x00\x0a".to_vec();
        v22.extend_from_slice(b"TT2\x00\x00\x02\x00A");
        fs::write(&caminho, &v22).expect("arquivo");
        let erro = escrever_links(&caminho, &links).expect_err("v2.2 recusado");
        assert!(erro.contains("v2.2"), "{erro}");
        assert_eq!(fs::read(&caminho).expect("ler"), v22);
        let _ = fs::remove_dir_all(&dir);
    }
}

// ── Tags iTunes/MP4 (moov/udta/meta/ilst) para .m4a/.mp4 ─────────────────

/// Lê as tags iTunes/MP4 (`moov/udta/meta/ilst`: `©nam`, `©ART`, `©alb`,
/// `©day`, `trkn`) de um `.m4a`/`.mp4`. É o padrão de tag do contêiner MP4
/// (não é ID3v2); arquivo sem `ilst` devolve campos vazios.
///
/// # Errors
///
/// Devolve erro quando o arquivo não pode ser lido do disco.
pub fn ler_tags_mp4(caminho: &Path) -> Result<TagsDeAudio, String> {
    let bytes = std::fs::read(caminho)
        .map_err(|erro| format!("erro ao ler {}: {erro}", caminho.display()))?;
    Ok(ler_tags_mp4_dos_bytes(&bytes))
}

fn caixa(bytes: &[u8], pos: usize, fim: usize) -> Option<(usize, [u8; 4], usize)> {
    if pos + 8 > fim {
        return None;
    }
    let tamanho32 =
        u32::from_be_bytes([bytes[pos], bytes[pos + 1], bytes[pos + 2], bytes[pos + 3]]);
    let mut tipo = [0u8; 4];
    tipo.copy_from_slice(&bytes[pos + 4..pos + 8]);
    let (tamanho, cabecalho) = if tamanho32 == 1 {
        if pos + 16 > fim {
            return None;
        }
        let tamanho64 = u64::from_be_bytes([
            bytes[pos + 8],
            bytes[pos + 9],
            bytes[pos + 10],
            bytes[pos + 11],
            bytes[pos + 12],
            bytes[pos + 13],
            bytes[pos + 14],
            bytes[pos + 15],
        ]);
        (usize::try_from(tamanho64).ok()?, 16usize)
    } else if tamanho32 == 0 {
        (fim - pos, 8usize)
    } else {
        (tamanho32 as usize, 8usize)
    };
    if tamanho < cabecalho || pos.saturating_add(tamanho) > fim {
        return None;
    }
    Some((tamanho, tipo, cabecalho))
}

fn achar_ilst(bytes: &[u8], inicio: usize, fim: usize) -> Option<(usize, usize)> {
    let mut p = inicio;
    while let Some((tamanho, tipo, cabecalho)) = caixa(bytes, p, fim) {
        let conteudo = p + cabecalho;
        let caixa_fim = p + tamanho;
        let achado = match &tipo {
            b"moov" | b"udta" => achar_ilst(bytes, conteudo, caixa_fim),
            // `meta` é full box: 4 bytes version/flags antes dos filhos.
            b"meta" => achar_ilst(bytes, (conteudo + 4).min(caixa_fim), caixa_fim),
            b"ilst" => return Some((conteudo, caixa_fim)),
            _ => None,
        };
        if achado.is_some() {
            return achado;
        }
        if caixa_fim <= p {
            break;
        }
        p = caixa_fim;
    }
    None
}

/// O miolo puro: bytes do MP4 → tags iTunes.
#[must_use]
pub fn ler_tags_mp4_dos_bytes(bytes: &[u8]) -> TagsDeAudio {
    let mut tags = TagsDeAudio::default();
    let Some((inicio, fim)) = achar_ilst(bytes, 0, bytes.len()) else {
        return tags;
    };
    let mut p = inicio;
    while let Some((tamanho, tipo, cabecalho)) = caixa(bytes, p, fim) {
        let conteudo = p + cabecalho;
        let caixa_fim = p + tamanho;
        let mut dados: Option<&[u8]> = None;
        let mut q = conteudo;
        while let Some((tam_filho, tipo_filho, cab_filho)) = caixa(bytes, q, caixa_fim) {
            if &tipo_filho == b"data" {
                let dc = q + cab_filho;
                let dfim = q + tam_filho;
                if dc + 8 <= dfim {
                    dados = Some(&bytes[dc + 8..dfim]);
                }
                break;
            }
            if q + tam_filho <= q {
                break;
            }
            q += tam_filho;
        }
        if let Some(payload) = dados {
            let texto = String::from_utf8_lossy(payload)
                .trim_end_matches('\0')
                .trim()
                .to_owned();
            match &tipo {
                b"\xa9nam" | b"\xa9NAM" => tags.titulo = Some(texto),
                b"\xa9ART" | b"\xa9art" => tags.artista = Some(texto),
                b"\xa9alb" | b"\xa9ALB" => tags.album = Some(texto),
                b"\xa9day" | b"\xa9DAY" => tags.ano = Some(texto),
                b"trkn" if payload.len() >= 4 => {
                    let faixa = u16::from_be_bytes([payload[2], payload[3]]);
                    if faixa > 0 {
                        tags.faixa = Some(faixa.to_string());
                    }
                }
                _ => {}
            }
        }
        if caixa_fim <= p {
            break;
        }
        p = caixa_fim;
    }
    tags
}

#[cfg(test)]
mod tests_mp4 {
    use super::*;

    fn atomo(tipo: &[u8; 4], conteudo: &[u8]) -> Vec<u8> {
        let mut v = Vec::with_capacity(8 + conteudo.len());
        v.extend_from_slice(&((8 + conteudo.len()) as u32).to_be_bytes());
        v.extend_from_slice(tipo);
        v.extend_from_slice(conteudo);
        v
    }

    fn texto(_tipo: &[u8; 4], valor: &str) -> Vec<u8> {
        let mut payload = vec![0u8; 8];
        payload.extend_from_slice(valor.as_bytes());
        atomo(b"data", &payload)
    }

    #[test]
    fn le_titulo_artista_album_ano_e_faixa_do_ilst() {
        let mut trkn_data = vec![0u8; 8];
        trkn_data.extend_from_slice(&[0, 0, 0, 7, 0, 12, 0, 0]);
        let mut itens = Vec::new();
        itens.extend_from_slice(&atomo(b"\xa9nam", &texto(b"\xa9nam", "Música")));
        itens.extend_from_slice(&atomo(b"\xa9ART", &texto(b"\xa9ART", "Artista")));
        itens.extend_from_slice(&atomo(b"\xa9alb", &texto(b"\xa9alb", "Álbum")));
        itens.extend_from_slice(&atomo(b"\xa9day", &texto(b"\xa9day", "2015")));
        itens.extend_from_slice(&atomo(b"trkn", &atomo(b"data", &trkn_data)));
        let ilst = atomo(b"ilst", &itens);
        let mut meta = vec![0u8; 4];
        meta.extend_from_slice(&ilst);
        let udta = atomo(b"udta", &atomo(b"meta", &meta));
        let mp4 = atomo(b"moov", &udta);
        let tags = ler_tags_mp4_dos_bytes(&mp4);
        assert_eq!(tags.titulo.as_deref(), Some("Música"));
        assert_eq!(tags.artista.as_deref(), Some("Artista"));
        assert_eq!(tags.album.as_deref(), Some("Álbum"));
        assert_eq!(tags.ano.as_deref(), Some("2015"));
        assert_eq!(tags.faixa.as_deref(), Some("7"));
    }

    #[test]
    fn sem_ilst_devolve_vazio() {
        let mp4 = atomo(b"ftyp", b"M4A ");
        let tags = ler_tags_mp4_dos_bytes(&mp4);
        assert!(tags.titulo.is_none() && tags.artista.is_none());
    }
}
