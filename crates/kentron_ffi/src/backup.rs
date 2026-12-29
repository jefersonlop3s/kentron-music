//! Catálogo de seleção do **backup** (ADR-0034, decisão 2).
//!
//! O backup é **por seleção**: a tela precisa mostrar obras, eventos e, por obra,
//! o que pesa — stems e áudio. Este módulo lê o **layout real** do diretório da
//! biblioteca e devolve o catálogo com o **tamanho de cada item**, para o usuário
//! decidir com o número na frente (ADR-0034: "total estimado antes de gerar").
//!
//! O que entra (ADR-0034, decisões 3 e 4):
//! - **texto** — `<id>/meta.json`, `<id>/song.cho`, `<id>/revisoes/*.cho`,
//!   `<id>/score.musicxml`, `<id>/partitura_da_banda.musicxml`, `<id>/tabs/*.atex` e `setlists/*.json` (agenda; os`<id>.revs` do histórico do evento, ADR-0043, entram como agenda também). O
//!   `library.json` **não** vai: é só o índice das pastas, e a restauração o **recria**
//!   (ADR-0040, N-23), então um índice que diverge nunca vira conflito;
//! - **pessoas** — pessoas e formações de `comunidade.json`, **sem** os vínculos de
//!   aparelho (ADR-0067 §7): o que vai no ZIP é gerado, não é cópia do arquivo;
//! - **stems** — `stems/<hash>/`, opcionais e grandes;
//! - **áudio da gravação** — o que o `meta.json` referencia, opcional.
//!
//! **Não** entram modelo ONNX nem caches — não são dado do usuário.

use std::collections::HashMap;
use std::path::{Path, PathBuf};

use serde::Serialize;

use crate::comunidade;

/// Uma linha do catálogo: o que dá para marcar, quanto pesa e de que tipo é.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct ItemDeBackup {
    /// `texto` · `agenda` · `pessoas` · `stem` · `audio` — a categoria que a tela agrupa.
    pub categoria: String,
    /// Nome exibido para o usuário: título — artista para obras, áudio
    /// original e stems ligados a uma obra; o nome do arquivo para agenda; o
    /// hash só quando o stem não tem obra correspondente.
    pub nome: String,
    /// Caminho relativo à biblioteca — é o que o manifesto registra.
    pub caminho_relativo: String,
    /// Para o **áudio**, que vive fora da biblioteca: o caminho de origem no
    /// disco do usuário. `None` quando o arquivo já está dentro de `base_dir`
    /// (ou quando o item é um diretório da biblioteca).
    pub origem: Option<String>,
    /// Tamanho em bytes (soma dos arquivos, quando é diretório).
    pub bytes: u64,
}

/// Soma os bytes de um caminho (arquivo ou diretório, recursivo).
fn tamanho(caminho: &Path) -> u64 {
    let meta = std::fs::metadata(caminho);
    match meta {
        Ok(m) if m.is_file() => m.len(),
        Ok(m) if m.is_dir() => std::fs::read_dir(caminho)
            .map(|itens| {
                itens
                    .filter_map(Result::ok)
                    .map(|e| tamanho(&e.path()))
                    .sum()
            })
            .unwrap_or(0),
        _ => 0,
    }
}

fn relativo(base: &Path, caminho: &Path) -> String {
    caminho
        .strip_prefix(base)
        .unwrap_or(caminho)
        .to_string_lossy()
        // A mesma barra do manifesto: com `\\`, o Windows não reconhecia a agenda.
        .replace('\\', "/")
}

fn nao_vazio(valor: Option<&str>) -> Option<&str> {
    valor.map(str::trim).filter(|v| !v.is_empty())
}

/// Monta o rótulo exibido no Backup a partir de título e artista, sem inventar:
/// se o título já contém o artista (`Artista - Título` no ID3), não repete; sem
/// os dois, cai no nome técnico (`id`/hash) para não mentir.
fn rotulo_humano(titulo: Option<&str>, artista: Option<&str>, fallback: &str) -> String {
    match (nao_vazio(titulo), nao_vazio(artista)) {
        (Some(t), Some(a)) if !t.eq_ignore_ascii_case(a) => {
            if t.to_lowercase().contains(&a.to_lowercase()) {
                t.to_owned()
            } else {
                format!("{t} — {a}")
            }
        }
        (Some(t), _) => t.to_owned(),
        (None, Some(a)) => a.to_owned(),
        (None, None) => fallback.to_owned(),
    }
}

/// Título e artista das tags que o app lê: ID3v2 nos MP3 e as tags equivalentes
/// nos MP4/M4A. WAV/FLAC/OGG ficam para o metadado da obra.
fn tags_do_audio(caminho: &Path) -> (Option<String>, Option<String>) {
    let ext = caminho
        .extension()
        .and_then(|e| e.to_str())
        .map(str::to_ascii_lowercase);
    let tags = match ext.as_deref() {
        Some("mp3") => crate::id3::ler_tags(caminho).ok(),
        Some("m4a" | "mp4") => crate::id3::ler_tags_mp4(caminho).ok(),
        _ => None,
    };
    let Some(tags) = tags else {
        return (None, None);
    };
    (
        nao_vazio(tags.titulo.as_deref()).map(str::to_owned),
        nao_vazio(tags.artista.as_deref()).map(str::to_owned),
    )
}

/// Quando o stem não tem obra na biblioteca (cache antigo/órfão), o
/// `analises/<hash>.json` ainda guarda o caminho do áudio que o originou: usa
/// as tags do arquivo se ele existir e, senão, o título limpo do nome.
fn nome_do_audio_da_analise(base_dir: &Path, hash: &str) -> Option<String> {
    let texto =
        std::fs::read_to_string(base_dir.join("analises").join(format!("{hash}.json"))).ok()?;
    let json: serde_json::Value = serde_json::from_str(&texto).ok()?;
    let caminho = Path::new(json.get("caminho_audio")?.as_str()?);
    let fallback = caminho
        .file_stem()
        .and_then(|n| n.to_str())
        .map(crate::titulo::titulo_do_arquivo)
        .filter(|n| !n.trim().is_empty())
        .unwrap_or_else(|| hash.to_owned());
    if caminho.is_file() {
        let (tag_titulo, tag_artista) = tags_do_audio(caminho);
        Some(rotulo_humano(
            tag_titulo.as_deref().or(Some(fallback.as_str())),
            tag_artista.as_deref(),
            &fallback,
        ))
    } else {
        Some(rotulo_humano(Some(&fallback), None, &fallback))
    }
}

/// Lê o catálogo do diretório da biblioteca.
///
/// Diretório inexistente devolve **erro** (não catálogo vazio): um backup de nada
/// esconderia o problema. Biblioteca **vazia** devolve catálogo vazio — é estado
/// válido, não erro.
///
/// # Errors
///
/// Diretório da biblioteca ausente.
pub fn selecionar(base_dir: &Path) -> Result<Vec<ItemDeBackup>, String> {
    if !base_dir.is_dir() {
        return Err(format!(
            "diretório da biblioteca não existe: {} — nada para listar",
            base_dir.display()
        ));
    }
    let mut itens = Vec::new();

    // Texto de cada obra: o bundle inteiro (meta, cho, musicxml, tabs).
    // Ordena as pastas para os rótulos de hash e a ordem serem determinísticos.
    let mut rotulos_por_hash: HashMap<String, String> = HashMap::new();
    let mut obras: Vec<(String, PathBuf)> = Vec::new();
    if let Ok(entradas) = std::fs::read_dir(base_dir) {
        for entrada in entradas.filter_map(Result::ok) {
            let caminho = entrada.path();
            if !caminho.is_dir() {
                continue;
            }
            let nome_dir = entrada.file_name().to_string_lossy().into_owned();
            if nome_dir == "setlists" || nome_dir == "stems" {
                continue;
            }
            if !caminho.join("meta.json").is_file() && !caminho.join("song.cho").is_file() {
                continue;
            }
            obras.push((nome_dir, caminho));
        }
    }
    obras.sort_by(|a, b| a.0.cmp(&b.0));
    for (nome_dir, caminho) in obras {
        let bundle = notation_bundle::bundle_store::load_bundle(&caminho).ok();
        let gravacao = bundle.as_ref().and_then(|b| b.versao().gravacao());
        let origem = gravacao
            .map(|g| Path::new(g.caminho()))
            .filter(|p| p.is_file());
        let (tag_titulo, tag_artista) = origem.map(tags_do_audio).unwrap_or((None, None));
        let titulo_obra = bundle
            .as_ref()
            .and_then(|b| nao_vazio(Some(b.title())))
            .map(str::to_owned)
            .or_else(|| tag_titulo.clone());
        let artista_obra = bundle
            .as_ref()
            .and_then(|b| nao_vazio(b.artist()))
            .map(str::to_owned)
            .or_else(|| {
                bundle
                    .as_ref()
                    .and_then(|b| nao_vazio(b.versao().interprete()))
                    .map(str::to_owned)
            })
            .or_else(|| tag_artista.clone());
        let rotulo_obra = rotulo_humano(titulo_obra.as_deref(), artista_obra.as_deref(), &nome_dir);
        itens.push(ItemDeBackup {
            categoria: "texto".to_owned(),
            nome: rotulo_obra.clone(),
            caminho_relativo: relativo(base_dir, &caminho),
            origem: None,
            bytes: tamanho(&caminho),
        });
        // A gravação (áudio) é **referenciada** pelo meta.json e vive fora da
        // biblioteca (ADR-0025). No backup ela passa a ter lugar próprio:
        // `audio/<obra>/<arquivo>`, e a origem fica registrada para copiar.
        if let Some(gravacao) = gravacao {
            rotulos_por_hash
                .entry(gravacao.hash().to_owned())
                .or_insert_with(|| rotulo_obra.clone());
        }
        if let (Some(gravacao), Some(origem)) = (gravacao, origem) {
            let fallback_audio = origem
                .file_stem()
                .and_then(|n| n.to_str())
                .map(crate::titulo::titulo_do_arquivo)
                .filter(|n| !n.trim().is_empty())
                .unwrap_or_else(|| nome_dir.clone());
            // Para o áudio original, a tag do próprio arquivo vem primeiro; o
            // metadado da obra só cobre o que o arquivo não declara.
            let rotulo_audio = rotulo_humano(
                tag_titulo.as_deref().or(titulo_obra.as_deref()),
                tag_artista.as_deref().or(artista_obra.as_deref()),
                &fallback_audio,
            );
            let (rel, fonte) = match origem.strip_prefix(base_dir) {
                Ok(dentro) => (dentro.to_string_lossy().replace('\\', "/"), None),
                Err(_) => {
                    let arquivo = origem
                        .file_name()
                        .map(|n| n.to_string_lossy().into_owned())
                        .unwrap_or_else(|| format!("{nome_dir}.audio"));
                    (
                        format!("audio/{nome_dir}/{arquivo}"),
                        Some(gravacao.caminho().to_owned()),
                    )
                }
            };
            // Duas músicas com a mesma gravação dentro da biblioteca: um arquivo, uma linha.
            if fonte.is_none() && itens.iter().any(|i| i.caminho_relativo == rel) {
                continue;
            }
            itens.push(ItemDeBackup {
                categoria: "audio".to_owned(),
                nome: rotulo_audio,
                caminho_relativo: rel,
                origem: fonte,
                bytes: std::fs::metadata(origem).map(|m| m.len()).unwrap_or(0),
            });
        }
    }

    // Agenda: um arquivo por evento.
    let setlists = base_dir.join("setlists");
    if setlists.is_dir() {
        for entrada in std::fs::read_dir(&setlists)
            .into_iter()
            .flatten()
            .filter_map(Result::ok)
        {
            let caminho = entrada.path();
            if !matches!(
                caminho.extension().and_then(|e| e.to_str()),
                Some("json" | "revs")
            ) {
                continue;
            }
            itens.push(ItemDeBackup {
                categoria: "agenda".to_owned(),
                nome: entrada.file_name().to_string_lossy().into_owned(),
                caminho_relativo: relativo(base_dir, &caminho),
                origem: None,
                bytes: tamanho(&caminho),
            });
        }
    }

    // Pessoas e formações. Arquivo ilegível **aparece** no catálogo: desmarcado, o resto
    // do backup sai; marcado, `criar` diz o que houve em vez de deixar de fora calado.
    let comunidade = base_dir.join(comunidade::ARQUIVO);
    if comunidade.is_file() {
        let (nome, bytes) = match comunidade::para_backup(base_dir) {
            Ok(None) => (None, 0),
            Ok(Some(conteudo)) => (
                Some(comunidade::nomes(&comunidade::ler_do_backup(&conteudo)?)),
                conteudo.len() as u64,
            ),
            Err(_) => (Some(comunidade::ARQUIVO.to_owned()), tamanho(&comunidade)),
        };
        if let Some(nome) = nome {
            itens.push(ItemDeBackup {
                categoria: "pessoas".to_owned(),
                nome,
                caminho_relativo: comunidade::ARQUIVO.to_owned(),
                origem: None,
                bytes,
            });
        }
    }

    // Stems: uma pasta por hash do áudio (compartilhada entre versões).
    let stems = base_dir.join("stems");
    if stems.is_dir() {
        for entrada in std::fs::read_dir(&stems)
            .into_iter()
            .flatten()
            .filter_map(Result::ok)
        {
            let caminho = entrada.path();
            if !caminho.is_dir() {
                continue;
            }
            let hash = entrada.file_name().to_string_lossy().into_owned();
            let nome = rotulos_por_hash
                .get(&hash)
                .cloned()
                .or_else(|| nome_do_audio_da_analise(base_dir, &hash))
                .unwrap_or_else(|| hash.clone());
            itens.push(ItemDeBackup {
                categoria: "stem".to_owned(),
                nome,
                caminho_relativo: relativo(base_dir, &caminho),
                origem: None,
                bytes: tamanho(&caminho),
            });
        }
    }

    itens.sort_by(|a, b| {
        a.categoria
            .cmp(&b.categoria)
            .then_with(|| a.nome.cmp(&b.nome))
    });
    Ok(itens)
}

/// Soma o que está marcado — o "total estimado antes de gerar" da ADR.
#[must_use]
pub fn total_dos(itens: &[ItemDeBackup], marcados: &[String]) -> u64 {
    itens
        .iter()
        .filter(|i| marcados.iter().any(|m| m == &i.caminho_relativo))
        .map(|i| i.bytes)
        .sum()
}

/// A biblioteca de fixture usada nos testes e pelo catálogo: layout real.
pub fn caminho_da_obra(base: &Path, id: &str, arquivo: &str) -> PathBuf {
    base.join(id).join(arquivo)
}

#[cfg(test)]
mod tests {
    use super::*;

    struct Scratch(PathBuf);

    impl Scratch {
        fn novo(nome: &str) -> Self {
            let base =
                std::env::temp_dir().join(format!("kentron-backup-{}-{nome}", std::process::id()));
            let _ = std::fs::remove_dir_all(&base);
            std::fs::create_dir_all(&base).expect("scratch");
            Self(base)
        }
    }

    impl Drop for Scratch {
        fn drop(&mut self) {
            let _ = std::fs::remove_dir_all(&self.0);
        }
    }

    fn escrever(caminho: &Path, bytes: usize) {
        std::fs::create_dir_all(caminho.parent().expect("pai")).expect("dir");
        std::fs::write(caminho, vec![b'x'; bytes]).expect("arquivo");
    }
    #[test]
    fn pasta_temporaria_de_conferencia_nao_e_previsivel() {
        let a = pasta_temporaria_de_conferencia().expect("entropia");
        let b = pasta_temporaria_de_conferencia().expect("entropia");
        assert_ne!(a, b, "duas conferências não podem compartilhar a pasta");
        let nome = a.file_name().and_then(|n| n.to_str()).expect("nome");
        assert!(nome.starts_with("kentron-confere-"));
        let sufixo = &nome["kentron-confere-".len()..];
        assert_eq!(sufixo.len(), 32, "16 bytes em hex");
        assert!(sufixo.chars().all(|c| c.is_ascii_hexdigit()));
        assert_eq!(a.parent(), Some(std::env::temp_dir().as_path()));
    }

    fn biblioteca(base: &Path) {
        escrever(&base.join("library.json"), 10);
        escrever(&base.join("obra-a").join("meta.json"), 5);
        escrever(&base.join("obra-a").join("song.cho"), 20);
        escrever(&base.join("obra-a").join("score.musicxml"), 30);
        escrever(&base.join("setlists").join("culto.json"), 15);
        escrever(&base.join("stems").join("hash1").join("drums.wav"), 100);
        escrever(&base.join("stems").join("hash1").join("bass.wav"), 50);
    }

    #[test]
    fn lista_texto_agenda_e_stem_com_tamanho() {
        let s = Scratch::novo("catalogo");
        biblioteca(&s.0);
        // O histórico do evento (ADR-0043) mora em setlists/<id>.revs e o
        // catálogo do Backup o leva junto como agenda.
        escrever(&s.0.join("setlists").join("culto.revs"), 40);
        let itens = selecionar(&s.0).expect("catálogo");
        let achar = |cat: &str, nome: &str| {
            itens
                .iter()
                .find(|i| i.categoria == cat && i.nome == nome)
                .unwrap_or_else(|| panic!("faltou {cat}/{nome}: {itens:?}"))
        };
        assert_eq!(achar("texto", "obra-a").bytes, 55, "meta+cho+musicxml");
        assert_eq!(achar("agenda", "culto.json").bytes, 15);
        assert_eq!(achar("agenda", "culto.revs").bytes, 40);
        assert_eq!(achar("stem", "hash1").bytes, 150, "soma dos dois stems");
    }

    #[test]
    fn diretorio_ausente_e_erro_e_vazio_nao() {
        assert!(selecionar(Path::new("/nao/existe/kentron")).is_err());
        let vazio = Scratch::novo("vazio");
        assert_eq!(selecionar(&vazio.0).expect("vazio"), Vec::new());
    }

    #[test]
    fn total_dos_marcados_e_a_soma_do_recorte() {
        let s = Scratch::novo("total");
        biblioteca(&s.0);
        let itens = selecionar(&s.0).expect("catálogo");
        let total = total_dos(
            &itens,
            &["obra-a".to_owned(), "setlists/culto.json".to_owned()],
        );
        assert_eq!(total, 70, "obra 55 + agenda 15");
    }
}

// ─────────────────────────────────────────────── geração do arquivo (passo 2)

use std::io::{Read, Write};

use serde::Deserialize;
use zip::write::SimpleFileOptions;
use zip::{CompressionMethod, ZipArchive, ZipWriter};

/// Versão do esquema do **manifesto** — sobe quando o formato mudar.
pub const ESQUEMA: u32 = 1;

/// Uma entrada do manifesto: o que foi incluído, com o hash do conteúdo.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct EntradaDoManifesto {
    pub caminho: String,
    pub bytes: u64,
    pub sha256: String,
    /// `deflate` · `store` — como o arquivo foi gravado.
    pub metodo: String,
}

/// O manifesto do backup. É o que a restauração lê **antes** de escrever.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Manifesto {
    pub esquema: u32,
    pub criado_em: String,
    pub programa: String,
    pub itens: Vec<EntradaDoManifesto>,
}

/// Áudio PCM e o que já é comprimido vão **sem compressão**: deflate tira 5–15%
/// do PCM e custa minutos de CPU por GB (ADR-0034, emenda de formato).
fn metodo_de(nome: &str) -> CompressionMethod {
    let minusculo = nome.to_ascii_lowercase();
    let comprimido = minusculo.ends_with(".mp3")
        || minusculo.ends_with(".m4a")
        || minusculo.ends_with(".ogg")
        || minusculo.ends_with(".opus")
        || minusculo.ends_with(".flac")
        || minusculo.ends_with(".onnx")
        || minusculo.ends_with(".wav");
    if comprimido {
        CompressionMethod::Stored
    } else {
        CompressionMethod::Deflated
    }
}

/// Os arquivos de um item do catálogo (um arquivo ou a árvore de um diretório).
fn arquivos_de(base: &Path, item: &ItemDeBackup) -> Vec<PathBuf> {
    let raiz = base.join(&item.caminho_relativo);
    if raiz.is_file() {
        return vec![raiz];
    }
    let mut saida = Vec::new();
    fn andar(dir: &Path, saida: &mut Vec<PathBuf>) {
        if let Ok(entradas) = std::fs::read_dir(dir) {
            for e in entradas.filter_map(Result::ok) {
                let caminho = e.path();
                if caminho.is_dir() {
                    andar(&caminho, saida);
                } else {
                    saida.push(caminho);
                }
            }
        }
    }
    andar(&raiz, &mut saida);
    saida.sort();
    saida
}

fn sha256_de(caminho: &Path) -> Result<String, String> {
    mir_engine::hash::hash_arquivo(caminho)
}

fn sha256_dos_bytes(bytes: &[u8]) -> String {
    format!("{:x}", Sha256::digest(bytes))
}

/// De onde sai o conteúdo de uma entrada do ZIP: um arquivo do disco, ou bytes montados
/// na hora (as pessoas, que não vão como estão no disco).
enum Fonte {
    Arquivo(PathBuf),
    Gerada(Vec<u8>),
}

/// Cria o backup **do recorte** em `destino`.
///
/// `marcados` são os `caminho_relativo` do catálogo ([`selecionar`]). O
/// `manifest.json` entra **primeiro** no ZIP e leva o hash de cada arquivo — é o
/// que permite a restauração conferir o que recebeu.
///
/// # Errors
///
/// Diretório ausente, item marcado que não existe, ou falha de escrita.
pub fn criar(base_dir: &Path, destino: &Path, marcados: &[String]) -> Result<Manifesto, String> {
    let itens = selecionar(base_dir)?;
    let escolhidos: Vec<&ItemDeBackup> = itens
        .iter()
        .filter(|i| marcados.iter().any(|m| m == &i.caminho_relativo))
        .collect();
    if escolhidos.is_empty() {
        return Err("nenhum item marcado — o backup sairia vazio".to_owned());
    }

    let mut entradas: Vec<(String, Fonte)> = Vec::new();
    // Duas músicas podem apontar para a mesma gravação dentro da biblioteca: o arquivo
    // entra uma vez só (nome repetido no ZIP derrubava o backup inteiro).
    let mut nomes = std::collections::HashSet::new();
    let mut incluir = |nome: String, fonte: Fonte| {
        if nomes.insert(nome.clone()) {
            entradas.push((nome, fonte));
        }
    };
    for item in &escolhidos {
        if item.caminho_relativo == comunidade::ARQUIVO {
            if let Some(conteudo) = comunidade::para_backup(base_dir)? {
                incluir(item.caminho_relativo.clone(), Fonte::Gerada(conteudo));
            }
            continue;
        }
        // Áudio referenciado: um arquivo, arquivado em `audio/<obra>/<arquivo>`
        // (o nome já está em `caminho_relativo`) e lido da **origem** no disco.
        if let Some(origem) = item.origem.as_deref() {
            let origem = PathBuf::from(origem);
            if !origem.is_file() {
                return Err(format!(
                    "áudio marcado não existe mais: {} — desmarque ou relocalize",
                    origem.display()
                ));
            }
            incluir(item.caminho_relativo.clone(), Fonte::Arquivo(origem));
            continue;
        }
        for arquivo in arquivos_de(base_dir, item) {
            let nome = arquivo
                .strip_prefix(base_dir)
                .map_err(|_| format!("fora da biblioteca: {}", arquivo.display()))?
                .to_string_lossy()
                .replace('\\', "/");
            incluir(nome, Fonte::Arquivo(arquivo));
        }
    }
    let mut manifesto = Manifesto {
        esquema: ESQUEMA,
        criado_em: "1970-01-01T00:00:00Z".to_owned(),
        programa: format!("kentron_ffi {}", env!("CARGO_PKG_VERSION")),
        itens: Vec::new(),
    };
    for (nome, fonte) in &entradas {
        let (bytes, sha256) = match fonte {
            Fonte::Arquivo(arquivo) => (
                std::fs::metadata(arquivo).map(|m| m.len()).unwrap_or(0),
                sha256_de(arquivo)?,
            ),
            Fonte::Gerada(conteudo) => (conteudo.len() as u64, sha256_dos_bytes(conteudo)),
        };
        manifesto.itens.push(EntradaDoManifesto {
            caminho: nome.clone(),
            bytes,
            sha256,
            metodo: if metodo_de(nome) == CompressionMethod::Stored {
                "store".to_owned()
            } else {
                "deflate".to_owned()
            },
        });
    }
    manifesto.criado_em = agora_utc();

    let arquivo_saida =
        std::fs::File::create(destino).map_err(|e| format!("{}: {e}", destino.display()))?;
    let mut zip = ZipWriter::new(arquivo_saida);

    let json = serde_json::to_string_pretty(&manifesto).map_err(|e| format!("manifesto: {e}"))?;
    zip.start_file(
        "manifest.json",
        SimpleFileOptions::default().compression_method(CompressionMethod::Deflated),
    )
    .map_err(|e| format!("manifesto no zip: {e}"))?;
    zip.write_all(json.as_bytes())
        .map_err(|e| format!("manifesto: {e}"))?;

    for (nome, fonte) in &entradas {
        let metodo = metodo_de(nome);
        let arquivo = match fonte {
            Fonte::Arquivo(arquivo) => arquivo,
            Fonte::Gerada(conteudo) => {
                zip.start_file(
                    nome,
                    SimpleFileOptions::default().compression_method(metodo),
                )
                .map_err(|e| format!("{nome}: {e}"))?;
                zip.write_all(conteudo)
                    .map_err(|e| format!("{nome}: {e}"))?;
                continue;
            }
        };
        let opcoes = SimpleFileOptions::default()
            .compression_method(metodo)
            .large_file(
                std::fs::metadata(arquivo).map(|m| m.len()).unwrap_or(0) >= 4 * 1024 * 1024 * 1024,
            );
        zip.start_file(nome, opcoes)
            .map_err(|e| format!("{nome}: {e}"))?;
        let mut entrada =
            std::fs::File::open(arquivo).map_err(|e| format!("{}: {e}", arquivo.display()))?;
        let mut buffer = vec![0u8; 64 * 1024];
        loop {
            let lidos = entrada
                .read(&mut buffer)
                .map_err(|e| format!("{nome}: {e}"))?;
            if lidos == 0 {
                break;
            }
            zip.write_all(&buffer[..lidos])
                .map_err(|e| format!("{nome}: {e}"))?;
        }
    }
    zip.finish().map_err(|e| format!("fechar zip: {e}"))?;
    Ok(manifesto)
}

/// `AAAA-MM-DDTHH:MM:SSZ` sem dependência de crate de data.
pub(crate) fn agora_utc() -> String {
    let agora = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map(|d| d.as_secs())
        .unwrap_or(0);
    let dias = agora / 86_400;
    let segundos = agora % 86_400;
    // Algoritmo civil-from-days (Howard Hinnant), sem tabela de meses.
    let z = dias as i64 + 719_468;
    let era = if z >= 0 { z } else { z - 146_096 } / 146_097;
    let doe = z - era * 146_097;
    let yoe = (doe - doe / 1_460 + doe / 36_524 - doe / 146_096) / 365;
    let mut ano = yoe + era * 400;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let dia = doy - (153 * mp + 2) / 5 + 1;
    let mes = if mp < 10 { mp + 3 } else { mp - 9 };
    if mes <= 2 {
        ano += 1;
    }
    format!(
        "{ano:04}-{mes:02}-{dia:02}T{:02}:{:02}:{:02}Z",
        segundos / 3600,
        (segundos % 3600) / 60,
        segundos % 60
    )
}

// ───────────────────────────────────────────── restauração (passo 3)

use sha2::{Digest, Sha256};

/// Um arquivo que **existe localmente e difere** do backup: a restauração não
/// sobrescreve sem o usuário decidir (ADR-0034, decisão 5 — "conflito pergunta").
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct Conflito {
    pub caminho: String,
    /// Hash do arquivo que está na biblioteca agora.
    pub sha256_local: String,
    /// Hash do arquivo que veio no backup.
    pub sha256_recebido: String,
}

/// Um item restaurável do backup, agrupado como o usuário pensa (obra, evento,
/// stem, áudio) — a restauração parcial marca por item, não por arquivo solto.
///
/// A `chave` é estável e é o que a tela devolve na seleção de `aplicar_selecao`;
/// `caminhos` são todos os arquivos do manifesto que o item leva (para a tela
/// mostrar a contagem e filtrar conflitos).
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct ItemDaRestauracao {
    /// `texto` · `agenda` · `pessoas` · `stem` · `audio` · `outro`.
    pub categoria: String,
    pub chave: String,
    pub nome: String,
    pub caminhos: Vec<String>,
    pub bytes: u64,
}

/// Identidade (categoria, chave, nome técnico de fallback) de um caminho do
/// manifesto. O nome humano é preenchido depois lendo o ZIP (título da obra,
/// nome do evento).
fn identidade_do_item(caminho: &str) -> (String, String, String) {
    if caminho == comunidade::ARQUIVO {
        let pessoas = || "pessoas".to_owned();
        return (pessoas(), pessoas(), caminho.to_owned());
    }
    if let Some(obra) = obra_de(caminho) {
        return ("texto".to_owned(), format!("obra:{obra}"), obra.to_owned());
    }
    if let Some(resto) = caminho.strip_prefix("setlists/") {
        let arquivo = resto.split('/').next().unwrap_or(resto);
        let evento = arquivo.rsplit_once('.').map_or(arquivo, |(stem, _)| stem);
        return (
            "agenda".to_owned(),
            format!("agenda:{evento}"),
            evento.to_owned(),
        );
    }
    if let Some(resto) = caminho.strip_prefix("stems/") {
        let hash = resto.split('/').next().unwrap_or(resto);
        return ("stem".to_owned(), format!("stem:{hash}"), hash.to_owned());
    }
    if let Some(resto) = caminho.strip_prefix("audio/") {
        let obra = resto.split('/').next().unwrap_or(resto);
        return ("audio".to_owned(), format!("audio:{obra}"), obra.to_owned());
    }
    (
        "outro".to_owned(),
        format!("arquivo:{caminho}"),
        caminho.to_owned(),
    )
}

fn ordem_da_categoria(categoria: &str) -> u8 {
    match categoria {
        "texto" => 0,
        "agenda" => 1,
        "pessoas" => 2,
        "stem" => 3,
        "audio" => 4,
        _ => 5,
    }
}

/// Lê um texto pequeno de uma entrada do ZIP sem carregar um arquivo enorme:
/// rótulos (título, nome do evento) nunca precisam de mais que alguns KB.
fn ler_texto_pequeno_do_zip(
    zip: &mut ZipArchive<std::fs::File>,
    nome: &str,
) -> Result<String, String> {
    const LIMITE: u64 = 256 * 1024;
    let entrada = zip.by_name(nome).map_err(|e| format!("{nome}: {e}"))?;
    let mut bytes = Vec::new();
    entrada
        .take(LIMITE)
        .read_to_end(&mut bytes)
        .map_err(|e| format!("{nome}: {e}"))?;
    Ok(String::from_utf8_lossy(&bytes).into_owned())
}

/// As pessoas e formações do ZIP, conferidas. O limite impede que um backup forjado encha
/// a memória: mil pessoas com contato ocupam bem menos de 1 MB.
fn pessoas_do_zip(zip: &mut ZipArchive<std::fs::File>) -> Result<comunidade::Dados, String> {
    const LIMITE: u64 = 8 * 1024 * 1024;
    let nome = comunidade::ARQUIVO;
    let entrada = zip.by_name(nome).map_err(|e| format!("{nome}: {e}"))?;
    let mut bytes = Vec::new();
    entrada
        .take(LIMITE + 1)
        .read_to_end(&mut bytes)
        .map_err(|e| format!("{nome}: {e}"))?;
    if bytes.len() as u64 > LIMITE {
        return Err(format!("{nome}: grande demais para ser a lista de pessoas"));
    }
    comunidade::ler_do_backup(&bytes)
}

/// Monta os itens restauráveis do manifesto, com rótulo humano quando o ZIP
/// permite ler o `song.cho` da obra ou o `setlists/<evento>.json`.
fn itens_da_previa(
    zip: &mut ZipArchive<std::fs::File>,
    manifesto: &Manifesto,
) -> Vec<ItemDaRestauracao> {
    use std::collections::BTreeMap;

    let mut por_chave: BTreeMap<String, ItemDaRestauracao> = BTreeMap::new();
    for entrada in &manifesto.itens {
        let (categoria, chave, nome) = identidade_do_item(&entrada.caminho);
        let item = por_chave
            .entry(chave.clone())
            .or_insert_with(|| ItemDaRestauracao {
                categoria,
                chave,
                nome,
                caminhos: Vec::new(),
                bytes: 0,
            });
        item.caminhos.push(entrada.caminho.clone());
        item.bytes = item.bytes.saturating_add(entrada.bytes);
    }

    let mut rotulos_de_obra: BTreeMap<String, String> = BTreeMap::new();
    for (chave, item) in &por_chave {
        let Some(obra) = chave.strip_prefix("obra:") else {
            continue;
        };
        let alvo = format!("{obra}/song.cho");
        let Some(caminho) = item.caminhos.iter().find(|c| **c == alvo) else {
            continue;
        };
        let Ok(texto) = ler_texto_pequeno_do_zip(zip, caminho) else {
            continue;
        };
        let Ok(song) = notation_bundle::chordpro::ChordProParser::parse(&texto) else {
            continue;
        };
        let titulo = song
            .metadata
            .get("title")
            .map(String::as_str)
            .map(str::trim)
            .filter(|v| !v.is_empty());
        let artista = song
            .metadata
            .get("artist")
            .map(String::as_str)
            .map(str::trim)
            .filter(|v| !v.is_empty());
        rotulos_de_obra.insert(obra.to_owned(), rotulo_humano(titulo, artista, obra));
    }

    for (chave, item) in &mut por_chave {
        if let Some(obra) = chave.strip_prefix("obra:") {
            if let Some(rotulo) = rotulos_de_obra.get(obra) {
                item.nome.clone_from(rotulo);
            }
            continue;
        }
        if let Some(obra) = chave.strip_prefix("audio:") {
            if let Some(rotulo) = rotulos_de_obra.get(obra) {
                item.nome.clone_from(rotulo);
            }
            continue;
        }
        if item.categoria == "pessoas" {
            if let Ok(dados) = pessoas_do_zip(zip) {
                item.nome = comunidade::nomes(&dados);
            }
            continue;
        }
        if let Some(evento) = chave.strip_prefix("agenda:") {
            let alvo = format!("setlists/{evento}.json");
            let Some(caminho) = item.caminhos.iter().find(|c| **c == alvo) else {
                continue;
            };
            let Ok(texto) = ler_texto_pequeno_do_zip(zip, caminho) else {
                continue;
            };
            let Ok(json) = serde_json::from_str::<serde_json::Value>(&texto) else {
                continue;
            };
            let nome = json
                .get("name")
                .or_else(|| json.get("nome"))
                .and_then(|v| v.as_str())
                .map(str::trim)
                .filter(|n| !n.is_empty());
            if let Some(nome) = nome {
                item.nome = nome.to_owned();
            }
        }
    }

    let mut itens: Vec<ItemDaRestauracao> = por_chave.into_values().collect();
    itens.sort_by(|a, b| {
        ordem_da_categoria(&a.categoria)
            .cmp(&ordem_da_categoria(&b.categoria))
            .then_with(|| a.nome.cmp(&b.nome))
            .then_with(|| a.chave.cmp(&b.chave))
    });
    itens
}

/// O que a restauração faria — a tela mostra isto **antes** de aplicar.
///
/// `corrompidos` são entradas cujo conteúdo não confere com o hash do manifesto:
/// um backup danificado. A aplicação **falha** se houver qualquer uma (nada de
/// restaurar meia biblioteca em silêncio).
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct PreviaDaRestauracao {
    pub total: usize,
    /// Os itens restauráveis do backup (obra, evento, stem, áudio), para a
    /// restauração parcial escolher o recorte antes de aplicar.
    pub itens: Vec<ItemDaRestauracao>,
    /// Não existem na biblioteca — entram sem perguntar.
    pub novos: Vec<String>,
    /// Já são idênticos — nem são reescritos.
    pub iguais: Vec<String>,
    /// Existem e diferem — **perguntar** antes de substituir.
    pub conflitos: Vec<Conflito>,
    /// O conteúdo no ZIP não bate com o hash do manifesto.
    pub corrompidos: Vec<String>,
    /// Obras que o app **não abriria** se o backup fosse aplicado agora, sem trocar nenhum
    /// conflito (ADR-0040, N-22): a restauração não as escreve e diz quais são. Fica vazio
    /// quando há arquivo corrompido (a conferência de abertura precisa de arquivos bons).
    pub obras_recusadas: Vec<ObraRecusada>,
}

impl PreviaDaRestauracao {
    /// `true` quando o backup pode ser aplicado: nada corrompido.
    #[must_use]
    pub fn pode_aplicar(&self) -> bool {
        self.corrompidos.is_empty()
    }
}

/// O que a aplicação fez — o relatório para a tela.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct ResultadoDaRestauracao {
    pub escritos: Vec<String>,
    /// Conflitos que o usuário escolheu manter locais.
    pub mantidos: Vec<String>,
    pub iguais: usize,
    /// Obras cuja gravação foi **religada** ao áudio restaurado.
    pub religados: Vec<String>,
    /// Obras com áudio restaurado que **não** puderam ser religadas (a gravação
    /// continua apontando para o caminho antigo); a tela diz quais.
    pub nao_religados: Vec<String>,
    /// Obras do backup que **não foram restauradas** porque, com o que o backup traz e o
    /// que o aparelho já tem, o app não conseguiria abri-las (ADR-0040, N-22). Nada
    /// delas foi escrito; o resto do backup foi.
    pub recusadas: Vec<ObraRecusada>,
    /// As obras que entraram no `library.json` agora (ADR-0040, N-23): a restauração
    /// recria o índice, que o backup não leva.
    pub indexadas: Vec<String>,
    /// Obras restauradas que, depois de escritas, **não abriram** e por isso ficaram
    /// de fora do índice: os arquivos ficam no disco, e a biblioteca segue abrindo.
    pub fora_do_indice: Vec<ObraRecusada>,
}

/// Uma obra que o app não abriria, e por quê.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct ObraRecusada {
    pub obra: String,
    /// O que o núcleo disse ao tentar abri-la.
    pub motivo: String,
}

/// Normaliza o caminho do manifesto e **recusa o que sairia da biblioteca**.
///
/// O ZIP é entrada não confiável: `../` ou caminho absoluto viraria escrita fora
/// do diretório do usuário. A recusa é erro, não aviso — o backup é rejeitado.
pub(crate) fn caminho_seguro(nome: &str) -> Result<PathBuf, String> {
    use std::path::Component;
    let caminho = Path::new(nome);
    if caminho.is_absolute() {
        return Err(format!("caminho absoluto no backup: {nome}"));
    }
    for componente in caminho.components() {
        match componente {
            Component::Normal(_) | Component::CurDir => {}
            _ => return Err(format!("caminho suspeito no backup: {nome}")),
        }
    }
    Ok(caminho.to_path_buf())
}

/// Recusa o arquivo **solto na raiz** do backup que não seja o das pessoas.
///
/// Tudo o mais que o app põe no ZIP mora numa pasta (`<obra>/`, `setlists/`, `stems/`,
/// `audio/`). Um solto poderia ser o índice da biblioteca, ou as pessoas com outra
/// grafia (`./comunidade.json`, `COMUNIDADE.JSON`), que seria gravado sem passar por
/// [`comunidade::restaurar_do_backup`] e traria vínculos de aparelho.
///
/// Recusa também a pasta das obras removidas: o app a apaga ao abrir, e uma obra
/// restaurada ali ficaria no índice sem existir.
fn recusar_fora_do_lugar(nome: &str) -> Result<(), String> {
    let mut partes = Path::new(nome).components().filter_map(|c| match c {
        std::path::Component::Normal(parte) => Some(parte.to_string_lossy()),
        _ => None,
    });
    let pasta = partes.next();
    if partes.next().is_none() && nome != comunidade::ARQUIVO {
        return Err(format!("arquivo solto no backup: {nome}"));
    }
    if pasta.is_some_and(|p| crate::bridge::e_a_pasta_das_removidas(&p)) {
        return Err(format!("caminho suspeito no backup: {nome}"));
    }
    Ok(())
}

/// Lê o `manifest.json` do ZIP e confere o esquema.
///
/// # Errors
///
/// ZIP ilegível, sem manifesto, manifesto inválido ou de esquema mais novo.
pub fn ler_manifesto(arquivo: &Path) -> Result<Manifesto, String> {
    let f = std::fs::File::open(arquivo).map_err(|e| format!("{}: {e}", arquivo.display()))?;
    let mut zip =
        ZipArchive::new(f).map_err(|e| format!("{}: não é um backup: {e}", arquivo.display()))?;
    let mut entrada = zip.by_name("manifest.json").map_err(|_| {
        format!(
            "{}: sem manifest.json — não é um backup do Kentron",
            arquivo.display()
        )
    })?;
    let mut texto = String::new();
    entrada
        .read_to_string(&mut texto)
        .map_err(|e| format!("manifesto: {e}"))?;
    let manifesto: Manifesto =
        serde_json::from_str(&texto).map_err(|e| format!("manifesto inválido: {e}"))?;
    if manifesto.esquema > ESQUEMA {
        return Err(format!(
            "backup de esquema {} — este app entende até {ESQUEMA}",
            manifesto.esquema
        ));
    }
    Ok(manifesto)
}

/// O sha256 **e o tamanho** do conteúdo de uma entrada do ZIP, sem extrair para
/// disco.
///
/// O tamanho declarado no manifesto é conferido junto: um ZIP que expande mais
/// do que declarou é lixo (ou bomba) e não pode ser restaurado.
fn sha256_da_entrada(
    zip: &mut ZipArchive<std::fs::File>,
    nome: &str,
) -> Result<(String, u64), String> {
    let mut entrada = zip.by_name(nome).map_err(|e| format!("{nome}: {e}"))?;
    let mut hasher = Sha256::new();
    let mut total = 0u64;
    let mut bloco = vec![0u8; 64 * 1024];
    loop {
        let lidos = entrada
            .read(&mut bloco)
            .map_err(|e| format!("{nome}: {e}"))?;
        if lidos == 0 {
            break;
        }
        total += lidos as u64;
        hasher.update(&bloco[..lidos]);
    }
    Ok((format!("{:x}", hasher.finalize()), total))
}

/// Confere o backup **contra a biblioteca** sem escrever nada.
///
/// `base_dir` pode não existir (restauração num aparelho novo): nesse caso tudo é
/// `novo`. Um arquivo local ilegível conta como **conflito** — melhor perguntar do
/// que presumir que é igual.
///
/// # Errors
///
/// ZIP ilegível/sem manifesto, esquema novo demais, ou caminho suspeito.
pub fn conferir(base_dir: &Path, arquivo: &Path) -> Result<PreviaDaRestauracao, String> {
    let manifesto = ler_manifesto(arquivo)?;
    let f = std::fs::File::open(arquivo).map_err(|e| format!("{}: {e}", arquivo.display()))?;
    let mut zip = ZipArchive::new(f).map_err(|e| format!("{}: {e}", arquivo.display()))?;

    let mut previa = PreviaDaRestauracao {
        total: manifesto.itens.len(),
        itens: Vec::new(),
        novos: Vec::new(),
        iguais: Vec::new(),
        conflitos: Vec::new(),
        corrompidos: Vec::new(),
        obras_recusadas: Vec::new(),
    };

    for entrada in &manifesto.itens {
        caminho_seguro(&entrada.caminho)?;
        recusar_fora_do_lugar(&entrada.caminho)?;
        let (recebido, tamanho_recebido) = match sha256_da_entrada(&mut zip, &entrada.caminho) {
            Ok(par) => par,
            Err(_) => {
                previa.corrompidos.push(entrada.caminho.clone());
                continue;
            }
        };
        if recebido != entrada.sha256 || tamanho_recebido != entrada.bytes {
            previa.corrompidos.push(entrada.caminho.clone());
            continue;
        }
        let destino = base_dir.join(&entrada.caminho);
        if entrada.caminho == comunidade::ARQUIVO {
            if pessoas_do_zip(&mut zip).is_err() {
                previa.corrompidos.push(entrada.caminho.clone());
                continue;
            }
            // O arquivo daqui tem os vínculos de aparelho, que o backup não leva: a
            // comparação é com o que o backup **levaria** daqui.
            let local = match comunidade::para_backup(base_dir) {
                Ok(None) => {
                    previa.novos.push(entrada.caminho.clone());
                    continue;
                }
                Ok(Some(conteudo)) => sha256_dos_bytes(&conteudo),
                Err(_) => "ilegível".to_owned(),
            };
            if local == entrada.sha256 {
                previa.iguais.push(entrada.caminho.clone());
            } else {
                previa.conflitos.push(Conflito {
                    caminho: entrada.caminho.clone(),
                    sha256_local: local,
                    sha256_recebido: entrada.sha256.clone(),
                });
            }
            continue;
        }
        if !destino.is_file() {
            previa.novos.push(entrada.caminho.clone());
            continue;
        }
        match mir_engine::hash::hash_arquivo(&destino) {
            Ok(local) if local == entrada.sha256 => previa.iguais.push(entrada.caminho.clone()),
            Ok(local) => previa.conflitos.push(Conflito {
                caminho: entrada.caminho.clone(),
                sha256_local: local,
                sha256_recebido: entrada.sha256.clone(),
            }),
            Err(_) => previa.conflitos.push(Conflito {
                caminho: entrada.caminho.clone(),
                sha256_local: "ilegível".to_owned(),
                sha256_recebido: entrada.sha256.clone(),
            }),
        }
    }
    previa.itens = itens_da_previa(&mut zip, &manifesto);
    if previa.corrompidos.is_empty() {
        // Sem decisão nenhuma do usuário: só o que entra sozinho (o que o aparelho não tem).
        previa.obras_recusadas =
            obras_que_nao_abririam(base_dir, &mut zip, &manifesto, &previa, &|caminho| {
                previa.novos.iter().any(|n| n == caminho)
            })?;
    }
    Ok(previa)
}

/// As obras que a restauração tocaria e que o app **não abriria** depois: cada uma é
/// conferida **como vai ficar** (o que o aparelho já tem, com o que vai ser escrito por
/// cima), numa pasta temporária, antes de qualquer escrita. Um backup de outra pessoa pode
/// trazer uma obra que o núcleo recusa, e como a biblioteca é lida de uma vez, uma só
/// derrubaria a leitura de todas (ADR-0040, N-22).
fn obras_que_nao_abririam(
    base_dir: &Path,
    zip: &mut ZipArchive<std::fs::File>,
    manifesto: &Manifesto,
    previa: &PreviaDaRestauracao,
    escrever: &dyn Fn(&str) -> bool,
) -> Result<Vec<ObraRecusada>, String> {
    let mut a_escrever: std::collections::BTreeMap<&str, Vec<&EntradaDoManifesto>> =
        std::collections::BTreeMap::new();
    for entrada in &manifesto.itens {
        if previa.iguais.iter().any(|i| i == &entrada.caminho) || !escrever(&entrada.caminho) {
            continue;
        }
        if let Some(obra) = obra_de(&entrada.caminho) {
            a_escrever.entry(obra).or_default().push(entrada);
        }
    }
    let mut recusadas = Vec::new();
    for (obra, entradas) in &a_escrever {
        if let Err(motivo) = a_obra_abriria(base_dir, zip, obra, entradas) {
            recusadas.push(ObraRecusada {
                obra: (*obra).to_owned(),
                motivo,
            });
        }
    }
    Ok(recusadas)
}

/// Extrai uma entrada conferindo o hash **durante a escrita**.
///
/// Conteúdo que não bate é descartado e vira erro: um arquivo danificado no disco
/// é pior que a ausência dele.
fn extrair_verificado(
    zip: &mut ZipArchive<std::fs::File>,
    entrada: &EntradaDoManifesto,
    destino: &Path,
) -> Result<(), String> {
    let mut origem = zip
        .by_name(&entrada.caminho)
        .map_err(|e| format!("{}: {e}", entrada.caminho))?;
    if let Some(pai) = destino.parent() {
        std::fs::create_dir_all(pai).map_err(|e| format!("{}: {e}", pai.display()))?;
    }
    let mut saida =
        std::fs::File::create(destino).map_err(|e| format!("{}: {e}", destino.display()))?;
    let mut hasher = Sha256::new();
    let mut escritos = 0u64;
    let mut bloco = vec![0u8; 64 * 1024];
    loop {
        let lidos = origem
            .read(&mut bloco)
            .map_err(|e| format!("{}: {e}", entrada.caminho))?;
        if lidos == 0 {
            break;
        }
        escritos += lidos as u64;
        // A entrada pode expandir mais do que o manifesto declarou: parar antes
        // de encher o disco é o limite que o tamanho declarado impõe.
        if escritos > entrada.bytes {
            drop(saida);
            let _ = std::fs::remove_file(destino);
            return Err(format!(
                "{}: expande além do tamanho declarado — arquivo descartado",
                entrada.caminho
            ));
        }
        hasher.update(&bloco[..lidos]);
        saida
            .write_all(&bloco[..lidos])
            .map_err(|e| format!("{}: {e}", destino.display()))?;
    }
    drop(saida);
    let sha = format!("{:x}", hasher.finalize());
    if sha != entrada.sha256 {
        let _ = std::fs::remove_file(destino);
        return Err(format!(
            "{}: hash não confere ao extrair — arquivo descartado",
            entrada.caminho
        ));
    }
    Ok(())
}

/// O que aconteceu ao tentar religar a gravação de uma obra restaurada.
enum Relink {
    /// O `meta.json` agora aponta para o áudio restaurado.
    Feito,
    /// A gravação continua válida no caminho antigo — nada a fazer.
    JaApunta,
    /// Restauramos áudio da obra, mas nenhum arquivo bate com o hash da gravação.
    NaoEncontrado,
    /// A obra restaurada não tem gravação declarada.
    SemGravacao,
}

/// Religa a gravação de uma obra ao áudio que veio no backup.
///
/// Só age quando o caminho antigo **não existe** (aparelho novo): nesse caso,
/// procura em `audio/<obra>/` o arquivo cujo sha256 é o da gravação — a
/// identidade do vínculo é o hash, não o nome (ADR-0025) — e reescreve o
/// `meta.json`. Arquivo com hash diferente **não** é religado.
fn religar_audio(base_dir: &Path, id: &str) -> Result<Relink, String> {
    let dir = base_dir.join(id);
    let bundle =
        notation_bundle::bundle_store::load_bundle(&dir).map_err(|e| format!("{id}: {e}"))?;
    let Some(gravacao) = bundle.versao().gravacao() else {
        return Ok(Relink::SemGravacao);
    };
    if Path::new(gravacao.caminho()).is_file() {
        return Ok(Relink::JaApunta);
    }
    let pasta = base_dir.join("audio").join(id);
    let Ok(entradas) = std::fs::read_dir(&pasta) else {
        return Ok(Relink::NaoEncontrado);
    };
    for entrada in entradas.filter_map(Result::ok) {
        let caminho = entrada.path();
        if !caminho.is_file() {
            continue;
        }
        if mir_engine::hash::hash_arquivo(&caminho)? != gravacao.hash() {
            continue;
        }
        let mut nova =
            notation_bundle::bundle::Gravacao::nova(gravacao.hash(), caminho.to_string_lossy());
        if let Some(rotulo) = gravacao.rotulo() {
            nova = nova.com_rotulo(rotulo);
        }
        let versao = bundle.versao().clone().com_gravacao(nova);
        notation_bundle::bundle_store::save_bundle(&dir, &bundle.com_versao(versao), None)
            .map_err(|e| format!("{id}: {e}"))?;
        return Ok(Relink::Feito);
    }
    Ok(Relink::NaoEncontrado)
}

/// A obra de um caminho do backup **quando ele é um dos arquivos que o histórico de revisões
/// amarra** (ADR-0040): o `meta.json` lista as revisões e diz qual está em uso, o `song.cho` é
/// o texto dela e `revisoes/<hash>.cho` guarda cada texto. Os demais arquivos da obra
/// (partitura, tablaturas) não dependem do histórico.
fn arquivo_do_historico(caminho: &str) -> Option<&str> {
    let (obra, resto) = caminho.split_once('/')?;
    (resto == "meta.json" || resto == "song.cho" || resto.starts_with("revisoes/")).then_some(obra)
}

/// Aplica o backup: escreve os `novos` e os conflitos listados em `substituir`;
/// **mantém** os demais conflitos.
///
/// **Uma obra com histórico de revisões é restaurada inteira.** O conflito é listado por
/// arquivo, mas `meta.json`, `song.cho` e `revisoes/*` de uma obra com histórico (de qualquer
/// um dos lados) só fazem sentido juntos: marcar um deles leva os que diferem dos outros.
/// Medido antes desta regra: substituir só o `meta.json` deixava a obra sem abrir (`song.cho`
/// que não é texto de nenhuma revisão) e, como a biblioteca é lida de uma vez, **a biblioteca
/// inteira deixava de carregar**.
///
/// A biblioteca recebe **só o recorte que veio**: áudio que não está no backup
/// simplesmente não aparece, e a obra fica "sem áudio" — estado válido (ADR-0034,
/// decisão 4).
///
/// # Errors
///
/// Backup corrompido (nada é escrito — a conferência é feita antes), caminho
/// suspeito, ou falha de disco ao escrever.
pub fn aplicar(
    base_dir: &Path,
    arquivo: &Path,
    substituir: &[String],
) -> Result<ResultadoDaRestauracao, String> {
    aplicar_selecao(base_dir, arquivo, None, substituir)
}

/// Aplica o backup **do recorte escolhido**: `selecionar` são as chaves de
/// [`ItemDaRestauracao`] (obra, evento, stem, áudio); `None` restaura todos os
/// itens do arquivo, como [`aplicar`]. Itens fora da seleção nem são tocados
/// nem contam no relatório.
///
/// # Errors
///
/// Backup corrompido (nada é escrito — a conferência é feita antes), seleção
/// vazia ou com chave desconhecida, caminho suspeito, ou falha de disco ao
/// escrever.
pub fn aplicar_selecao(
    base_dir: &Path,
    arquivo: &Path,
    selecionar: Option<&[String]>,
    substituir: &[String],
) -> Result<ResultadoDaRestauracao, String> {
    let previa = conferir(base_dir, arquivo)?;
    if !previa.pode_aplicar() {
        return Err(format!(
            "backup corrompido em {} arquivo(s): {} — nada foi restaurado",
            previa.corrompidos.len(),
            previa.corrompidos.join(", ")
        ));
    }

    let selecao: Option<std::collections::BTreeSet<String>> = match selecionar {
        None => None,
        Some(chaves) => {
            if chaves.is_empty() {
                return Err("nenhum item do backup foi selecionado para restaurar".to_owned());
            }
            let conhecidas: std::collections::BTreeSet<&str> =
                previa.itens.iter().map(|i| i.chave.as_str()).collect();
            if let Some(desconhecida) = chaves
                .iter()
                .map(String::as_str)
                .find(|chave| !conhecidas.contains(chave))
            {
                return Err(format!("item de restauração desconhecido: {desconhecida}"));
            }
            Some(chaves.iter().cloned().collect())
        }
    };
    let caminhos_selecionados: Option<std::collections::BTreeSet<&str>> =
        selecao.as_ref().map(|chaves| {
            previa
                .itens
                .iter()
                .filter(|i| chaves.contains(&i.chave))
                .flat_map(|i| i.caminhos.iter().map(String::as_str))
                .collect()
        });
    let selecionado = |caminho: &str| {
        caminhos_selecionados
            .as_ref()
            .is_none_or(|caminhos| caminhos.contains(caminho))
    };

    let manifesto = ler_manifesto(arquivo)?;
    let f = std::fs::File::open(arquivo).map_err(|e| format!("{}: {e}", arquivo.display()))?;
    let mut zip = ZipArchive::new(f).map_err(|e| format!("{}: {e}", arquivo.display()))?;

    let com_historico = |obra: &str| {
        base_dir.join(obra).join("revisoes").is_dir()
            || manifesto
                .itens
                .iter()
                .any(|i| i.caminho.starts_with(&format!("{obra}/revisoes/")))
    };
    // Só conta o que o manifesto traz: o texto marcado vem da tela e o nome da obra vira caminho
    // na pergunta `com_historico`, que não pode olhar fora da biblioteca.
    let obras_inteiras: std::collections::BTreeSet<&str> = substituir
        .iter()
        .filter(|marcado| manifesto.itens.iter().any(|i| &i.caminho == *marcado))
        .filter_map(|marcado| arquivo_do_historico(marcado))
        .filter(|obra| com_historico(obra))
        .collect();
    let escrever = |caminho: &str| {
        selecionado(caminho)
            && (previa.novos.iter().any(|n| n == caminho)
                || substituir.iter().any(|s| s == caminho)
                || arquivo_do_historico(caminho).is_some_and(|obra| obras_inteiras.contains(obra)))
    };

    // Antes de escrever qualquer coisa: as obras que o app não abriria ficam de fora.
    let recusadas = obras_que_nao_abririam(base_dir, &mut zip, &manifesto, &previa, &escrever)?;

    let mut resultado = ResultadoDaRestauracao {
        escritos: Vec::new(),
        mantidos: Vec::new(),
        iguais: 0,
        religados: Vec::new(),
        nao_religados: Vec::new(),
        recusadas,
        indexadas: Vec::new(),
        fora_do_indice: Vec::new(),
    };

    for entrada in &manifesto.itens {
        if !selecionado(&entrada.caminho) {
            continue;
        }
        if previa.iguais.iter().any(|i| i == &entrada.caminho) {
            resultado.iguais += 1;
            continue;
        }
        if obra_de(&entrada.caminho)
            .is_some_and(|obra| resultado.recusadas.iter().any(|r| r.obra == obra))
        {
            continue;
        }
        if !escrever(&entrada.caminho) {
            resultado.mantidos.push(entrada.caminho.clone());
            continue;
        }
        if entrada.caminho == comunidade::ARQUIVO {
            comunidade::restaurar_do_backup(base_dir, pessoas_do_zip(&mut zip)?)?;
            resultado.escritos.push(entrada.caminho.clone());
            continue;
        }
        let destino = base_dir.join(caminho_seguro(&entrada.caminho)?);
        extrair_verificado(&mut zip, entrada, &destino)?;
        resultado.escritos.push(entrada.caminho.clone());
    }

    // O áudio restaurado fica em `audio/<obra>/`; se a gravação ainda aponta para
    // um caminho que não existe (aparelho novo), religa pelo hash. Olha **todo**
    // áudio do manifesto do recorte escolhido, não só o que foi escrito agora:
    // restaurar o mesmo backup de novo (áudio já igual, `meta.json` em conflito
    // substituído) tem de continuar com o caminho local religado, e não voltar
    // ao caminho de origem.
    let mut obras: Vec<&str> = manifesto
        .itens
        .iter()
        .filter_map(|i| i.caminho.strip_prefix("audio/"))
        .filter_map(|resto| resto.split('/').next())
        .collect();
    obras.sort_unstable();
    obras.dedup();
    for id in obras {
        let do_recorte = selecao.as_ref().is_none_or(|chaves| {
            chaves.contains(&format!("obra:{id}")) || chaves.contains(&format!("audio:{id}"))
        });
        if !do_recorte {
            continue;
        }
        match religar_audio(base_dir, id) {
            Ok(Relink::Feito) => resultado.religados.push(id.to_owned()),
            Ok(Relink::NaoEncontrado) => resultado.nao_religados.push(id.to_owned()),
            Ok(Relink::JaApunta | Relink::SemGravacao) => {}
            Err(_) => resultado.nao_religados.push(id.to_owned()),
        }
    }
    reindexar(base_dir, &mut resultado)?;
    Ok(resultado)
}

/// As pastas da biblioteca que **não** são obras: a agenda, os stems e o áudio do Backup.
const PASTAS_QUE_NAO_SAO_OBRA: [&str; 3] = ["audio", "stems", "setlists"];

/// A obra a que um caminho do backup pertence: a primeira pasta, quando ela é de obra.
fn obra_de(caminho: &str) -> Option<&str> {
    let (pasta, _) = caminho.split_once('/')?;
    (!PASTAS_QUE_NAO_SAO_OBRA.contains(&pasta)).then_some(pasta)
}

/// Uma pasta temporária de conferência com nome **não previsível** (N-28):
/// num diretório temporário compartilhado, pid e contador adivinhariam o
/// caminho. Falha alto se o sistema não der entropia — nunca cai num nome
/// previsível.
fn pasta_temporaria_de_conferencia() -> Result<PathBuf, String> {
    let mut bytes = [0u8; 16];
    getrandom::fill(&mut bytes).map_err(|e| format!("entropia do sistema: {e}"))?;
    let hex: String = bytes.iter().map(|b| format!("{b:02x}")).collect();
    Ok(std::env::temp_dir().join(format!("kentron-confere-{hex}")))
}

/// Copia os arquivos de uma pasta (recursivo), sem seguir ligações simbólicas.
pub(crate) fn copiar_pasta(origem: &Path, destino: &Path) -> Result<(), String> {
    std::fs::create_dir_all(destino).map_err(|e| format!("{}: {e}", destino.display()))?;
    for entrada in std::fs::read_dir(origem)
        .map_err(|e| format!("{}: {e}", origem.display()))?
        .filter_map(Result::ok)
    {
        let tipo = entrada.file_type().map_err(|e| e.to_string())?;
        let alvo = destino.join(entrada.file_name());
        if tipo.is_dir() {
            copiar_pasta(&entrada.path(), &alvo)?;
        } else if tipo.is_file() {
            std::fs::copy(entrada.path(), &alvo)
                .map_err(|e| format!("{}: {e}", entrada.path().display()))?;
        }
    }
    Ok(())
}

/// A obra `obra`, **como ficaria** depois de escrever `entradas` por cima do que o
/// aparelho já tem, abre? É a pergunta que a biblioteca faz ao ser lida, feita numa pasta
/// temporária para não escrever nada antes da resposta.
fn a_obra_abriria(
    base_dir: &Path,
    zip: &mut ZipArchive<std::fs::File>,
    obra: &str,
    entradas: &[&EntradaDoManifesto],
) -> Result<(), String> {
    let temporario = pasta_temporaria_de_conferencia()?;
    let _ = std::fs::remove_dir_all(&temporario);
    let resposta = (|| {
        let local = base_dir.join(obra);
        if local.is_dir() {
            copiar_pasta(&local, &temporario.join(obra))?;
        }
        for entrada in entradas {
            extrair_verificado(
                zip,
                entrada,
                &temporario.join(caminho_seguro(&entrada.caminho)?),
            )?;
        }
        notation_bundle::bundle_store::load_bundle(&temporario.join(obra))
            .map(|_| ())
            .map_err(|e| e.to_string())
    })();
    let _ = std::fs::remove_dir_all(&temporario);
    resposta
}

/// Recria o `library.json` (o backup não o leva, ADR-0040 N-23): o aparelho novo recebe as
/// pastas das obras e precisa do índice para a biblioteca abrir.
///
/// Com índice legível, ele **só ganha** as obras restauradas que abrem. Sem índice (aparelho
/// novo) ou com índice ilegível, é recriado a partir das pastas de obra que abrem. Obra que
/// não abre **não entra** no índice (e é dita em `fora_do_indice`): uma só derrubaria a
/// leitura de todas. Os ids existentes no índice ficam como estão. Depois de qualquer
/// restauração a biblioteca **abre**: se nenhuma obra abriu, o índice fica vazio (estado
/// válido), nunca ausente.
fn reindexar(base_dir: &Path, resultado: &mut ResultadoDaRestauracao) -> Result<(), String> {
    use notation_bundle::bundle::SongId;
    use std::collections::BTreeSet;

    let existentes = notation_bundle::bundle_store::read_library_ids(base_dir).ok();
    let mut candidatas: BTreeSet<String> = resultado
        .escritos
        .iter()
        .filter_map(|c| obra_de(c))
        .map(str::to_owned)
        .collect();
    if existentes.is_none() {
        // Sem índice para somar: todas as pastas de obra que o aparelho tem.
        for entrada in std::fs::read_dir(base_dir)
            .into_iter()
            .flatten()
            .filter_map(Result::ok)
        {
            let nome = entrada.file_name().to_string_lossy().into_owned();
            if entrada.path().join("meta.json").is_file()
                && !PASTAS_QUE_NAO_SAO_OBRA.contains(&nome.as_str())
            {
                candidatas.insert(nome);
            }
        }
    }
    let mut ids: BTreeSet<String> = existentes.clone().unwrap_or_default().into_iter().collect();
    let mut novas = Vec::new();
    for obra in candidatas {
        match notation_bundle::bundle_store::load_bundle(&base_dir.join(&obra)) {
            Ok(_) => {
                if ids.insert(obra.clone()) {
                    novas.push(obra);
                }
            }
            Err(e) => resultado.fora_do_indice.push(ObraRecusada {
                obra,
                motivo: e.to_string(),
            }),
        }
    }
    if existentes.is_some() && novas.is_empty() {
        return Ok(());
    }
    let ids = ids
        .iter()
        .map(|id| SongId::new(id.as_str()).map_err(|e| format!("{id}: {e}")))
        .collect::<Result<Vec<_>, _>>()?;
    notation_bundle::bundle_store::write_library_ids(base_dir, ids)
        .map_err(|e| format!("índice da biblioteca: {e}"))?;
    resultado.indexadas = novas;
    Ok(())
}

#[cfg(test)]
mod testes_do_zip {
    use super::*;

    struct Scratch(PathBuf);
    impl Scratch {
        fn novo(nome: &str) -> Self {
            let base = std::env::temp_dir()
                .join(format!("kentron-backup-zip-{}-{nome}", std::process::id()));
            let _ = std::fs::remove_dir_all(&base);
            std::fs::create_dir_all(&base).expect("scratch");
            Self(base)
        }
    }
    impl Drop for Scratch {
        fn drop(&mut self) {
            let _ = std::fs::remove_dir_all(&self.0);
        }
    }
    fn escrever(caminho: &Path, bytes: usize) {
        std::fs::create_dir_all(caminho.parent().expect("pai")).expect("dir");
        std::fs::write(caminho, vec![b'x'; bytes]).expect("arquivo");
    }

    #[test]
    fn gera_zip_com_manifesto_e_hash_e_metodo_por_arquivo() {
        let s = Scratch::novo("gerar");
        let base = &s.0;
        escrever(&base.join("obra-a").join("song.cho"), 200);
        escrever(&base.join("obra-a").join("meta.json"), 10);
        escrever(&base.join("setlists").join("culto.json"), 20);
        escrever(&base.join("stems").join("h1").join("drums.wav"), 1000);

        let destino = s.0.join("backup.zip");
        let manifesto = criar(
            base,
            &destino,
            &[
                "obra-a".to_owned(),
                "setlists/culto.json".to_owned(),
                "stems/h1".to_owned(),
            ],
        )
        .expect("criar");

        assert_eq!(manifesto.esquema, ESQUEMA);
        assert_eq!(manifesto.itens.len(), 4, "3 arquivos de texto + 1 stem");
        assert!(
            manifesto
                .itens
                .iter()
                .any(|i| i.caminho.ends_with("drums.wav") && i.metodo == "store"),
            "wav tem de ir sem compressão"
        );
        assert!(
            manifesto
                .itens
                .iter()
                .any(|i| i.caminho.ends_with("song.cho") && i.metodo == "deflate"),
            "texto comprime"
        );
        assert!(
            manifesto.itens.iter().all(|i| i.sha256.len() == 64),
            "hash por arquivo"
        );

        // O ZIP abre e contém o manifesto e os arquivos.
        let arquivo = std::fs::File::open(&destino).expect("abrir");
        let mut leitor = zip::ZipArchive::new(arquivo).expect("zip");
        assert!(leitor.by_name("manifest.json").is_ok(), "manifesto no zip");
        assert!(leitor.by_name("obra-a/song.cho").is_ok());
        assert!(leitor.by_name("stems/h1/drums.wav").is_ok());
    }

    #[test]
    fn recorte_vazio_e_erro() {
        let s = Scratch::novo("vazio");
        escrever(&s.0.join("obra-a").join("song.cho"), 10);
        assert!(criar(&s.0, &s.0.join("b.zip"), &[]).is_err());
    }
}

#[cfg(test)]
mod testes_da_restauracao {
    use std::io::Write as _;

    use super::*;

    struct Scratch(PathBuf);

    impl Scratch {
        fn novo(nome: &str) -> Self {
            let base = std::env::temp_dir()
                .join(format!("kentron-restaura-{}-{nome}", std::process::id()));
            let _ = std::fs::remove_dir_all(&base);
            std::fs::create_dir_all(&base).expect("scratch");
            Self(base)
        }
    }

    impl Drop for Scratch {
        fn drop(&mut self) {
            let _ = std::fs::remove_dir_all(&self.0);
        }
    }

    fn escrever(caminho: &Path, dados: &[u8]) {
        std::fs::create_dir_all(caminho.parent().expect("pai")).expect("dir");
        std::fs::write(caminho, dados).expect("arquivo");
    }

    /// Uma obra **de verdade** (que o núcleo abre): a restauração confere isso antes de
    /// escrever, então o fixture não pode ser um arquivo qualquer com nome de obra.
    fn obra_a(base: &Path, tom: &str, letra: &str) {
        use notation_bundle::bundle::{SongBundle, SongId};
        let cifra = format!("{{title: Obra A}}\n{{key: {tom}}}\n\n[Verse]\n[{tom}]{letra}\n");
        let song = notation_bundle::chordpro::ChordProParser::parse(&cifra).expect("cifra");
        let bundle = SongBundle::new(SongId::new("obra-a").expect("id"), song).expect("bundle");
        notation_bundle::bundle_store::save_bundle(&base.join("obra-a"), &bundle, None)
            .expect("grava a obra");
    }

    fn biblioteca(base: &Path) {
        obra_a(base, "G", "letra da obra a");
        escrever(&base.join("setlists").join("culto.json"), b"[]");
        escrever(
            &base.join("stems").join("h1").join("drums.wav"),
            &[7u8; 512],
        );
    }

    /// ZIP escrito à mão: serve para simular backup **danificado** (hash errado,
    /// caminho suspeito, manifesto ausente), que o `criar` nunca produz.
    fn zip_manual(arquivo: &Path, manifesto: Option<&Manifesto>, arquivos: &[(&str, &[u8])]) {
        let f = std::fs::File::create(arquivo).expect("criar zip");
        let mut zip = ZipWriter::new(f);
        if let Some(m) = manifesto {
            zip.start_file("manifest.json", SimpleFileOptions::default())
                .expect("manifesto");
            zip.write_all(serde_json::to_string(m).expect("json").as_bytes())
                .expect("manifesto");
        }
        for (nome, dados) in arquivos {
            zip.start_file(*nome, SimpleFileOptions::default())
                .expect("entrada");
            zip.write_all(dados).expect("entrada");
        }
        zip.finish().expect("fechar");
    }

    fn manifesto_de(caminho: &str, sha: &str) -> Manifesto {
        Manifesto {
            esquema: ESQUEMA,
            criado_em: "2026-12-10T00:00:00Z".to_owned(),
            programa: "teste".to_owned(),
            itens: vec![EntradaDoManifesto {
                caminho: caminho.to_owned(),
                bytes: 3,
                sha256: sha.to_owned(),
                metodo: "store".to_owned(),
            }],
        }
    }

    #[test]
    fn backup_e_restaurado_em_biblioteca_nova() {
        let s = Scratch::novo("nova");
        let origem = s.0.join("origem");
        biblioteca(&origem);
        let zip = s.0.join("backup.zip");
        let manifesto = criar(
            &origem,
            &zip,
            &[
                "obra-a".to_owned(),
                "setlists/culto.json".to_owned(),
                "stems/h1".to_owned(),
            ],
        )
        .expect("criar");

        let destino = s.0.join("aparelho-novo");
        assert!(
            !destino.exists(),
            "restaura num diretório que ainda não existe"
        );
        let previa = conferir(&destino, &zip).expect("conferir");
        assert!(previa.pode_aplicar());
        assert_eq!(previa.total, manifesto.itens.len());
        assert_eq!(previa.novos.len(), manifesto.itens.len());

        let r = aplicar(&destino, &zip, &[]).expect("aplicar");
        assert_eq!(r.escritos.len(), manifesto.itens.len());
        assert!(r.mantidos.is_empty());
        assert_eq!(
            std::fs::read(destino.join("obra-a").join("song.cho")).expect("song"),
            std::fs::read(origem.join("obra-a").join("song.cho")).expect("song de origem")
        );
        assert_eq!(
            std::fs::read(destino.join("stems/h1/drums.wav"))
                .expect("wav")
                .len(),
            512
        );
    }

    #[test]
    fn restaurar_sobre_a_mesma_biblioteca_nao_reescreve() {
        let s = Scratch::novo("mesma");
        let base = s.0.join("b");
        biblioteca(&base);
        let zip = s.0.join("backup.zip");
        let manifesto = criar(&base, &zip, &["obra-a".to_owned()]).expect("criar");

        let previa = conferir(&base, &zip).expect("conferir");
        assert!(previa.novos.is_empty());
        assert!(previa.conflitos.is_empty());
        assert_eq!(previa.iguais.len(), manifesto.itens.len());

        let r = aplicar(&base, &zip, &[]).expect("aplicar");
        assert!(r.escritos.is_empty(), "nada a reescrever");
        assert_eq!(r.iguais, manifesto.itens.len());
    }

    #[test]
    fn conflito_pergunta_e_so_substitui_quando_marcado() {
        let s = Scratch::novo("conflito");
        let base = s.0.join("b");
        biblioteca(&base);
        let zip = s.0.join("backup.zip");
        criar(&base, &zip, &["obra-a".to_owned()]).expect("criar");
        let do_backup = std::fs::read(base.join("obra-a/song.cho")).expect("song do backup");

        // O usuário editou a cifra depois do backup: existe e difere.
        obra_a(&base, "G", "letra nova e maior");
        let editada = std::fs::read(base.join("obra-a/song.cho")).expect("song editada");
        let previa = conferir(&base, &zip).expect("conferir");
        assert_eq!(previa.conflitos.len(), 1, "{previa:?}");
        assert_eq!(previa.conflitos[0].caminho, "obra-a/song.cho");

        let r = aplicar(&base, &zip, &[]).expect("manter");
        assert_eq!(r.mantidos, vec!["obra-a/song.cho".to_owned()]);
        assert_eq!(
            std::fs::read(base.join("obra-a/song.cho")).expect("local"),
            editada,
            "sem decisão, a local é preservada"
        );

        let r = aplicar(&base, &zip, &["obra-a/song.cho".to_owned()]).expect("substituir");
        assert_eq!(r.escritos, vec!["obra-a/song.cho".to_owned()]);
        assert_eq!(
            std::fs::read(base.join("obra-a/song.cho")).expect("volta"),
            do_backup,
            "decidido, a recebida substitui"
        );
    }

    #[test]
    fn a_previa_de_backup_corrompido_nao_acusa_obra_so_porque_falta_o_arquivo_ruim() {
        // A obra tem o `meta.json` bom e o `song.cho` corrompido: o que falta é o arquivo
        // ruim, não uma obra que o núcleo recusaria. A conferência de abertura espera
        // arquivos bons e não acusa a obra (a que está errada é a conferência do hash).
        let s = Scratch::novo("corrompido-sem-acusar");
        let origem = s.0.join("origem");
        obra_a(&origem, "G", "letra");
        let meta = std::fs::read(origem.join("obra-a/meta.json")).expect("meta");
        let manifesto = Manifesto {
            esquema: ESQUEMA,
            criado_em: "2026-12-10T00:00:00Z".to_owned(),
            programa: "teste".to_owned(),
            itens: vec![
                EntradaDoManifesto {
                    caminho: "obra-a/meta.json".to_owned(),
                    bytes: meta.len() as u64,
                    sha256: mir_engine::hash::hash_bytes(&meta),
                    metodo: "store".to_owned(),
                },
                EntradaDoManifesto {
                    caminho: "obra-a/song.cho".to_owned(),
                    bytes: 3,
                    sha256: mir_engine::hash::hash_bytes(b"outro conteudo"),
                    metodo: "store".to_owned(),
                },
            ],
        };
        let zip = s.0.join("ruim.zip");
        zip_manual(
            &zip,
            Some(&manifesto),
            &[("obra-a/meta.json", &meta), ("obra-a/song.cho", b"abc")],
        );

        let previa = conferir(&s.0.join("novo"), &zip).expect("conferir");

        assert_eq!(previa.corrompidos, vec!["obra-a/song.cho".to_owned()]);
        assert!(previa.obras_recusadas.is_empty(), "{previa:?}");
    }

    #[test]
    fn backup_corrompido_nao_e_aplicado() {
        let s = Scratch::novo("corrompido");
        let zip = s.0.join("ruim.zip");
        let sha_de_outro = mir_engine::hash::hash_bytes(b"outro conteudo");
        zip_manual(
            &zip,
            Some(&manifesto_de("obra-a/song.cho", &sha_de_outro)),
            &[("obra-a/song.cho", b"abc")],
        );

        let destino = s.0.join("novo");
        let previa = conferir(&destino, &zip).expect("conferir");
        assert_eq!(previa.corrompidos, vec!["obra-a/song.cho".to_owned()]);
        assert!(
            previa.obras_recusadas.is_empty(),
            "arquivo corrompido não vira \"obra que não abre\": a conferência espera arquivos bons"
        );
        assert!(!previa.pode_aplicar());
        let erro = aplicar(&destino, &zip, &[]).expect_err("tem de recusar");
        assert!(erro.contains("corrompido"), "{erro}");
        assert!(!destino.join("obra-a/song.cho").exists(), "nada escrito");
    }

    #[test]
    fn tamanho_maior_que_o_declarado_e_corrompido() {
        let s = Scratch::novo("tamanho");
        let zip = s.0.join("bomba.zip");
        let sha = mir_engine::hash::hash_bytes(b"0123456789");
        let mut manifesto = manifesto_de("obra-a/song.cho", &sha);
        // O manifesto declara 1 byte; a entrada expande para 10 — bomba ou lixo.
        manifesto.itens[0].bytes = 1;
        zip_manual(
            &zip,
            Some(&manifesto),
            &[("obra-a/song.cho", b"0123456789")],
        );
        let previa = conferir(&s.0.join("novo"), &zip).expect("conferir");
        assert_eq!(previa.corrompidos, vec!["obra-a/song.cho".to_owned()]);
        assert!(!previa.pode_aplicar());
    }

    #[test]
    fn caminho_que_sai_da_biblioteca_e_recusado() {
        let s = Scratch::novo("traversal");
        let zip = s.0.join("mau.zip");
        let sha = mir_engine::hash::hash_bytes(b"abc");
        zip_manual(
            &zip,
            Some(&manifesto_de("../fora.txt", &sha)),
            &[("../fora.txt", b"abc")],
        );
        let erro = conferir(&s.0.join("novo"), &zip).expect_err("recusar");
        assert!(erro.contains("suspeito"), "{erro}");
    }

    #[test]
    fn zip_sem_manifesto_nao_e_backup() {
        let s = Scratch::novo("semmanifesto");
        let zip = s.0.join("solto.zip");
        zip_manual(&zip, None, &[("obra-a/song.cho", b"abc")]);
        let erro = ler_manifesto(&zip).expect_err("sem manifesto");
        assert!(erro.contains("sem manifest.json"), "{erro}");
    }

    // ── obra com histórico de revisões (ADR-0040): meta.json, song.cho e revisoes/* andam juntos ──

    fn cifra_de(letra: &str) -> String {
        format!("{{title: Santo}}\n{{key: C}}\n\n[Verse]\n[C]{letra}\n")
    }

    /// Uma biblioteca com a obra `santo` em duas revisões, o backup dela e, depois do backup,
    /// uma terceira revisão: o aparelho está **à frente** do backup e os dois divergem.
    fn obra_com_historico_a_frente_do_backup(s: &Scratch) -> (PathBuf, PathBuf) {
        let base = s.0.join("b");
        let b = base.to_string_lossy().into_owned();
        for letra in ["um", "dois"] {
            crate::bridge::salvar_na_biblioteca(b.clone(), "santo".into(), cifra_de(letra), None)
                .expect("grava");
        }
        let zip = s.0.join("backup.zip");
        criar(&base, &zip, &["santo".to_owned()]).expect("criar");
        crate::bridge::salvar_na_biblioteca(b, "santo".into(), cifra_de("tres"), None)
            .expect("grava a terceira");
        (base, zip)
    }

    fn textos_da_obra(base: &Path) -> (usize, String) {
        let biblioteca = notation_bundle::bundle_store::load_library(base)
            .unwrap_or_else(|e| panic!("a biblioteca tem de abrir: {e}"));
        let obra = biblioteca
            .get(&notation_bundle::bundle::SongId::new("santo").expect("id"))
            .expect("santo");
        let atual = obra
            .historico()
            .atual()
            .map(|a| a.texto().to_owned())
            .unwrap_or_default();
        (obra.historico().revisoes().len(), atual)
    }

    #[test]
    fn marcar_so_o_meta_json_de_uma_obra_com_historico_leva_a_obra_inteira() {
        let s = Scratch::novo("historico-meta");
        let (base, zip) = obra_com_historico_a_frente_do_backup(&s);
        let previa = conferir(&base, &zip).expect("conferir");
        assert!(
            previa
                .conflitos
                .iter()
                .any(|c| c.caminho == "santo/meta.json")
                && previa
                    .conflitos
                    .iter()
                    .any(|c| c.caminho == "santo/song.cho"),
            "{previa:?}"
        );

        let r = aplicar(&base, &zip, &["santo/meta.json".to_owned()]).expect("aplicar");

        assert!(
            r.escritos.contains(&"santo/song.cho".to_owned()),
            "o texto vem junto com a lista das revisões: {r:?}"
        );
        let (revisoes, atual) = textos_da_obra(&base);
        assert_eq!(revisoes, 2, "o histórico é o do backup");
        assert!(atual.contains("dois"), "{atual}");
    }

    #[test]
    fn marcar_so_o_song_cho_de_uma_obra_com_historico_leva_o_meta_json_junto() {
        let s = Scratch::novo("historico-song");
        let (base, zip) = obra_com_historico_a_frente_do_backup(&s);

        let r = aplicar(&base, &zip, &["santo/song.cho".to_owned()]).expect("aplicar");

        assert!(r.escritos.contains(&"santo/meta.json".to_owned()), "{r:?}");
        let (revisoes, atual) = textos_da_obra(&base);
        assert_eq!(revisoes, 2);
        assert!(atual.contains("dois"), "{atual}");
    }

    #[test]
    fn sem_marcar_nada_a_obra_com_historico_fica_como_o_aparelho_a_tem() {
        let s = Scratch::novo("historico-mantida");
        let (base, zip) = obra_com_historico_a_frente_do_backup(&s);

        let r = aplicar(&base, &zip, &[]).expect("aplicar");

        assert!(r.escritos.is_empty(), "{r:?}");
        let (revisoes, atual) = textos_da_obra(&base);
        assert_eq!(revisoes, 3);
        assert!(atual.contains("tres"), "{atual}");
    }

    fn musicxml_de(oitava: u8) -> String {
        format!(
            r#"<?xml version="1.0" encoding="UTF-8"?>
<score-partwise version="4.0">
  <work><work-title>Santo</work-title></work>
  <part-list><score-part id="P1"><part-name>Melodia</part-name></score-part></part-list>
  <part id="P1"><measure number="1">
    <attributes><divisions>1</divisions><key><fifths>0</fifths></key>
      <time><beats>4</beats><beat-type>4</beat-type></time></attributes>
    <harmony><root><root-step>C</root-step></root><kind>major</kind></harmony>
    <note><pitch><step>C</step><octave>{oitava}</octave></pitch><duration>4</duration></note>
  </measure></part>
</score-partwise>"#
        )
    }

    #[test]
    fn so_os_arquivos_do_historico_andam_juntos_a_partitura_continua_por_conta_propria() {
        let s = Scratch::novo("historico-partitura");
        let base = s.0.join("b");
        let b = base.to_string_lossy().into_owned();
        crate::bridge::salvar_musicxml_na_biblioteca(b.clone(), "santo".into(), musicxml_de(4))
            .expect("partitura do backup");
        crate::bridge::salvar_na_biblioteca(b.clone(), "santo".into(), cifra_de("um"), None)
            .expect("cifra do backup");
        let zip = s.0.join("backup.zip");
        criar(&base, &zip, &["santo".to_owned()]).expect("criar");
        // Depois do backup o aparelho muda a partitura **e** a cifra.
        crate::bridge::salvar_musicxml_na_biblioteca(b.clone(), "santo".into(), musicxml_de(5))
            .expect("partitura nova");
        crate::bridge::salvar_na_biblioteca(b, "santo".into(), cifra_de("dois"), None)
            .expect("cifra nova");
        let previa = conferir(&base, &zip).expect("conferir");
        assert!(
            previa
                .conflitos
                .iter()
                .any(|c| c.caminho == "santo/score.musicxml")
                && previa
                    .conflitos
                    .iter()
                    .any(|c| c.caminho == "santo/meta.json"),
            "os dois divergem: {previa:?}"
        );
        let partitura_do_aparelho =
            std::fs::read(base.join("santo/score.musicxml")).expect("partitura");

        let r = aplicar(&base, &zip, &["santo/meta.json".to_owned()]).expect("aplicar");

        assert!(r.escritos.contains(&"santo/song.cho".to_owned()), "{r:?}");
        assert!(
            !r.escritos.contains(&"santo/score.musicxml".to_owned()),
            "só meta.json, song.cho e revisoes/* andam juntos: {r:?}"
        );
        assert_eq!(
            std::fs::read(base.join("santo/score.musicxml")).expect("partitura"),
            partitura_do_aparelho
        );
        let (_, atual) = textos_da_obra(&base);
        assert!(atual.contains("um"), "{atual}");
    }

    /// Uma obra **de antes do histórico** (esquema 3, sem `revisoes/`), gravada direto no disco.
    fn obra_de_antes_do_historico(base: &Path, letra: &str) {
        use notation_bundle::bundle::{Library, SongBundle, SongId};
        let song = notation_bundle::chordpro::ChordProParser::parse(&cifra_de(letra))
            .expect("cifra de teste");
        let bundle = SongBundle::new(SongId::new("santo").expect("id"), song).expect("bundle");
        std::fs::create_dir_all(base).expect("base");
        notation_bundle::bundle_store::save_bundle(&base.join("santo"), &bundle, None)
            .expect("grava a obra");
        let mut indice = Library::new();
        indice.add(bundle).expect("indexa");
        notation_bundle::bundle_store::save_library(base, &indice).expect("índice");
    }

    #[test]
    fn backup_com_historico_sobre_uma_obra_do_aparelho_que_ainda_nao_tem() {
        let s = Scratch::novo("historico-so-no-backup");
        let origem = s.0.join("origem");
        let o = origem.to_string_lossy().into_owned();
        for letra in ["um", "dois"] {
            crate::bridge::salvar_na_biblioteca(o.clone(), "santo".into(), cifra_de(letra), None)
                .expect("grava");
        }
        let zip = s.0.join("backup.zip");
        criar(&origem, &zip, &["santo".to_owned()]).expect("criar");
        let aparelho = s.0.join("aparelho");
        obra_de_antes_do_historico(&aparelho, "do aparelho");
        assert!(!aparelho.join("santo/revisoes").exists());

        let r = aplicar(&aparelho, &zip, &["santo/meta.json".to_owned()]).expect("aplicar");

        assert!(r.escritos.contains(&"santo/song.cho".to_owned()), "{r:?}");
        let (revisoes, atual) = textos_da_obra(&aparelho);
        assert_eq!(revisoes, 2);
        assert!(atual.contains("dois"), "{atual}");
    }

    #[test]
    fn backup_de_antes_do_historico_sobre_uma_obra_do_aparelho_que_ja_tem() {
        let s = Scratch::novo("historico-so-no-aparelho");
        let origem = s.0.join("origem");
        obra_de_antes_do_historico(&origem, "do backup");
        let zip = s.0.join("backup.zip");
        criar(&origem, &zip, &["santo".to_owned()]).expect("criar");
        let aparelho = s.0.join("aparelho");
        obra_de_antes_do_historico(&aparelho, "de antes no aparelho");
        let a = aparelho.to_string_lossy().into_owned();
        for letra in ["um", "dois"] {
            crate::bridge::salvar_na_biblioteca(a.clone(), "santo".into(), cifra_de(letra), None)
                .expect("grava");
        }
        assert!(aparelho.join("santo/revisoes").is_dir());

        let r = aplicar(&aparelho, &zip, &["santo/song.cho".to_owned()]).expect("aplicar");

        assert!(r.escritos.contains(&"santo/meta.json".to_owned()), "{r:?}");
        let (revisoes, atual) = textos_da_obra(&aparelho);
        assert_eq!(revisoes, 0, "a obra volta a ser a de antes do histórico");
        assert!(atual.is_empty());
        let song = std::fs::read_to_string(aparelho.join("santo/song.cho")).expect("song.cho");
        assert!(song.contains("do backup"), "{song}");
    }

    #[test]
    fn revisao_adulterada_no_aparelho_volta_boa_junto_com_a_obra() {
        let s = Scratch::novo("historico-adulterada");
        let (base, zip) = obra_com_historico_a_frente_do_backup(&s);
        // O nome do arquivo de revisão é o hash do texto: se o conteúdo difere do backup, o do
        // aparelho está estragado.
        let do_backup = ler_manifesto(&zip)
            .expect("manifesto")
            .itens
            .into_iter()
            .find(|i| i.caminho.starts_with("santo/revisoes/"))
            .expect("o backup leva as revisões")
            .caminho;
        std::fs::write(base.join(&do_backup), b"estragado").expect("estraga");
        let previa = conferir(&base, &zip).expect("conferir");
        assert!(
            previa.conflitos.iter().any(|c| c.caminho == do_backup),
            "{previa:?}"
        );

        let r = aplicar(&base, &zip, &["santo/meta.json".to_owned()]).expect("aplicar");

        assert!(r.escritos.contains(&do_backup), "{r:?}");
        let (revisoes, _) = textos_da_obra(&base);
        assert_eq!(
            revisoes, 2,
            "a obra abre de novo, com o histórico do backup"
        );
    }

    // ── o índice da biblioteca e as obras que abrem (ADR-0040, fatia 5: N-22 e N-23) ──

    fn obra_com_historico(base: &Path, id: &str, letras: &[&str]) {
        let b = base.to_string_lossy().into_owned();
        for letra in letras {
            crate::bridge::salvar_na_biblioteca(b.clone(), id.into(), cifra_de(letra), None)
                .expect("grava");
        }
    }

    fn ids_do_indice(base: &Path) -> Vec<String> {
        notation_bundle::bundle_store::read_library_ids(base).expect("o índice existe e lê")
    }

    #[test]
    fn o_backup_nao_leva_o_indice() {
        let s = Scratch::novo("indice-fora");
        let origem = s.0.join("origem");
        obra_com_historico(&origem, "santo", &["um", "dois"]);
        assert!(origem.join("library.json").is_file(), "a origem tem índice");
        let zip = s.0.join("backup.zip");
        let manifesto = criar(&origem, &zip, &["santo".to_owned()]).expect("criar");
        assert!(
            manifesto.itens.iter().all(|i| i.caminho != "library.json"),
            "o índice não vai no backup: a restauração o recria"
        );
    }

    #[test]
    fn restaurar_num_aparelho_novo_recria_o_indice_e_a_biblioteca_abre_com_o_historico() {
        let s = Scratch::novo("indice-novo");
        let origem = s.0.join("origem");
        obra_com_historico(&origem, "santo", &["um", "dois"]);
        obra_com_historico(&origem, "graca", &["a"]);
        let zip = s.0.join("backup.zip");
        criar(&origem, &zip, &["santo".to_owned(), "graca".to_owned()]).expect("criar");

        let aparelho = s.0.join("aparelho-novo");
        let r = aplicar(&aparelho, &zip, &[]).expect("aplicar");

        assert!(r.recusadas.is_empty(), "{r:?}");
        assert!(r.fora_do_indice.is_empty(), "{r:?}");
        assert_eq!(r.indexadas, ["graca", "santo"]);
        assert_eq!(ids_do_indice(&aparelho), ["graca", "santo"]);
        // A prova que importa: a biblioteca abre, e o histórico voltou inteiro.
        let (revisoes, atual) = textos_da_obra(&aparelho);
        assert_eq!(revisoes, 2);
        assert!(atual.contains("dois"), "{atual}");
        let da_origem = notation_bundle::bundle_store::load_library(&origem).expect("origem");
        let restaurada = notation_bundle::bundle_store::load_library(&aparelho).expect("abre");
        let santo = notation_bundle::bundle::SongId::new("santo").expect("id");
        let revs = |b: &notation_bundle::bundle::Library| {
            b.get(&santo)
                .expect("santo")
                .historico()
                .revisoes()
                .iter()
                .map(|r| r.rev().to_owned())
                .collect::<Vec<_>>()
        };
        assert_eq!(revs(&restaurada), revs(&da_origem), "as mesmas revisões");
    }

    #[test]
    fn restaurar_soma_ao_indice_que_o_aparelho_ja_tem_sem_perder_as_dele() {
        let s = Scratch::novo("indice-soma");
        let origem = s.0.join("origem");
        obra_com_historico(&origem, "santo", &["um"]);
        let zip = s.0.join("backup.zip");
        criar(&origem, &zip, &["santo".to_owned()]).expect("criar");

        let aparelho = s.0.join("aparelho");
        obra_com_historico(&aparelho, "graca", &["a"]);
        let r = aplicar(&aparelho, &zip, &[]).expect("aplicar");

        assert_eq!(r.indexadas, ["santo"]);
        assert_eq!(ids_do_indice(&aparelho), ["graca", "santo"]);
        notation_bundle::bundle_store::load_library(&aparelho).expect("a biblioteca abre");
    }

    #[test]
    fn indice_ilegivel_e_recriado_a_partir_das_obras_que_abrem() {
        let s = Scratch::novo("indice-ilegivel");
        let origem = s.0.join("origem");
        obra_com_historico(&origem, "santo", &["um"]);
        let zip = s.0.join("backup.zip");
        criar(&origem, &zip, &["santo".to_owned()]).expect("criar");

        let aparelho = s.0.join("aparelho");
        obra_com_historico(&aparelho, "graca", &["a"]);
        escrever(&aparelho.join("library.json"), b"isto nao e json");
        escrever(&aparelho.join("anotacoes/leia-me.txt"), b"nao e uma obra");
        let r = aplicar(&aparelho, &zip, &[]).expect("aplicar");

        assert!(r.fora_do_indice.is_empty(), "{r:?}");
        assert_eq!(ids_do_indice(&aparelho), ["graca", "santo"]);
        notation_bundle::bundle_store::load_library(&aparelho).expect("a biblioteca abre");
    }

    /// Um backup com uma obra boa e uma que o núcleo recusa (o `meta.json` não é de bundle).
    fn backup_com_uma_obra_que_nao_abre(s: &Scratch) -> PathBuf {
        let origem = s.0.join("origem");
        obra_com_historico(&origem, "santo", &["um"]);
        escrever(&origem.join("quebrada/meta.json"), b"isto nao e um bundle");
        escrever(&origem.join("quebrada/song.cho"), b"{title: Quebrada}");
        let zip = s.0.join("backup.zip");
        criar(&origem, &zip, &["santo".to_owned(), "quebrada".to_owned()]).expect("criar");
        zip
    }

    #[test]
    fn a_previa_diz_qual_obra_do_backup_nao_abriria() {
        let s = Scratch::novo("previa-recusada");
        let zip = backup_com_uma_obra_que_nao_abre(&s);

        let previa = conferir(&s.0.join("aparelho"), &zip).expect("conferir");

        assert!(previa.pode_aplicar(), "o backup em si não está corrompido");
        assert_eq!(previa.obras_recusadas.len(), 1, "{previa:?}");
        assert_eq!(previa.obras_recusadas[0].obra, "quebrada");
        assert!(!previa.obras_recusadas[0].motivo.is_empty());
    }

    #[test]
    fn obra_que_nao_abre_nao_e_escrita_e_a_biblioteca_segue_abrindo() {
        let s = Scratch::novo("obra-recusada");
        let zip = backup_com_uma_obra_que_nao_abre(&s);

        let aparelho = s.0.join("aparelho");
        let r = aplicar(&aparelho, &zip, &[]).expect("aplicar");

        assert_eq!(r.recusadas.len(), 1, "{r:?}");
        assert_eq!(r.recusadas[0].obra, "quebrada");
        assert!(
            !aparelho.join("quebrada").exists(),
            "nada da obra recusada foi escrito"
        );
        assert!(r.escritos.iter().all(|c| !c.starts_with("quebrada/")));
        assert!(r.escritos.iter().any(|c| c.starts_with("santo/")));
        assert_eq!(ids_do_indice(&aparelho), ["santo"]);
        let aberta = notation_bundle::bundle_store::load_library(&aparelho)
            .unwrap_or_else(|e| panic!("uma obra ruim não derruba a biblioteca: {e}"));
        assert_eq!(aberta.len(), 1);
    }

    #[test]
    fn obra_do_aparelho_que_ja_nao_abria_fica_fora_do_indice_e_e_dita() {
        let s = Scratch::novo("fora-do-indice");
        let origem = s.0.join("origem");
        obra_com_historico(&origem, "santo", &["um"]);
        let zip = s.0.join("backup.zip");
        criar(&origem, &zip, &["santo".to_owned()]).expect("criar");

        // Sem índice, e uma pasta de obra que o núcleo não abre: a que veio do backup entra, a
        // outra fica de fora (uma só derrubaria a leitura de todas) e é dita.
        let aparelho = s.0.join("aparelho");
        escrever(&aparelho.join("antiga/meta.json"), b"{\"tom\":\"G\"}");
        let r = aplicar(&aparelho, &zip, &[]).expect("aplicar");

        assert_eq!(r.fora_do_indice.len(), 1, "{r:?}");
        assert_eq!(r.fora_do_indice[0].obra, "antiga");
        assert_eq!(ids_do_indice(&aparelho), ["santo"]);
        assert!(
            aparelho.join("antiga/meta.json").is_file(),
            "nada é apagado"
        );
        notation_bundle::bundle_store::load_library(&aparelho).expect("a biblioteca abre");
    }

    #[test]
    fn restaurar_o_que_ja_esta_igual_nao_mexe_no_indice() {
        let s = Scratch::novo("indice-intacto");
        let base = s.0.join("b");
        obra_com_historico(&base, "santo", &["um"]);
        let zip = s.0.join("backup.zip");
        criar(&base, &zip, &["santo".to_owned()]).expect("criar");
        let antes = std::fs::read(base.join("library.json")).expect("índice");
        let marca = std::time::UNIX_EPOCH + std::time::Duration::from_secs(1_000_000_000);
        std::fs::File::options()
            .write(true)
            .open(base.join("library.json"))
            .expect("abre")
            .set_modified(marca)
            .expect("marca o índice com uma data antiga");

        let r = aplicar(&base, &zip, &[]).expect("aplicar");

        assert!(r.escritos.is_empty() && r.indexadas.is_empty(), "{r:?}");
        assert_eq!(
            std::fs::read(base.join("library.json")).expect("índice"),
            antes
        );
        let depois = std::fs::metadata(base.join("library.json"))
            .and_then(|m| m.modified())
            .expect("data");
        assert_eq!(depois, marca, "nada a restaurar: o índice nem é tocado");
    }

    #[test]
    fn a_restauracao_conferida_com_conflito_decidido_tambem_confere_a_obra() {
        // O aparelho tem uma obra boa; o backup traz o `song.cho` de OUTRA cifra (sem o
        // histórico) e o usuário marca só ele: o resultado não abriria? A regra N-21 leva a
        // obra inteira junto, e a conferência vê o resultado final — que abre.
        let s = Scratch::novo("conflito-confere");
        let (base, zip) = obra_com_historico_a_frente_do_backup(&s);
        let r = aplicar(&base, &zip, &["santo/song.cho".to_owned()]).expect("aplicar");
        assert!(r.recusadas.is_empty(), "{r:?}");
        notation_bundle::bundle_store::load_library(&base).expect("a biblioteca abre");
    }

    #[test]
    fn conflito_cuja_troca_deixaria_a_obra_sem_abrir_nao_e_aplicado_e_a_previa_nao_acusa() {
        let s = Scratch::novo("troca-recusada");
        let origem = s.0.join("origem");
        obra_a(&origem, "G", "letra do backup");
        // O backup traz um song.cho que o núcleo não lê (compasso irracional).
        escrever(
            &origem.join("obra-a/song.cho"),
            b"{title: Obra A}\n{time: 4/3}\n\n[Verse]\n[G]x\n",
        );
        let zip = s.0.join("backup.zip");
        criar(&origem, &zip, &["obra-a".to_owned()]).expect("criar");

        let aparelho = s.0.join("aparelho");
        obra_a(&aparelho, "G", "letra do aparelho");
        let local = std::fs::read(aparelho.join("obra-a/song.cho")).expect("local");

        // Sem decisão nenhuma o conflito fica como está: a prévia não acusa a obra.
        let previa = conferir(&aparelho, &zip).expect("conferir");
        assert_eq!(previa.conflitos.len(), 1, "{previa:?}");
        assert!(previa.obras_recusadas.is_empty(), "{previa:?}");

        // Se o usuário trocar o conflito, a obra não abriria: nada é escrito e a obra é dita.
        let r = aplicar(&aparelho, &zip, &["obra-a/song.cho".to_owned()]).expect("aplicar");
        assert_eq!(r.recusadas.len(), 1, "{r:?}");
        assert_eq!(r.recusadas[0].obra, "obra-a");
        assert!(r.escritos.is_empty(), "{r:?}");
        assert_eq!(
            std::fs::read(aparelho.join("obra-a/song.cho")).expect("depois"),
            local,
            "a obra do aparelho segue como estava"
        );
        notation_bundle::bundle_store::load_library(&aparelho).expect("a biblioteca abre");
    }

    #[test]
    fn restaurar_so_a_agenda_num_aparelho_novo_deixa_a_biblioteca_abrindo_vazia() {
        let s = Scratch::novo("indice-vazio");
        let origem = s.0.join("origem");
        escrever(&origem.join("setlists/culto.json"), b"[]");
        let zip = s.0.join("backup.zip");
        criar(&origem, &zip, &["setlists/culto.json".to_owned()]).expect("criar");

        let aparelho = s.0.join("aparelho");
        let r = aplicar(&aparelho, &zip, &[]).expect("aplicar");

        assert!(r.indexadas.is_empty(), "{r:?}");
        assert!(ids_do_indice(&aparelho).is_empty());
        let aberta = notation_bundle::bundle_store::load_library(&aparelho).expect("abre");
        assert_eq!(aberta.len(), 0);
    }

    #[test]
    fn restaurar_sem_obra_nova_nao_reescreve_o_indice() {
        let s = Scratch::novo("indice-mtime");
        let base = s.0.join("b");
        obra_com_historico(&base, "santo", &["um"]);
        let zip = s.0.join("backup.zip");
        criar(&base, &zip, &["santo".to_owned()]).expect("criar");
        // O usuário trocou a obra depois do backup, e a restaura por cima: a obra já está no
        // índice, que não tem o que ganhar.
        obra_com_historico(&base, "santo", &["dois"]);
        let marca = std::time::UNIX_EPOCH + std::time::Duration::from_secs(1_000_000_000);
        std::fs::File::options()
            .write(true)
            .open(base.join("library.json"))
            .expect("abre")
            .set_modified(marca)
            .expect("marca o índice com uma data antiga");

        let previa = conferir(&base, &zip).expect("conferir");
        let marcados: Vec<String> = previa.conflitos.iter().map(|c| c.caminho.clone()).collect();
        let r = aplicar(&base, &zip, &marcados).expect("aplicar");

        assert!(
            !r.escritos.is_empty(),
            "a restauração escreveu a obra: {r:?}"
        );
        assert!(r.indexadas.is_empty(), "{r:?}");
        let depois = std::fs::metadata(base.join("library.json"))
            .and_then(|m| m.modified())
            .expect("data");
        assert_eq!(depois, marca, "o índice não foi reescrito");
    }

    #[test]
    fn a_ponte_leva_o_que_a_restauracao_disse_para_a_tela() {
        let s = Scratch::novo("ponte-diz");
        let zip = backup_com_uma_obra_que_nao_abre(&s);
        let aparelho = s.0.join("aparelho");
        let (a, z) = (
            aparelho.to_string_lossy().into_owned(),
            zip.to_string_lossy().into_owned(),
        );

        let previa = crate::bridge::backup_conferir(a.clone(), z.clone()).expect("conferir");
        assert_eq!(previa.obras_recusadas.len(), 1);
        assert_eq!(previa.obras_recusadas[0].obra, "quebrada");
        assert!(!previa.obras_recusadas[0].motivo.is_empty());

        let r = crate::bridge::backup_aplicar(a, z, None, Vec::new()).expect("aplicar");
        assert_eq!(r.recusadas.len(), 1);
        assert_eq!(r.recusadas[0].obra, "quebrada");
        assert_eq!(r.indexadas, ["santo"]);
        assert!(r.fora_do_indice.is_empty());
    }

    #[test]
    fn a_ponte_leva_a_obra_do_aparelho_que_ficou_fora_do_indice() {
        let s = Scratch::novo("ponte-fora");
        let origem = s.0.join("origem");
        obra_com_historico(&origem, "santo", &["um"]);
        let zip = s.0.join("backup.zip");
        criar(&origem, &zip, &["santo".to_owned()]).expect("criar");
        let aparelho = s.0.join("aparelho");
        escrever(&aparelho.join("antiga/meta.json"), b"{\"tom\":\"G\"}");

        let r = crate::bridge::backup_aplicar(
            aparelho.to_string_lossy().into_owned(),
            zip.to_string_lossy().into_owned(),
            None,
            Vec::new(),
        )
        .expect("aplicar");

        assert_eq!(r.fora_do_indice.len(), 1);
        assert_eq!(r.fora_do_indice[0].obra, "antiga");
        assert!(!r.fora_do_indice[0].motivo.is_empty());
    }

    #[test]
    fn obra_sem_historico_segue_com_a_escolha_arquivo_a_arquivo() {
        let s = Scratch::novo("sem-historico");
        let base = s.0.join("b");
        biblioteca(&base);
        let zip = s.0.join("backup.zip");
        criar(&base, &zip, &["obra-a".to_owned()]).expect("criar");
        obra_a(&base, "A", "letra nova");
        let meta_local = std::fs::read(base.join("obra-a/meta.json")).expect("meta local");

        let r = aplicar(&base, &zip, &["obra-a/song.cho".to_owned()]).expect("aplicar");

        assert_eq!(r.escritos, vec!["obra-a/song.cho".to_owned()]);
        assert_eq!(
            std::fs::read(base.join("obra-a/meta.json")).expect("meta"),
            meta_local,
            "antes do histórico os arquivos da obra não dependem uns dos outros"
        );
    }

    #[test]
    fn previa_lista_itens_por_obra_evento_e_stem_com_rotulo_humano() {
        let s = Scratch::novo("previa-itens");
        let origem = s.0.join("origem");
        biblioteca(&origem);
        escrever(
            &origem.join("setlists/culto.json"),
            br#"{"id":"culto","name":"Culto de Domingo","entries":[]}"#,
        );
        let zip = s.0.join("backup.zip");
        criar(
            &origem,
            &zip,
            &[
                "obra-a".to_owned(),
                "setlists/culto.json".to_owned(),
                "stems/h1".to_owned(),
            ],
        )
        .expect("criar");

        let previa = conferir(&s.0.join("aparelho"), &zip).expect("conferir");
        let por_chave = |chave: &str| {
            previa
                .itens
                .iter()
                .find(|i| i.chave == chave)
                .unwrap_or_else(|| panic!("faltou {chave}: {previa:?}"))
        };
        let obra = por_chave("obra:obra-a");
        assert_eq!(obra.categoria, "texto");
        assert_eq!(obra.nome, "Obra A");
        assert!(obra.caminhos.iter().any(|c| c == "obra-a/meta.json"));
        assert!(obra.caminhos.iter().any(|c| c == "obra-a/song.cho"));
        assert!(obra.bytes > 0);

        let agenda = por_chave("agenda:culto");
        assert_eq!(agenda.categoria, "agenda");
        assert_eq!(agenda.nome, "Culto de Domingo");
        assert_eq!(agenda.caminhos, vec!["setlists/culto.json".to_owned()]);

        let stem = por_chave("stem:h1");
        assert_eq!(stem.categoria, "stem");
        assert_eq!(stem.caminhos, vec!["stems/h1/drums.wav".to_owned()]);

        let ordem: Vec<&str> = previa.itens.iter().map(|i| i.categoria.as_str()).collect();
        assert_eq!(ordem, vec!["texto", "agenda", "stem"]);
    }

    #[test]
    fn restaurar_parcial_aplica_so_o_item_escolhido() {
        let s = Scratch::novo("parcial");
        let origem = s.0.join("origem");
        biblioteca(&origem);
        let zip = s.0.join("backup.zip");
        criar(
            &origem,
            &zip,
            &[
                "obra-a".to_owned(),
                "setlists/culto.json".to_owned(),
                "stems/h1".to_owned(),
            ],
        )
        .expect("criar");

        let destino = s.0.join("aparelho");
        let previa = conferir(&destino, &zip).expect("conferir");
        assert!(previa.itens.iter().any(|i| i.chave == "obra:obra-a"));
        assert!(previa.itens.iter().any(|i| i.chave == "agenda:culto"));
        assert!(previa.itens.iter().any(|i| i.chave == "stem:h1"));

        let escolha = vec!["agenda:culto".to_owned()];
        let r = aplicar_selecao(&destino, &zip, Some(&escolha), &[]).expect("parcial");
        assert_eq!(r.escritos, vec!["setlists/culto.json".to_owned()]);
        assert!(destino.join("setlists/culto.json").is_file());
        assert!(
            !destino.join("obra-a").exists(),
            "obra não selecionada fica fora"
        );
        assert!(
            !destino.join("stems/h1").exists(),
            "stem não selecionado fica fora"
        );
        assert!(r.indexadas.is_empty(), "{r:?}");
        let aberta = notation_bundle::bundle_store::load_library(&destino).expect("abre");
        assert_eq!(aberta.len(), 0);
    }

    #[test]
    fn restaurar_parcial_nao_toca_item_nao_selecionado_nem_conta_como_mantido() {
        let s = Scratch::novo("parcial-conflito");
        let base = s.0.join("b");
        biblioteca(&base);
        let zip = s.0.join("backup.zip");
        criar(
            &base,
            &zip,
            &["obra-a".to_owned(), "setlists/culto.json".to_owned()],
        )
        .expect("criar");
        obra_a(&base, "A", "letra nova");
        escrever(&base.join("setlists/culto.json"), b"[novo]");
        let previa = conferir(&base, &zip).expect("conferir");
        assert!(
            previa
                .conflitos
                .iter()
                .any(|c| c.caminho == "obra-a/song.cho")
        );
        assert!(
            previa
                .conflitos
                .iter()
                .any(|c| c.caminho == "setlists/culto.json")
        );

        let escolha = vec!["agenda:culto".to_owned()];
        let substituir = vec![
            "obra-a/song.cho".to_owned(),
            "setlists/culto.json".to_owned(),
        ];
        let r = aplicar_selecao(&base, &zip, Some(&escolha), &substituir).expect("parcial");
        assert_eq!(r.escritos, vec!["setlists/culto.json".to_owned()]);
        assert!(
            r.mantidos.is_empty(),
            "item fora da seleção não entra: {r:?}"
        );
        assert_eq!(
            std::fs::read(base.join("setlists/culto.json")).expect("agenda"),
            b"[]"
        );
        let texto = std::fs::read_to_string(base.join("obra-a/song.cho")).expect("song");
        assert!(
            texto.contains("letra nova"),
            "obra fora da seleção fica como está: {texto}"
        );

        let r = aplicar_selecao(&base, &zip, Some(&escolha), &[]).expect("parcial igual");
        assert!(r.escritos.is_empty());
        assert!(r.mantidos.is_empty());
        let caminhos_agenda = previa
            .itens
            .iter()
            .find(|i| i.chave == "agenda:culto")
            .map_or(0, |i| i.caminhos.len());
        assert_eq!(r.iguais, caminhos_agenda);
    }

    #[test]
    fn selecao_vazia_ou_desconhecida_falha_sem_escrever() {
        let s = Scratch::novo("selecao-invalida");
        let origem = s.0.join("origem");
        biblioteca(&origem);
        let zip = s.0.join("backup.zip");
        criar(&origem, &zip, &["obra-a".to_owned()]).expect("criar");
        let destino = s.0.join("aparelho");

        let erro = aplicar_selecao(&destino, &zip, Some(&[]), &[]).expect_err("vazia");
        assert!(erro.contains("nenhum item"), "{erro}");
        let erro = aplicar_selecao(&destino, &zip, Some(&["obra:fantasma".to_owned()]), &[])
            .expect_err("desconhecida");
        assert!(erro.contains("desconhecido"), "{erro}");
        assert!(!destino.join("obra-a").exists(), "nada foi escrito");
    }
}

#[cfg(test)]
mod testes_do_audio_no_backup {
    use super::*;

    struct Scratch(PathBuf);

    impl Scratch {
        fn novo(nome: &str) -> Self {
            let base = std::env::temp_dir().join(format!(
                "kentron-audio-backup-{}-{nome}",
                std::process::id()
            ));
            let _ = std::fs::remove_dir_all(&base);
            std::fs::create_dir_all(&base).expect("scratch");
            Self(base)
        }
    }

    impl Drop for Scratch {
        fn drop(&mut self) {
            let _ = std::fs::remove_dir_all(&self.0);
        }
    }

    fn escrever(caminho: &Path, dados: &[u8]) {
        std::fs::create_dir_all(caminho.parent().expect("pai")).expect("dir");
        std::fs::write(caminho, dados).expect("arquivo");
    }

    /// Cria a obra **pelo modelo real** (`SongBundle` + `Gravacao`), não por JSON
    /// à mão: o teste vale enquanto o contrato do `meta.json` valer.
    fn obra_com_gravacao(base: &Path, id: &str, audio: &Path) {
        use notation_bundle::bundle::{Gravacao, SongBundle, SongId, Versao};
        let song =
            notation_bundle::chordpro::ChordProParser::parse("{title: Santo}\n[G]San[Em]to\n")
                .expect("cifra");
        let hash = mir_engine::hash::hash_arquivo(audio).expect("hash do áudio");
        let versao = Versao::nova().com_gravacao(Gravacao::nova(hash, audio.to_string_lossy()));
        let bundle = SongBundle::new(SongId::new(id).expect("id"), song)
            .expect("bundle")
            .com_versao(versao);
        notation_bundle::bundle_store::save_bundle(&base.join(id), &bundle, None)
            .expect("salvar obra");
    }

    fn id3_v23_texto(quadros: &[(&str, &str)]) -> Vec<u8> {
        let mut corpo = Vec::new();
        for (id, texto) in quadros {
            let mut dados = vec![3u8]; // UTF-8
            dados.extend_from_slice(texto.as_bytes());
            corpo.extend_from_slice(id.as_bytes());
            corpo.extend_from_slice(&(dados.len() as u32).to_be_bytes());
            corpo.extend_from_slice(&[0, 0]);
            corpo.extend_from_slice(&dados);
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

    fn obra_com_meta_e_gravacao(
        base: &Path,
        id: &str,
        titulo: &str,
        artista: Option<&str>,
        audio: &Path,
    ) {
        use notation_bundle::bundle::{Gravacao, SongBundle, SongId, Versao};
        let mut fonte = format!("{{title: {titulo}}}\n");
        if let Some(artista) = artista {
            fonte.push_str(&format!("{{artist: {artista}}}\n"));
        }
        fonte.push_str("[G]San[Em]to\n");
        let song = notation_bundle::chordpro::ChordProParser::parse(&fonte).expect("cifra");
        let hash = mir_engine::hash::hash_arquivo(audio).expect("hash do áudio");
        let versao = Versao::nova().com_gravacao(Gravacao::nova(hash, audio.to_string_lossy()));
        let bundle = SongBundle::new(SongId::new(id).expect("id"), song)
            .expect("bundle")
            .com_versao(versao);
        notation_bundle::bundle_store::save_bundle(&base.join(id), &bundle, None)
            .expect("salvar obra");
    }

    #[test]
    fn catalogo_usa_titulo_e_artista_em_obra_audio_e_stem() {
        let s = Scratch::novo("catalogo-nomes");
        let base = s.0.join("lib");
        let audio = s.0.join("fora").join("santo.mp3");
        std::fs::create_dir_all(audio.parent().expect("pai")).expect("dir");
        std::fs::write(
            &audio,
            id3_v23_texto(&[("TIT2", "Santo Ao Vivo"), ("TPE1", "Artista X")]),
        )
        .expect("mp3 com ID3");
        obra_com_meta_e_gravacao(&base, "santo-1234abcd", "Santo", Some("Banda Y"), &audio);
        let hash = mir_engine::hash::hash_arquivo(&audio).expect("hash");
        escrever(
            &base.join("stems").join(&hash).join("drums.wav"),
            &[7u8; 100],
        );

        let itens = selecionar(&base).expect("catálogo");
        let por = |categoria: &str| {
            itens
                .iter()
                .find(|i| i.categoria == categoria)
                .unwrap_or_else(|| panic!("faltou {categoria}: {itens:?}"))
        };
        assert_eq!(por("texto").nome, "Santo — Banda Y");
        assert_eq!(por("audio").nome, "Santo Ao Vivo — Artista X");
        assert_eq!(por("stem").nome, "Santo — Banda Y");
        assert_eq!(por("stem").caminho_relativo, format!("stems/{hash}"));
    }

    #[test]
    fn audio_sem_id3_usa_titulo_e_artista_da_obra() {
        let s = Scratch::novo("catalogo-sem-id3");
        let base = s.0.join("lib");
        let audio = s.0.join("fora").join("santo.wav");
        escrever(&audio, &[9u8; 300]);
        obra_com_meta_e_gravacao(&base, "santo-1234abcd", "Santo", Some("Banda Y"), &audio);

        let itens = selecionar(&base).expect("catálogo");
        let audio_item = itens
            .iter()
            .find(|i| i.categoria == "audio")
            .unwrap_or_else(|| panic!("faltou o áudio: {itens:?}"));
        assert_eq!(audio_item.nome, "Santo — Banda Y");
    }

    #[test]
    fn stem_orfao_usa_caminho_da_analise_quando_nao_ha_obra() {
        let s = Scratch::novo("stem-orfao-nome");
        let base = s.0.join("lib");
        std::fs::create_dir_all(base.join("analises")).expect("dir");
        std::fs::write(
            base.join("analises").join("abcd1234.json"),
            r#"{"caminho_audio":"/musicas/Agnus Dei - David Quinlan | DVD-(134k).mp3"}"#,
        )
        .expect("analise");
        escrever(
            &base.join("stems").join("abcd1234").join("drums.wav"),
            &[1u8; 10],
        );

        let itens = selecionar(&base).expect("catálogo");
        let stem = itens
            .iter()
            .find(|i| i.categoria == "stem")
            .unwrap_or_else(|| panic!("faltou o stem: {itens:?}"));
        assert_eq!(stem.nome, "Agnus Dei - David Quinlan | DVD");
        assert_eq!(stem.caminho_relativo, "stems/abcd1234");
    }

    #[test]
    fn rotulo_humano_nao_repete_artista_e_cai_no_tecnico() {
        assert_eq!(
            rotulo_humano(Some("Santo"), Some("Banda"), "id"),
            "Santo — Banda"
        );
        assert_eq!(
            rotulo_humano(Some("Banda - Santo"), Some("Banda"), "id"),
            "Banda - Santo"
        );
        assert_eq!(rotulo_humano(None, None, "orbit-hash"), "orbit-hash");
    }

    #[test]
    fn catalogo_lista_o_audio_fora_da_biblioteca() {
        let s = Scratch::novo("catalogo");
        let base = s.0.join("lib");
        let audio = s.0.join("fora").join("gravacao.wav");
        escrever(&audio, &[9u8; 300]);
        obra_com_gravacao(&base, "obra-a", &audio);

        let itens = selecionar(&base).expect("catálogo");
        let audio_item = itens
            .iter()
            .find(|i| i.categoria == "audio")
            .unwrap_or_else(|| panic!("faltou o áudio: {itens:?}"));
        assert_eq!(audio_item.caminho_relativo, "audio/obra-a/gravacao.wav");
        assert_eq!(
            audio_item.origem.as_deref(),
            Some(audio.to_str().expect("utf-8"))
        );
        assert_eq!(audio_item.bytes, 300);
    }

    #[test]
    fn backup_leva_o_audio_e_a_restauracao_religa_pelo_hash() {
        let s = Scratch::novo("religa");
        let base = s.0.join("lib");
        let audio = s.0.join("fora").join("gravacao.wav");
        escrever(&audio, &[9u8; 300]);
        let esperado = mir_engine::hash::hash_arquivo(&audio).expect("hash");
        obra_com_gravacao(&base, "obra-a", &audio);

        let zip = s.0.join("backup.zip");
        criar(
            &base,
            &zip,
            &["obra-a".to_owned(), "audio/obra-a/gravacao.wav".to_owned()],
        )
        .expect("criar");

        // No aparelho novo o áudio original não existe: é o caso que pede religar.
        std::fs::remove_file(&audio).expect("apagar original");
        let novo = s.0.join("aparelho-novo");
        let r = aplicar(&novo, &zip, &[]).expect("aplicar");
        assert_eq!(r.religados, vec!["obra-a".to_owned()], "{r:?}");

        let restaurado = novo.join("audio").join("obra-a").join("gravacao.wav");
        assert_eq!(
            std::fs::read(&restaurado).expect("áudio restaurado").len(),
            300
        );
        let bundle = notation_bundle::bundle_store::load_bundle(&novo.join("obra-a"))
            .expect("meta restaurado");
        let gravacao = bundle.versao().gravacao().expect("gravação");
        assert_eq!(gravacao.caminho(), restaurado.to_string_lossy());
        assert_eq!(gravacao.hash(), esperado);

        // Restaurar o MESMO backup outra vez, com o áudio já igual e só o
        // `meta.json` em conflito (ele aponta o caminho local, o backup aponta a
        // origem): substituir o meta tem de religar de novo ao áudio local.
        let previa = conferir(&novo, &zip).expect("conferir de novo");
        assert!(
            previa
                .conflitos
                .iter()
                .any(|c| c.caminho == "obra-a/meta.json"),
            "meta local difere do backup: {previa:?}"
        );
        let de_novo =
            aplicar(&novo, &zip, &["obra-a/meta.json".to_owned()]).expect("aplicar de novo");
        assert_eq!(de_novo.religados, vec!["obra-a".to_owned()], "{de_novo:?}");
        let bundle = notation_bundle::bundle_store::load_bundle(&novo.join("obra-a"))
            .expect("meta religado");
        let gravacao = bundle.versao().gravacao().expect("gravação");
        assert_eq!(
            gravacao.caminho(),
            restaurado.to_string_lossy(),
            "o caminho local continua depois de reaplicar o backup"
        );
    }

    #[test]
    fn sem_o_audio_o_backup_e_valido_e_a_obra_fica_sem_audio() {
        let s = Scratch::novo("sem-audio");
        let base = s.0.join("lib");
        let audio = s.0.join("fora").join("gravacao.wav");
        escrever(&audio, &[9u8; 300]);
        obra_com_gravacao(&base, "obra-a", &audio);

        let zip = s.0.join("backup.zip");
        let manifesto = criar(&base, &zip, &["obra-a".to_owned()]).expect("criar");
        assert!(
            manifesto
                .itens
                .iter()
                .all(|i| !i.caminho.starts_with("audio/")),
            "só texto: {}",
            manifesto.itens.len()
        );

        // O aparelho novo não tem o áudio original: a obra degrada para "sem áudio"
        // (decisão 4 da ADR), sem inventar arquivo nem religar à toa.
        std::fs::remove_file(&audio).expect("apagar original");
        let novo = s.0.join("aparelho-novo");
        let r = aplicar(&novo, &zip, &[]).expect("aplicar");
        assert!(r.religados.is_empty());
        assert!(
            r.nao_religados.is_empty(),
            "não havia áudio a religar: {r:?}"
        );
        let bundle =
            notation_bundle::bundle_store::load_bundle(&novo.join("obra-a")).expect("meta");
        let caminho = bundle.versao().gravacao().expect("gravação").caminho();
        assert!(
            !Path::new(caminho).exists(),
            "continua apontando o caminho antigo"
        );
    }

    #[test]
    fn restaurar_parcial_so_o_texto_nao_escreve_o_audio() {
        let s = Scratch::novo("parcial-texto-sem-audio");
        let base = s.0.join("lib");
        let audio = s.0.join("fora").join("gravacao.wav");
        escrever(&audio, &[9u8; 300]);
        obra_com_gravacao(&base, "obra-a", &audio);
        let zip = s.0.join("backup.zip");
        criar(
            &base,
            &zip,
            &["obra-a".to_owned(), "audio/obra-a/gravacao.wav".to_owned()],
        )
        .expect("criar");

        // No aparelho novo o áudio original não existe: o texto restaurado
        // aponta para o caminho de origem até o áudio ser restaurado.
        std::fs::remove_file(&audio).expect("apagar original");
        let novo = s.0.join("aparelho-novo");
        let escolha = vec!["obra:obra-a".to_owned()];
        let r = aplicar_selecao(&novo, &zip, Some(&escolha), &[]).expect("parcial");
        assert!(r.escritos.iter().all(|c| c.starts_with("obra-a/")));
        assert!(!novo.join("audio/obra-a/gravacao.wav").exists());
        assert!(r.religados.is_empty());
        assert_eq!(r.nao_religados, vec!["obra-a".to_owned()]);

        // Depois, restaurar só o áudio do mesmo backup religa a gravação ao
        // arquivo local sem reescrever o texto da obra.
        let so_audio = vec!["audio:obra-a".to_owned()];
        let r = aplicar_selecao(&novo, &zip, Some(&so_audio), &[]).expect("audio");
        assert_eq!(r.escritos, vec!["audio/obra-a/gravacao.wav".to_owned()]);
        assert_eq!(r.religados, vec!["obra-a".to_owned()], "{r:?}");
        let restaurado = novo.join("audio/obra-a/gravacao.wav");
        assert_eq!(std::fs::read(&restaurado).expect("audio").len(), 300);
        let bundle =
            notation_bundle::bundle_store::load_bundle(&novo.join("obra-a")).expect("meta");
        let caminho = bundle.versao().gravacao().expect("gravação").caminho();
        assert_eq!(Path::new(caminho), restaurado.as_path());
    }

    #[test]
    fn previa_agrupa_o_audio_na_obra() {
        let s = Scratch::novo("previa-audio");
        let base = s.0.join("lib");
        let audio = s.0.join("fora").join("gravacao.wav");
        escrever(&audio, &[9u8; 300]);
        obra_com_gravacao(&base, "obra-a", &audio);
        let zip = s.0.join("backup.zip");
        criar(
            &base,
            &zip,
            &["obra-a".to_owned(), "audio/obra-a/gravacao.wav".to_owned()],
        )
        .expect("criar");

        let previa = conferir(&s.0.join("aparelho-novo"), &zip).expect("conferir");
        let audio_item = previa
            .itens
            .iter()
            .find(|i| i.chave == "audio:obra-a")
            .unwrap_or_else(|| panic!("faltou audio:obra-a: {previa:?}"));
        assert_eq!(audio_item.categoria, "audio");
        assert_eq!(audio_item.nome, "Santo");
        assert_eq!(
            audio_item.caminhos,
            vec!["audio/obra-a/gravacao.wav".to_owned()]
        );
        assert_eq!(audio_item.bytes, 300);
    }

    #[test]
    fn duas_musicas_com_a_mesma_gravacao_dentro_da_biblioteca_nao_derrubam_o_backup() {
        let s = Scratch::novo("mesma-gravacao");
        let base = s.0.join("lib");
        // Dentro da pasta da música: a pasta já leva o arquivo, e a linha do áudio também.
        let audio = base.join("obra-a").join("gravacao.wav");
        escrever(&audio, &[9u8; 300]);
        obra_com_gravacao(&base, "obra-a", &audio);
        obra_com_gravacao(&base, "obra-b", &audio);

        let itens = selecionar(&base).expect("catálogo");
        assert_eq!(itens.iter().filter(|i| i.categoria == "audio").count(), 1);
        let marcados: Vec<String> = itens.into_iter().map(|i| i.caminho_relativo).collect();
        let manifesto = criar(&base, &s.0.join("b.zip"), &marcados).expect("criar");
        let do_audio = manifesto
            .itens
            .iter()
            .filter(|i| i.caminho == "obra-a/gravacao.wav");
        assert_eq!(do_audio.count(), 1);
    }
}

/// Pessoas e formações no backup (ADR-0067 §7).
#[cfg(test)]
mod testes_das_pessoas {
    use super::*;
    use crate::comunidade::{
        listar_comunidade, salvar_formacao, salvar_pessoa, vincular_dispositivo,
    };

    const CHAVE: &str = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa";

    struct Scratch(PathBuf);
    impl Scratch {
        fn novo(nome: &str) -> Self {
            let base = std::env::temp_dir().join(format!(
                "kentron-pessoas-backup-{}-{nome}",
                std::process::id()
            ));
            let _ = std::fs::remove_dir_all(&base);
            std::fs::create_dir_all(&base).expect("scratch");
            Self(base)
        }
        /// Uma biblioteca com estas pessoas, na ordem (`p-1`, `p-2`, …).
        fn com(&self, pasta: &str, nomes: &[&str]) -> PathBuf {
            let base = self.0.join(pasta);
            std::fs::create_dir_all(&base).expect("pasta");
            for nome in nomes {
                salvar_pessoa(
                    texto(&base),
                    None,
                    (*nome).to_owned(),
                    vec!["+55 11 0000-0000".to_owned()],
                    vec![],
                    vec!["voz".to_owned()],
                    None,
                    false,
                    false,
                )
                .expect("pessoa");
            }
            base
        }
        fn backup_de(&self, base: &Path) -> PathBuf {
            let zip = self.0.join("backup.zip");
            criar(base, &zip, &[comunidade::ARQUIVO.to_owned()]).expect("criar");
            zip
        }
    }
    impl Drop for Scratch {
        fn drop(&mut self) {
            let _ = std::fs::remove_dir_all(&self.0);
        }
    }

    fn texto(base: &Path) -> String {
        base.to_string_lossy().into_owned()
    }
    fn vincular(base: &Path, pessoa: &str) {
        vincular_dispositivo(texto(base), CHAVE.to_owned(), pessoa.to_owned(), None)
            .expect("vínculo");
    }
    fn nomes_em(base: &Path) -> Vec<String> {
        let vista = listar_comunidade(texto(base)).expect("comunidade");
        vista.pessoas.into_iter().map(|p| p.nome).collect()
    }
    fn vinculos_em(base: &Path) -> usize {
        listar_comunidade(texto(base))
            .expect("comunidade")
            .dispositivos
            .len()
    }
    /// Um ZIP com manifesto correto e o conteúdo que o teste quiser.
    fn zip_forjado(s: &Scratch, conteudo: &[u8]) -> PathBuf {
        zip_forjado_em(s, comunidade::ARQUIVO, conteudo)
    }
    fn zip_forjado_em(s: &Scratch, nome: &str, conteudo: &[u8]) -> PathBuf {
        let caminho = s.0.join("forjado.zip");
        let manifesto = Manifesto {
            esquema: ESQUEMA,
            criado_em: "2026-12-25T00:00:00Z".to_owned(),
            programa: "teste".to_owned(),
            itens: vec![EntradaDoManifesto {
                caminho: nome.to_owned(),
                bytes: conteudo.len() as u64,
                sha256: sha256_dos_bytes(conteudo),
                metodo: "store".to_owned(),
            }],
        };
        let mut zip = ZipWriter::new(std::fs::File::create(&caminho).expect("zip"));
        let json = serde_json::to_vec(&manifesto).expect("manifesto");
        for (nome, bytes) in [("manifest.json", json.as_slice()), (nome, conteudo)] {
            zip.start_file(nome, SimpleFileOptions::default())
                .expect("entrada");
            zip.write_all(bytes).expect("bytes");
        }
        zip.finish().expect("fechar");
        caminho
    }

    #[test]
    fn pessoas_contatos_e_formacoes_voltam_num_aparelho_novo() {
        let s = Scratch::novo("volta");
        let base = s.com("lib", &["Ana", "Beto"]);
        salvar_formacao(
            texto(&base),
            None,
            "banda".to_owned(),
            "Domingo".to_owned(),
            vec!["p-1".to_owned(), "p-2".to_owned()],
        )
        .expect("formação");
        let item = selecionar(&base).expect("catálogo").remove(0);
        assert_eq!(
            (item.categoria.as_str(), item.nome.as_str()),
            ("pessoas", "Ana, Beto")
        );
        let zip = s.backup_de(&base);
        let novo = s.0.join("novo");
        let previa = conferir(&novo, &zip).expect("prévia");
        assert_eq!(previa.novos, vec![comunidade::ARQUIVO.to_owned()]);
        assert_eq!(previa.itens[0].nome, "Ana, Beto");
        aplicar(&novo, &zip, &[]).expect("aplicar");
        assert_eq!(
            listar_comunidade(texto(&novo)).expect("novo"),
            listar_comunidade(texto(&base)).expect("origem")
        );
    }

    #[test]
    fn a_chave_do_aparelho_nao_vai_no_backup() {
        let s = Scratch::novo("sem-chave");
        let base = s.com("lib", &["Ana"]);
        vincular(&base, "p-1");
        let zip = s.backup_de(&base);
        let mut arquivo = ZipArchive::new(std::fs::File::open(&zip).expect("zip")).expect("zip");
        for i in 0..arquivo.len() {
            let mut lido = String::new();
            arquivo
                .by_index(i)
                .expect("entrada")
                .read_to_string(&mut lido)
                .expect("texto");
            assert!(!lido.contains(CHAVE), "{lido}");
        }
        // E o vínculo daqui não faz o mesmo backup parecer diferente.
        let previa = conferir(&base, &zip).expect("prévia");
        assert_eq!(previa.iguais, vec![comunidade::ARQUIVO.to_owned()]);
    }

    #[test]
    fn pessoas_diferentes_perguntam_antes_de_trocar() {
        let s = Scratch::novo("pergunta");
        let zip = s.backup_de(&s.com("lib", &["Ana"]));
        let outro = s.com("outro", &["Caio"]);
        assert_eq!(conferir(&outro, &zip).expect("prévia").conflitos.len(), 1);

        let r = aplicar(&outro, &zip, &[]).expect("aplicar");
        assert_eq!(r.mantidos, vec![comunidade::ARQUIVO.to_owned()]);
        assert_eq!(nomes_em(&outro), ["Caio"]);

        aplicar(&outro, &zip, &[comunidade::ARQUIVO.to_owned()]).expect("trocar");
        assert_eq!(nomes_em(&outro), ["Ana"]);
    }

    #[test]
    fn o_aparelho_segue_ligado_so_a_mesma_pessoa() {
        let s = Scratch::novo("vinculo");
        let zip = s.backup_de(&s.com("lib", &["Ana", "Beto"]));
        let trocar = [comunidade::ARQUIVO.to_owned()];

        let da_ana = s.com("da-ana", &["Ana"]);
        vincular(&da_ana, "p-1");
        aplicar(&da_ana, &zip, &trocar).expect("trocar");
        assert_eq!(vinculos_em(&da_ana), 1);

        // Aqui o `p-1` é o Caio: o aparelho dele não pode virar o aparelho da Ana.
        let do_caio = s.com("do-caio", &["Caio"]);
        vincular(&do_caio, "p-1");
        aplicar(&do_caio, &zip, &trocar).expect("trocar");
        assert_eq!(vinculos_em(&do_caio), 0);
    }

    #[test]
    fn um_backup_forjado_nao_liga_aparelho_a_ninguem() {
        let s = Scratch::novo("forjado");
        let zip = zip_forjado(
            &s,
            format!(
                r#"{{"pessoas":[{{"id":"p-1","nome":"Ana"}}],"vinculos":[{{"chave_aparelho":"{CHAVE}","pessoa_id":"p-1"}}]}}"#
            )
            .as_bytes(),
        );
        let novo = s.0.join("novo");
        aplicar(&novo, &zip, &[]).expect("aplicar");
        assert_eq!(nomes_em(&novo), ["Ana"]);
        assert_eq!(vinculos_em(&novo), 0);
    }

    /// O arquivo das pessoas com outra grafia seria gravado como veio, com vínculos: o
    /// disco do Mac e o do Windows não distinguem maiúsculas, e `./x` é `x` em todos.
    #[test]
    fn as_pessoas_com_outra_grafia_no_backup_nao_passam_por_fora() {
        let s = Scratch::novo("outra-grafia");
        let base = s.com("lib", &["Ana"]);
        let antes = std::fs::read(base.join(comunidade::ARQUIVO)).expect("antes");
        let conteudo = format!(
            r#"{{"schema_version":1,"pessoas":[{{"id":"p-1","nome":"Outra"}}],"dispositivos":[{{"chave_aparelho":"{CHAVE}","pessoa_id":"p-1"}}]}}"#
        );
        for nome in [
            "./comunidade.json",
            "././comunidade.json",
            "COMUNIDADE.JSON",
            "comunidade.json.",
            "library.json",
            "./library.json",
            ".removidas/meta.json",
            "./.Removidas/meta.json",
        ] {
            let zip = zip_forjado_em(&s, nome, conteudo.as_bytes());
            conferir(&base, &zip).expect_err(nome);
            aplicar(&base, &zip, &[nome.to_owned()]).expect_err(nome);
            assert_eq!(
                std::fs::read(base.join(comunidade::ARQUIVO)).expect("depois"),
                antes,
                "{nome}"
            );
            assert!(!base.join("library.json").exists(), "{nome}");
        }
    }

    #[test]
    fn pessoas_sem_sentido_no_backup_sao_dano_e_nada_e_escrito() {
        let s = Scratch::novo("sem-sentido");
        let novo = s.0.join("novo");
        for ruim in [
            "isto não é json",
            r#"{"pessoas":[{"id":"p-1","nome":" "}]}"#,
            r#"{"pessoas":[{"id":"p-1","nome":"A"},{"id":"p-1","nome":"B"}]}"#,
        ] {
            let zip = zip_forjado(&s, ruim.as_bytes());
            let previa = conferir(&novo, &zip).expect("prévia");
            assert!(!previa.pode_aplicar(), "{ruim}");
            aplicar(&novo, &zip, &[]).expect_err("tem de recusar");
            assert!(!novo.join(comunidade::ARQUIVO).exists());
        }
    }

    #[test]
    fn arquivo_local_ilegivel_nao_some_calado_nem_impede_o_resto() {
        let s = Scratch::novo("ilegivel");
        let base = s.com("lib", &[]);
        std::fs::write(base.join(comunidade::ARQUIVO), "{quebrado").expect("arquivo");
        std::fs::create_dir_all(base.join("setlists")).expect("dir");
        std::fs::write(base.join("setlists/culto.json"), "{}").expect("evento");

        let itens = selecionar(&base).expect("catálogo");
        assert!(itens.iter().any(|i| i.categoria == "pessoas"), "{itens:?}");
        let zip = s.0.join("b.zip");
        criar(&base, &zip, &["setlists/culto.json".to_owned()]).expect("sem as pessoas, sai");
        let erro = criar(&base, &zip, &[comunidade::ARQUIVO.to_owned()]).expect_err("avisa");
        assert!(erro.contains("comunidade ilegível"), "{erro}");
    }

    #[test]
    fn sem_ninguem_cadastrado_nao_ha_linha_de_pessoas() {
        let s = Scratch::novo("ninguem");
        let base = s.com("lib", &[]);
        std::fs::write(base.join(comunidade::ARQUIVO), "{}").expect("arquivo");
        assert!(selecionar(&base).expect("catálogo").is_empty());
    }
}
