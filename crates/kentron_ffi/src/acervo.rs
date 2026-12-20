//! Pasta padrão do app para importar/exportar áudio, com deduplicação por
//! conteúdo (ADR-0025: a identidade do áudio é o sha256).
//!
//! O acervo fica em `<raiz do app>/acervo` (ao lado de `library/`). Três modos
//! de importação de uma pasta:
//! - `Manter`: o áudio fica onde está; a biblioteca copia só os metadados
//!   (título/artista/álbum/ano/faixa) e o vínculo com o caminho original.
//! - `Copiar`: copia cada áudio único para `<acervo>/<sha256>.<ext>` (duplica o
//!   arquivo; o original fica onde está).
//! - `Mover`: move cada áudio único para o acervo (o original some do lugar;
//!   outros players deixam de encontrá-lo lá).
//!
//! A **deduplicação** é por sha256: um arquivo cujo conteúdo já está na
//! biblioteca ou no acervo não é copiado/movido nem indexado de novo — entra em
//! `repetidas`. A varredura é recursiva e ordenada; formatos reconhecidos:
//! mp3, m4a, flac, wav e ogg. Tags ID3v2 (título/artista/álbum/ano/faixa) são
//! lidas dos mp3; sem tag o título vem do nome do arquivo (sem o sufixo de
//! bitrate) e o artista da pasta-mãe.

use std::collections::HashSet;
use std::fs;
use std::path::{Path, PathBuf};

use crate::bridge::{editar_obra, hash_do_arquivo, salvar_gravacao_na_biblioteca};

/// Como o áudio entra no acervo (ver o cabeçalho do módulo).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ModoDeImportacao {
    Manter,
    Copiar,
    Mover,
}

/// O que a importação de uma pasta fez.
#[derive(Debug, Clone)]
pub struct ResumoDaImportacao {
    /// Caminho do acervo padrão (`<raiz>/acervo`).
    pub pasta_padrao: String,
    /// Obras novas indexadas na biblioteca.
    pub importadas: u32,
    /// Conteúdos já presentes (biblioteca, acervo ou outra cópia do lote).
    pub repetidas: u32,
    /// Arquivos copiados para o acervo (modo `Copiar`).
    pub copiadas: u32,
    /// Arquivos movidos para o acervo (modo `Mover`).
    pub movidas: u32,
    /// Arquivos que falharam (o motivo vai em `erros`).
    pub falhas: u32,
    pub erros: Vec<String>,
}

/// A pasta padrão de import/export do app: `<pai de base_dir>/acervo`
/// (`~/.kentron/acervo` no uso real; nos testes, o pai do diretório passado).
#[must_use]
pub fn pasta_padrao_do_acervo(base_dir: String) -> String {
    let base = Path::new(&base_dir);
    base.parent()
        .unwrap_or(base)
        .join("acervo")
        .to_string_lossy()
        .into_owned()
}

fn extensao_audio(path: &Path) -> Option<String> {
    let ext = path.extension()?.to_str()?.to_ascii_lowercase();
    matches!(ext.as_str(), "mp3" | "m4a" | "flac" | "wav" | "ogg").then_some(ext)
}

/// Percorre `dir` recursivamente atrás de áudio. Segue link simbólico de pasta (a música do
/// músico costuma morar atrás de um), mas **cada pasta real é visitada uma vez só**: um link que
/// volta para um ancestral não reentra (sem isso, dois links assim multiplicavam a varredura
/// por nível — 5,9 s com dois links, medido — até o limite de links do sistema).
fn varrer(
    dir: &Path,
    saida: &mut Vec<PathBuf>,
    visitadas: &mut std::collections::HashSet<PathBuf>,
) -> Result<(), String> {
    let real =
        fs::canonicalize(dir).map_err(|e| format!("erro ao resolver {}: {e}", dir.display()))?;
    if !visitadas.insert(real) {
        return Ok(());
    }
    let mut entradas: Vec<PathBuf> = fs::read_dir(dir)
        .map_err(|e| format!("erro ao listar {}: {e}", dir.display()))?
        .filter_map(Result::ok)
        .map(|e| e.path())
        .filter(|p| {
            !p.file_name()
                .and_then(|n| n.to_str())
                .is_some_and(|n| n.starts_with('.'))
        })
        .collect();
    entradas.sort();
    for p in entradas {
        if p.is_dir() {
            varrer(&p, saida, visitadas)?;
        } else if extensao_audio(&p).is_some() {
            saida.push(p);
        }
    }
    Ok(())
}

fn titulo_do_nome(path: &Path) -> String {
    let mut nome = path
        .file_stem()
        .and_then(|s| s.to_str())
        .unwrap_or("Gravação")
        .trim()
        .to_owned();
    // remove o sufixo de bitrate do arquivo: "- (130k)", "-(134k)", "-(k)"
    if nome.ends_with(')') {
        if let Some(pos) = nome.rfind("-(") {
            let dentro = &nome[pos + 2..nome.len() - 1];
            if dentro.ends_with('k') || dentro.ends_with("kbps") {
                nome.truncate(pos);
                nome = nome.trim_end_matches([' ', '-', '_']).to_owned();
            }
        }
    }
    if nome.trim().is_empty() {
        "Gravação".to_owned()
    } else {
        nome.trim().to_owned()
    }
}

fn hashes_da_biblioteca(base_dir: &Path) -> Result<HashSet<String>, String> {
    let library = notation_bundle::bundle_store::load_library(base_dir)
        .map_err(|e| format!("erro ao ler a biblioteca: {e}"))?;
    Ok(library
        .iter()
        .filter_map(|b| b.versao().gravacao().map(|g| g.hash().to_owned()))
        .collect())
}

fn metadados_do_arquivo(
    caminho: &Path,
    origem_raiz: &Path,
) -> (
    String,
    Option<String>,
    Option<String>,
    Option<u16>,
    Option<u16>,
) {
    let mut titulo = titulo_do_nome(caminho);
    let mut artista: Option<String> = None;
    let mut album: Option<String> = None;
    let mut ano: Option<u16> = None;
    let mut faixa: Option<u16> = None;
    let ext = caminho
        .extension()
        .and_then(|e| e.to_str())
        .map(str::to_ascii_lowercase);
    let tags = match ext.as_deref() {
        Some("mp3") => crate::id3::ler_tags(caminho).ok(),
        Some("m4a" | "mp4") => crate::id3::ler_tags_mp4(caminho).ok(),
        _ => None,
    };
    if let Some(tags) = tags {
        if let Some(t) = tags.titulo.filter(|s| !s.trim().is_empty()) {
            titulo = t.trim().to_owned();
        }
        artista = tags
            .artista
            .filter(|s| !s.trim().is_empty())
            .map(|s| s.trim().to_owned());
        album = tags
            .album
            .filter(|s| !s.trim().is_empty())
            .map(|s| s.trim().to_owned());
        ano = tags.ano.and_then(|s| s.trim().get(..4)?.parse().ok());
        faixa = tags
            .faixa
            .and_then(|s| s.split('/').next()?.trim().parse().ok());
    }
    if artista.is_none() {
        if let Some(pai) = caminho.parent() {
            if pai != origem_raiz {
                if let Some(nome) = pai.file_name().and_then(|s| s.to_str()) {
                    if !nome.trim().is_empty() {
                        artista = Some(nome.trim().to_owned());
                    }
                }
            }
        }
    }
    (titulo, artista, album, ano, faixa)
}

/// Importa os áudios de `origem` para a biblioteca de `base_dir` no modo dado,
/// deduplicando por sha256 (ver o cabeçalho do módulo).
///
/// # Errors
///
/// Origem inexistente/não-diretório, biblioteca ilegível, ou falha ao criar o
/// acervo. Falhas por arquivo são contadas em `falhas`/`erros` sem abortar o
/// lote; os caminhos e textos são do sistema local (sem rede).
pub fn importar_pasta_de_audios(
    base_dir: String,
    origem: String,
    modo: ModoDeImportacao,
) -> Result<ResumoDaImportacao, String> {
    let base = Path::new(&base_dir);
    let origem_dir = Path::new(&origem);
    if !origem_dir.is_dir() {
        return Err(format!("a pasta de origem não existe: {origem}"));
    }
    let pasta = pasta_padrao_do_acervo(base_dir.clone());
    if modo != ModoDeImportacao::Manter {
        fs::create_dir_all(&pasta).map_err(|e| format!("erro ao criar o acervo {pasta}: {e}"))?;
    }
    let mut vistos = hashes_da_biblioteca(base)?;
    let mut arquivos = Vec::new();
    varrer(
        origem_dir,
        &mut arquivos,
        &mut std::collections::HashSet::new(),
    )?;
    let mut resumo = ResumoDaImportacao {
        pasta_padrao: pasta.clone(),
        importadas: 0,
        repetidas: 0,
        copiadas: 0,
        movidas: 0,
        falhas: 0,
        erros: Vec::new(),
    };
    for arquivo in arquivos {
        let arquivo_str = arquivo.to_string_lossy().into_owned();
        let hash = match hash_do_arquivo(&arquivo_str) {
            Ok(h) => h,
            Err(e) => {
                resumo.falhas += 1;
                resumo.erros.push(format!("{}: {e}", arquivo.display()));
                continue;
            }
        };
        if !vistos.insert(hash.clone()) {
            resumo.repetidas += 1;
            continue;
        }
        let ext = extensao_audio(&arquivo).unwrap_or_else(|| "audio".to_owned());
        let destino = Path::new(&pasta).join(format!("{hash}.{ext}"));
        let caminho_registro: String = match modo {
            ModoDeImportacao::Manter => arquivo_str,
            ModoDeImportacao::Copiar => {
                if destino.exists() {
                    resumo.repetidas += 1;
                    continue;
                }
                if let Err(e) = fs::copy(&arquivo, &destino) {
                    resumo.falhas += 1;
                    resumo
                        .erros
                        .push(format!("{}: cópia falhou: {e}", arquivo.display()));
                    continue;
                }
                resumo.copiadas += 1;
                destino.to_string_lossy().into_owned()
            }
            ModoDeImportacao::Mover => {
                if destino.exists() {
                    resumo.repetidas += 1;
                    continue;
                }
                let movido = fs::rename(&arquivo, &destino).or_else(|_| {
                    fs::copy(&arquivo, &destino).and_then(|_| fs::remove_file(&arquivo))
                });
                if let Err(e) = movido {
                    resumo.falhas += 1;
                    resumo
                        .erros
                        .push(format!("{}: mover falhou: {e}", arquivo.display()));
                    continue;
                }
                resumo.movidas += 1;
                destino.to_string_lossy().into_owned()
            }
        };
        let (titulo, artista, album, ano, faixa) = metadados_do_arquivo(&arquivo, origem_dir);
        match salvar_gravacao_na_biblioteca(
            base_dir.clone(),
            caminho_registro,
            titulo.clone(),
            None,
            None,
        ) {
            Ok(obra) => {
                if artista.is_some() || album.is_some() || ano.is_some() || faixa.is_some() {
                    if let Err(e) = editar_obra(
                        base_dir.clone(),
                        obra.id,
                        titulo,
                        artista,
                        album,
                        ano,
                        faixa,
                        None,
                    ) {
                        resumo.falhas += 1;
                        resumo
                            .erros
                            .push(format!("{}: metadados: {e}", arquivo.display()));
                        continue;
                    }
                }
                resumo.importadas += 1;
            }
            Err(e) => {
                resumo.falhas += 1;
                resumo.erros.push(format!("{}: {e}", arquivo.display()));
            }
        }
    }
    Ok(resumo)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::atomic::{AtomicUsize, Ordering};

    static SEQ: AtomicUsize = AtomicUsize::new(0);

    struct Temp(PathBuf);
    impl Temp {
        fn new(nome: &str) -> Self {
            let n = SEQ.fetch_add(1, Ordering::Relaxed);
            let p = std::env::temp_dir()
                .join(format!("kentron-acervo-{nome}-{}-{n}", std::process::id()));
            let _ = fs::remove_dir_all(&p);
            fs::create_dir_all(&p).unwrap();
            Self(p)
        }
    }
    impl Drop for Temp {
        fn drop(&mut self) {
            let _ = fs::remove_dir_all(&self.0);
        }
    }

    fn biblioteca_vazia(dir: &Path) {
        let _ = fs::create_dir_all(dir);
        notation_bundle::bundle_store::save_library(dir, &notation_bundle::bundle::Library::new())
            .unwrap();
    }

    fn escrever_mp3(caminho: &Path, dados: &[u8]) {
        fs::create_dir_all(caminho.parent().unwrap()).unwrap();
        fs::write(caminho, dados).unwrap();
    }

    #[test]
    fn acervo_padrao_e_irmao_da_biblioteca() {
        let p = pasta_padrao_do_acervo("/x/raiz/library".to_owned());
        assert_eq!(p, "/x/raiz/acervo");
    }

    #[test]
    fn importar_manter_deduplica_por_conteudo_e_preserva_origem() {
        let raiz = Temp::new("manter");
        let base = raiz.0.join("library");
        biblioteca_vazia(&base);
        let origem = raiz.0.join("origem");
        escrever_mp3(
            &origem.join("Artista").join("Musica-(130k).mp3"),
            b"conteudo-a",
        );
        escrever_mp3(&origem.join("Outra").join("Copia.mp3"), b"conteudo-a");
        let r = importar_pasta_de_audios(
            base.to_string_lossy().into_owned(),
            origem.to_string_lossy().into_owned(),
            ModoDeImportacao::Manter,
        )
        .unwrap();
        assert_eq!((r.importadas, r.repetidas, r.falhas), (1, 1, 0));
        assert!(origem.join("Artista").join("Musica-(130k).mp3").exists());
        assert!(!acervo(&raiz.0).exists(), "manter não cria o acervo");
        // reimportar a mesma pasta: tudo repetido, nada novo
        let r2 = importar_pasta_de_audios(
            base.to_string_lossy().into_owned(),
            origem.to_string_lossy().into_owned(),
            ModoDeImportacao::Manter,
        )
        .unwrap();
        assert_eq!(r2.importadas, 0);
        assert_eq!(r2.repetidas, 2);
        let library = notation_bundle::bundle_store::load_library(&base).unwrap();
        let obras: Vec<_> = library.iter().collect();
        assert_eq!(obras.len(), 1);
        assert_eq!(obras[0].title(), "Musica");
        assert_eq!(obras[0].artist(), Some("Artista"));
    }

    fn acervo(raiz: &Path) -> PathBuf {
        raiz.join("acervo")
    }

    #[test]
    fn copiar_leva_para_o_acervo_por_hash_e_deduplica() {
        let raiz = Temp::new("copiar");
        let base = raiz.0.join("library");
        biblioteca_vazia(&base);
        let origem = raiz.0.join("origem");
        escrever_mp3(&origem.join("Musica.mp3"), b"conteudo-copiar");
        let r = importar_pasta_de_audios(
            base.to_string_lossy().into_owned(),
            origem.to_string_lossy().into_owned(),
            ModoDeImportacao::Copiar,
        )
        .unwrap();
        assert_eq!(
            (r.importadas, r.repetidas, r.copiadas, r.movidas),
            (1, 0, 1, 0)
        );
        assert!(origem.join("Musica.mp3").exists(), "o original fica");
        let copias: Vec<_> = fs::read_dir(acervo(&raiz.0))
            .unwrap()
            .filter_map(Result::ok)
            .collect();
        assert_eq!(copias.len(), 1);
        assert!(copias[0].file_name().to_string_lossy().ends_with(".mp3"));
        let r2 = importar_pasta_de_audios(
            base.to_string_lossy().into_owned(),
            origem.to_string_lossy().into_owned(),
            ModoDeImportacao::Copiar,
        )
        .unwrap();
        assert_eq!((r2.importadas, r2.repetidas, r2.copiadas), (0, 1, 0));
    }

    #[cfg(unix)]
    #[test]
    fn laco_de_link_simbolico_na_origem_nao_derruba_a_importacao() {
        // Uma pasta que aponta de volta para um ancestral (comum em pastas sincronizadas)
        // não pode fazer a varredura reentrar nela sem fim nem abortar o lote inteiro.
        let raiz = Temp::new("laco");
        let base = raiz.0.join("library");
        biblioteca_vazia(&base);
        let origem = raiz.0.join("origem");
        escrever_mp3(&origem.join("Musica.mp3"), b"conteudo-laco");
        std::os::unix::fs::symlink(&origem, origem.join("volta")).unwrap();
        std::os::unix::fs::symlink(&origem, origem.join("volta-2")).unwrap();
        let r = importar_pasta_de_audios(
            base.to_string_lossy().into_owned(),
            origem.to_string_lossy().into_owned(),
            ModoDeImportacao::Manter,
        )
        .expect("o laço não derruba o lote");
        // Cada pasta real é visitada uma vez: o arquivo aparece uma só vez (nenhuma "repetida").
        assert_eq!((r.importadas, r.repetidas, r.falhas), (1, 0, 0));
    }

    #[test]
    fn mover_tira_da_origem_e_deduplica() {
        let raiz = Temp::new("mover");
        let base = raiz.0.join("library");
        biblioteca_vazia(&base);
        let origem = raiz.0.join("origem");
        escrever_mp3(&origem.join("Mover.mp3"), b"conteudo-mover");
        let r = importar_pasta_de_audios(
            base.to_string_lossy().into_owned(),
            origem.to_string_lossy().into_owned(),
            ModoDeImportacao::Mover,
        )
        .unwrap();
        assert_eq!((r.importadas, r.repetidas, r.movidas), (1, 0, 1));
        assert!(!origem.join("Mover.mp3").exists());
        assert_eq!(fs::read_dir(acervo(&raiz.0)).unwrap().count(), 1);
    }
}
