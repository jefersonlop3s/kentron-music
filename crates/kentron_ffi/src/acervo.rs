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
//! mp3, m4a, flac, wav e ogg. **Opus e WavPack são recusados com o motivo**
//! (sem decodificador publicado; E-007 B2), nunca ignorados em silêncio. Tags ID3v2 (título/artista/álbum/ano/faixa) são
//! lidas dos mp3; sem tag o título vem do nome do arquivo (sem o sufixo de
//! bitrate) e o artista da pasta-mãe.

use std::collections::HashSet;
use std::fs;
use std::path::{Path, PathBuf};
use std::sync::{LazyLock, Mutex};

use crate::bridge::{editar_obra, hash_do_arquivo, salvar_gravacao_na_biblioteca};
use crate::frb_generated::StreamSink;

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
    /// Arquivos que falharam (o nome e o motivo vão em `erros`).
    pub falhas: u32,
    pub erros: Vec<ArquivoComFalha>,
    /// Arquivos de áudio achados na pasta.
    pub total: u32,
    /// A pessoa pediu para parar: o que já entrou fica, o resto não foi lido.
    pub parada: bool,
}

impl ResumoDaImportacao {
    fn falhou(&mut self, arquivo: &Path, formato_recusado: bool, motivo: String) {
        self.falhas += 1;
        self.erros
            .push(falha_do_arquivo(arquivo, formato_recusado, motivo));
    }
}

fn falha_do_arquivo(arquivo: &Path, formato_recusado: bool, motivo: String) -> ArquivoComFalha {
    ArquivoComFalha {
        nome: arquivo.file_name().map_or_else(
            || arquivo.to_string_lossy().into_owned(),
            |n| n.to_string_lossy().into_owned(),
        ),
        formato_recusado,
        motivo,
    }
}

/// Um arquivo que não entrou, com o motivo.
#[derive(Debug, Clone)]
pub struct ArquivoComFalha {
    /// Só o nome do arquivo, sem a pasta.
    pub nome: String,
    /// `true` quando o formato é recusado (Opus/WavPack): converter resolve.
    pub formato_recusado: bool,
    /// O motivo técnico.
    pub motivo: String,
}

/// O andamento da importação de uma pasta. O último evento traz `resumo` ou
/// `erro`; os outros dizem qual arquivo está sendo lido.
#[derive(Debug, Clone)]
pub struct ProgressoDaImportacao {
    /// O arquivo de agora, contado a partir de 1.
    pub atual: u32,
    pub total: u32,
    /// O nome do arquivo de agora, sem a pasta e sem a extensão.
    pub nome: String,
    pub resumo: Option<ResumoDaImportacao>,
    pub erro: Option<String>,
}

/// As importações que a pessoa mandou parar, pelo pedido que a tela criou. Uma
/// marca por pedido (e não uma só) para o “parar” que chega antes de a
/// importação começar não se perder nem parar a próxima.
static PARADAS: LazyLock<Mutex<HashSet<String>>> = LazyLock::new(|| Mutex::new(HashSet::new()));

fn paradas() -> std::sync::MutexGuard<'static, HashSet<String>> {
    PARADAS
        .lock()
        .unwrap_or_else(std::sync::PoisonError::into_inner)
}

/// Pede para parar a importação `pedido` depois do arquivo que está em curso.
/// O que já entrou na biblioteca fica.
pub fn parar_importacao_da_pasta(pedido: String) {
    paradas().insert(pedido);
}

/// Quantos áudios a pasta tem, contando as subpastas.
///
/// # Errors
///
/// Pasta inexistente ou ilegível.
pub fn contar_audios_da_pasta(origem: String) -> Result<u32, String> {
    let origem_dir = Path::new(&origem);
    if !origem_dir.is_dir() {
        return Err(format!("a pasta de origem não existe: {origem}"));
    }
    let mut arquivos = Vec::new();
    varrer(origem_dir, &mut arquivos, &mut HashSet::new())?;
    Ok(u32::try_from(arquivos.len()).unwrap_or(u32::MAX))
}

/// Como [`importar_pasta_de_audios`], avisando cada arquivo por um `Stream` do
/// Dart e parando quando [`parar_importacao_da_pasta`] recebe o mesmo `pedido`.
pub fn importar_pasta_com_progresso(
    base_dir: String,
    origem: String,
    modo: ModoDeImportacao,
    pedido: String,
    sink: StreamSink<ProgressoDaImportacao>,
) {
    let resultado = importar_pasta(
        base_dir,
        origem,
        modo,
        &mut |atual, total, nome| {
            // Se o Dart fechou o stream, a importação segue; só o aviso se perde.
            let _ = sink.add(ProgressoDaImportacao {
                atual,
                total,
                nome,
                resumo: None,
                erro: None,
            });
        },
        &|| paradas().contains(&pedido),
    );
    paradas().remove(&pedido);
    let (resumo, erro) = match resultado {
        Ok(resumo) => (Some(resumo), None),
        Err(erro) => (None, Some(erro)),
    };
    let _ = sink.add(ProgressoDaImportacao {
        atual: 0,
        total: resumo.as_ref().map_or(0, |r| r.total),
        nome: String::new(),
        resumo,
        erro,
    });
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
    // `opus` e `wv` entram na varredura só para serem **recusados com motivo**
    // (ver `recusa_do_arquivo`); sumir em silêncio deixaria o usuário sem saber.
    matches!(
        ext.as_str(),
        "mp3" | "m4a" | "flac" | "wav" | "ogg" | "opus" | "wv"
    )
    .then_some(ext)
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
    let nome = path
        .file_stem()
        .and_then(|s| s.to_str())
        .map(crate::titulo::titulo_do_arquivo)
        .unwrap_or_default();
    if nome.trim().is_empty() {
        "Gravação".to_owned()
    } else {
        nome
    }
}

/// O motivo de recusar um arquivo de áudio **antes** de importar: Opus e
/// WavPack (E-007 B2), reconhecidos pelo conteúdo, ou pela extensão quando o
/// arquivo nem abre. `None` = pode seguir.
fn recusa_do_arquivo(path: &Path) -> Option<String> {
    use std::io::Read;
    let mut cabeca = Vec::with_capacity(8192);
    let leu = fs::File::open(path)
        .and_then(|f| f.take(8192).read_to_end(&mut cabeca))
        .is_ok();
    if leu {
        if let Some(motivo) = mir_engine::decode::formato_recusado(&cabeca) {
            return Some(motivo);
        }
    }
    match extensao_audio(path).as_deref() {
        Some("opus") => Some(
            "Opus não é suportado: o decodificador não existe publicado na biblioteca de áudio; converta o arquivo para FLAC, M4A, MP3 ou WAV (o produto não embarca conversor, ADR-0016)".to_owned(),
        ),
        Some("wv") => Some(
            "WavPack não é suportado: o decodificador não existe na biblioteca de áudio; converta o arquivo para FLAC, M4A, MP3 ou WAV (o produto não embarca conversor, ADR-0016)".to_owned(),
        ),
        _ => None,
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
    importar_pasta(base_dir, origem, modo, &mut |_, _, _| {}, &|| false)
}

/// O laço da importação: `avisar` recebe o arquivo de agora (contado a partir
/// de 1), o total e o nome; `parar` é perguntado antes de cada arquivo.
fn importar_pasta(
    base_dir: String,
    origem: String,
    modo: ModoDeImportacao,
    avisar: &mut dyn FnMut(u32, u32, String),
    parar: &dyn Fn() -> bool,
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
        total: u32::try_from(arquivos.len()).unwrap_or(u32::MAX),
        parada: false,
    };
    for (indice, arquivo) in arquivos.into_iter().enumerate() {
        if parar() {
            resumo.parada = true;
            break;
        }
        avisar(
            u32::try_from(indice + 1).unwrap_or(u32::MAX),
            resumo.total,
            titulo_do_nome(&arquivo),
        );
        let arquivo_str = arquivo.to_string_lossy().into_owned();
        if let Some(motivo) = recusa_do_arquivo(&arquivo) {
            resumo.falhou(&arquivo, true, motivo);
            continue;
        }
        let hash = match hash_do_arquivo(&arquivo_str) {
            Ok(h) => h,
            Err(e) => {
                resumo.falhou(&arquivo, false, e);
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
                    resumo.falhou(&arquivo, false, format!("cópia falhou: {e}"));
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
                    resumo.falhou(&arquivo, false, format!("mover falhou: {e}"));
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
                        resumo.falhou(&arquivo, false, format!("metadados: {e}"));
                        continue;
                    }
                }
                resumo.importadas += 1;
            }
            Err(e) => {
                resumo.falhou(&arquivo, false, e);
            }
        }
    }
    Ok(resumo)
}

// ── Lote de áudio do usuário casado com as obras da biblioteca (E-007 B2) ──
//
// O repertório do dono vem de uma planilha: as obras existem (título, artista,
// `Duration`) mas sem gravação. O lote de áudio que a ferramenta **do usuário**
// produziu (o `yt-dlp` do Open Video Downloader, ADR-0013) cai numa pasta. Aqui
// cada arquivo é casado com a obra pelo **nome** (título normalizado, E-007 A2)
// e conferido pela **duração**; o resultado é uma **proposta** que o usuário
// confirma, e só então o áudio é anexado, rotulado como extraído pelo usuário
// (o produto nunca baixa nem publica: escopo `grupo`, `pode_publicar` reprova).

/// O rótulo da gravação que veio do lote do usuário.
pub const ROTULO_EXTRAIDA_PELO_USUARIO: &str = "extraída pelo usuário";

/// Tolerância entre a duração do arquivo e a da obra: o maior entre 5 s e 4 %.
fn duracao_confere(arquivo_s: f32, obra_s: f32) -> bool {
    (arquivo_s - obra_s).abs() <= (obra_s * 0.04).max(5.0)
}

/// `m:ss` ou `h:mm:ss` em segundos; qualquer outra coisa é `None`.
fn segundos_da_duracao(texto: &str) -> Option<f32> {
    let partes: Vec<&str> = texto.trim().split(':').collect();
    let numeros: Option<Vec<u32>> = partes.iter().map(|p| p.trim().parse().ok()).collect();
    let numeros = numeros?;
    let total = match numeros.as_slice() {
        [m, s] if *s < 60 => m * 60 + s,
        [h, m, s] if *m < 60 && *s < 60 => h * 3600 + m * 60 + s,
        _ => return None,
    };
    (total > 0).then_some(total as f32)
}

/// A proposta para um arquivo do lote.
#[derive(Debug, Clone)]
pub struct CasamentoDeAudio {
    pub arquivo: String,
    pub obra_id: Option<String>,
    pub obra_titulo: Option<String>,
    /// `nome_e_duracao` · `so_nome` · `duracao_diverge` · `ambiguo` ·
    /// `repetido_no_lote` · `sem_obra` · `recusado`.
    pub situacao: String,
    pub duracao_arquivo_s: Option<f32>,
    pub duracao_obra_s: Option<f32>,
    pub motivo: String,
}

struct ObraSemAudio {
    id: String,
    titulo: String,
    chave: String,
    artista: String,
    duracao_s: Option<f32>,
}

fn obras_sem_gravacao(base: &Path) -> Result<Vec<ObraSemAudio>, String> {
    let library = notation_bundle::bundle_store::load_library(base)
        .map_err(|e| format!("erro ao ler a biblioteca: {e}"))?;
    Ok(library
        .iter()
        .filter(|b| b.versao().gravacao().is_none())
        .map(|b| {
            let meta = &b.song().metadata;
            let titulo = meta.get("title").cloned().unwrap_or_default();
            ObraSemAudio {
                id: b.id().as_str().to_owned(),
                chave: crate::titulo::chave_de_titulo(&titulo),
                titulo,
                artista: crate::titulo::chave_de_titulo(
                    meta.get("artist").map_or("", String::as_str),
                ),
                duracao_s: meta.get("duration").and_then(|d| segundos_da_duracao(d)),
            }
        })
        .collect())
}

/// Propõe, para cada áudio de `pasta`, a obra da biblioteca (ainda **sem**
/// gravação) a que ele pertence. **Não grava nada.**
///
/// Regras, na ordem: o título do arquivo (tag ou nome, sem o id do `yt-dlp` e
/// sem o bitrate) é normalizado como o da obra; sem obra com a mesma chave →
/// `sem_obra`; com mais de uma, o artista desempata e depois a duração; se
/// ainda sobrar mais de uma → `ambiguo`; com uma só, a duração confere
/// (`nome_e_duracao`), não confere (`duracao_diverge`, não se anexa sozinho) ou
/// a obra não tem duração (`so_nome`). Duas pastas/arquivos para a mesma obra:
/// o primeiro leva, os outros ficam `repetido_no_lote`.
///
/// # Errors
///
/// Pasta inexistente ou biblioteca ilegível. Falha por arquivo vira linha
/// `recusado` (Opus/WavPack) ou entra sem duração; nunca aborta o lote.
pub fn casar_lote_de_audio(
    base_dir: String,
    pasta: String,
) -> Result<Vec<CasamentoDeAudio>, String> {
    let origem = Path::new(&pasta);
    if !origem.is_dir() {
        return Err(format!("a pasta do lote não existe: {pasta}"));
    }
    let obras = obras_sem_gravacao(Path::new(&base_dir))?;
    let mut arquivos = Vec::new();
    varrer(origem, &mut arquivos, &mut HashSet::new())?;

    let mut tomadas: HashSet<String> = HashSet::new();
    let mut saida = Vec::with_capacity(arquivos.len());
    for arquivo in arquivos {
        let nome = arquivo.to_string_lossy().into_owned();
        let mut linha = CasamentoDeAudio {
            arquivo: nome,
            obra_id: None,
            obra_titulo: None,
            situacao: "sem_obra".to_owned(),
            duracao_arquivo_s: None,
            duracao_obra_s: None,
            motivo: String::new(),
        };
        if let Some(motivo) = recusa_do_arquivo(&arquivo) {
            linha.situacao = "recusado".to_owned();
            linha.motivo = motivo;
            saida.push(linha);
            continue;
        }
        let (titulo, artista, ..) = metadados_do_arquivo(&arquivo, origem);
        let chave = crate::titulo::chave_de_titulo(&titulo);
        let artista = crate::titulo::chave_de_titulo(artista.as_deref().unwrap_or(""));
        linha.duracao_arquivo_s = mir_engine::decode::duracao_s(&arquivo).ok();

        let mut candidatas: Vec<&ObraSemAudio> = obras
            .iter()
            .filter(|o| !chave.is_empty() && o.chave == chave)
            .collect();
        if candidatas.len() > 1 && !artista.is_empty() {
            let do_artista: Vec<&ObraSemAudio> = candidatas
                .iter()
                .copied()
                .filter(|o| o.artista == artista)
                .collect();
            if !do_artista.is_empty() {
                candidatas = do_artista;
            }
        }
        if candidatas.len() > 1 {
            if let Some(d) = linha.duracao_arquivo_s {
                let que_conferem: Vec<&ObraSemAudio> = candidatas
                    .iter()
                    .copied()
                    .filter(|o| o.duracao_s.is_some_and(|od| duracao_confere(d, od)))
                    .collect();
                if !que_conferem.is_empty() {
                    candidatas = que_conferem;
                }
            }
        }
        match candidatas.as_slice() {
            [] => linha.motivo = "nenhuma obra sem gravação tem este título".to_owned(),
            [obra] => {
                linha.obra_id = Some(obra.id.clone());
                linha.obra_titulo = Some(obra.titulo.clone());
                linha.duracao_obra_s = obra.duracao_s;
                if !tomadas.insert(obra.id.clone()) {
                    linha.situacao = "repetido_no_lote".to_owned();
                    linha.motivo =
                        "outro arquivo do lote já foi proposto para esta obra".to_owned();
                } else {
                    match (linha.duracao_arquivo_s, obra.duracao_s) {
                        (Some(a), Some(o)) if duracao_confere(a, o) => {
                            "nome_e_duracao".clone_into(&mut linha.situacao);
                            linha.motivo = format!("título igual e duração {a:.0} s ≈ {o:.0} s");
                        }
                        (Some(a), Some(o)) => {
                            "duracao_diverge".clone_into(&mut linha.situacao);
                            linha.motivo = format!(
                                "título igual, mas o arquivo tem {a:.0} s e a obra {o:.0} s; confirme antes de anexar"
                            );
                        }
                        _ => {
                            "so_nome".clone_into(&mut linha.situacao);
                            linha.motivo =
                                "título igual; sem duração para conferir (arquivo ou obra)"
                                    .to_owned();
                        }
                    }
                }
            }
            varias => {
                "ambiguo".clone_into(&mut linha.situacao);
                linha.motivo = format!(
                    "{} obras sem gravação têm este título e nem o artista nem a duração desempatam",
                    varias.len()
                );
            }
        }
        saida.push(linha);
    }
    Ok(saida)
}

/// Um arquivo do lote que o usuário confirmou para uma obra.
#[derive(Debug, Clone)]
pub struct ParDeAnexo {
    pub obra_id: String,
    pub arquivo: String,
}

/// O que o anexo do lote fez.
#[derive(Debug, Clone)]
pub struct ResumoDoAnexo {
    pub anexadas: u32,
    pub falhas: u32,
    pub erros: Vec<ArquivoComFalha>,
}

/// Anexa os arquivos que o usuário **confirmou** às obras, rotulados como
/// `extraída pelo usuário`. Recusa Opus/WavPack, obra que já tem gravação e
/// arquivo ilegível; cada falha vira linha em `erros` sem abortar o resto.
///
/// # Errors
///
/// Só quando a biblioteca não pode ser lida.
pub fn anexar_lote_casado(
    base_dir: String,
    pares: Vec<ParDeAnexo>,
) -> Result<ResumoDoAnexo, String> {
    let ainda_sem_audio: HashSet<String> = obras_sem_gravacao(Path::new(&base_dir))?
        .into_iter()
        .map(|o| o.id)
        .collect();
    let mut resumo = ResumoDoAnexo {
        anexadas: 0,
        falhas: 0,
        erros: Vec::new(),
    };
    let mut usadas: HashSet<String> = HashSet::new();
    for par in pares {
        let caminho = Path::new(&par.arquivo);
        let mut formato_recusado = false;
        let falha = if !ainda_sem_audio.contains(&par.obra_id) {
            Some("a obra não existe ou já tem gravação".to_owned())
        } else if !usadas.insert(par.obra_id.clone()) {
            Some("a mesma obra veio duas vezes no lote".to_owned())
        } else if !caminho.is_file() {
            Some("arquivo inexistente".to_owned())
        } else if let Some(motivo) = recusa_do_arquivo(caminho) {
            formato_recusado = true;
            Some(motivo)
        } else {
            crate::bridge::anexar_gravacao(
                base_dir.clone(),
                par.obra_id.clone(),
                par.arquivo.clone(),
                Some(ROTULO_EXTRAIDA_PELO_USUARIO.to_owned()),
            )
            .err()
        };
        match falha {
            None => resumo.anexadas += 1,
            Some(erro) => {
                resumo.falhas += 1;
                resumo
                    .erros
                    .push(falha_do_arquivo(caminho, formato_recusado, erro));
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
        // Como caminho: no Windows o separador que o `join` põe é `\\`.
        assert_eq!(Path::new(&p), Path::new("/x/raiz/acervo"));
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

    #[test]
    fn parar_mantem_o_que_ja_entrou_e_avisa_cada_arquivo() {
        let raiz = Temp::new("parar");
        let base = raiz.0.join("library");
        biblioteca_vazia(&base);
        let origem = raiz.0.join("origem");
        for n in ["a", "b", "c"] {
            escrever_mp3(&origem.join(format!("{n}.mp3")), n.as_bytes());
        }
        let avisos = std::cell::RefCell::new(Vec::new());
        let r = importar_pasta(
            base.to_string_lossy().into_owned(),
            origem.to_string_lossy().into_owned(),
            ModoDeImportacao::Manter,
            &mut |atual, total, nome| avisos.borrow_mut().push((atual, total, nome)),
            &|| avisos.borrow().len() == 2,
        )
        .unwrap();
        assert!(r.parada);
        assert_eq!((r.importadas, r.total), (2, 3));
        assert_eq!(
            avisos.into_inner(),
            [(1, 3, "a".to_owned()), (2, 3, "b".to_owned())]
        );
        let library = notation_bundle::bundle_store::load_library(&base).unwrap();
        assert_eq!(library.iter().count(), 2, "o que entrou ficou");
        // Recomeçar pega só o que faltava.
        let r2 = importar_pasta_de_audios(
            base.to_string_lossy().into_owned(),
            origem.to_string_lossy().into_owned(),
            ModoDeImportacao::Manter,
        )
        .unwrap();
        assert_eq!((r2.importadas, r2.repetidas, r2.parada), (1, 2, false));
    }

    #[test]
    fn parar_vale_so_para_o_pedido_certo_e_a_falha_nao_traz_a_pasta() {
        parar_importacao_da_pasta("pedido-de-teste".to_owned());
        assert!(paradas().contains("pedido-de-teste"));
        assert!(!paradas().contains("outro-pedido"));
        paradas().remove("pedido-de-teste");

        let raiz = Temp::new("falha-nome");
        let base = raiz.0.join("library");
        biblioteca_vazia(&base);
        let origem = raiz.0.join("origem");
        escrever_mp3(&origem.join("sub").join("Tema.opus"), b"OggS");
        escrever_mp3(&origem.join("b.mp3"), b"b");
        let pasta = origem.to_string_lossy().into_owned();
        assert_eq!(contar_audios_da_pasta(pasta.clone()), Ok(2));
        let r = importar_pasta_de_audios(
            base.to_string_lossy().into_owned(),
            pasta,
            ModoDeImportacao::Manter,
        )
        .unwrap();
        assert_eq!((r.falhas, r.importadas), (1, 1));
        assert_eq!(r.erros[0].nome, "Tema.opus");
        assert!(r.erros[0].formato_recusado);
        assert!(!r.erros[0].motivo.contains("origem"));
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

    // ── E-007 B2: lote casado por nome e duração ─────────────────────────────

    fn obra(base: &Path, id: &str, titulo: &str, artista: &str, duracao: Option<&str>) {
        let mut cifra = format!("{{title: {titulo}}}\n{{artist: {artista}}}\n");
        if let Some(d) = duracao {
            cifra.push_str(&format!("{{duration: {d}}}\n"));
        }
        cifra.push_str("[C]la la\n");
        crate::bridge::salvar_na_biblioteca(
            base.to_string_lossy().into_owned(),
            id.to_owned(),
            cifra,
            None,
        )
        .expect("salvar a obra");
    }

    /// Um WAV real de `segundos` de duração (mono, 8 kHz).
    fn wav(caminho: &Path, segundos: u32) {
        fs::create_dir_all(caminho.parent().unwrap()).unwrap();
        let audio = mir_engine::wav::Audio {
            taxa: 8_000,
            canais: 1,
            amostras: vec![0.1; (8_000 * segundos) as usize],
            metadados: std::collections::HashMap::new(),
        };
        mir_engine::wav::escrever(&audio, caminho).expect("escrever o wav");
    }

    fn casar(base: &Path, pasta: &Path) -> Vec<CasamentoDeAudio> {
        casar_lote_de_audio(
            base.to_string_lossy().into_owned(),
            pasta.to_string_lossy().into_owned(),
        )
        .expect("casar")
    }

    fn situacao<'a>(linhas: &'a [CasamentoDeAudio], contem: &str) -> &'a CasamentoDeAudio {
        linhas
            .iter()
            .find(|l| l.arquivo.contains(contem))
            .unwrap_or_else(|| panic!("sem linha para {contem}: {linhas:?}"))
    }

    #[test]
    fn a_duracao_da_planilha_le_minutos_e_horas() {
        assert_eq!(segundos_da_duracao("4:28"), Some(268.0));
        assert_eq!(segundos_da_duracao("1:02:03"), Some(3723.0));
        assert_eq!(segundos_da_duracao("0:00"), None);
        assert_eq!(segundos_da_duracao("4:75"), None);
        assert_eq!(segundos_da_duracao("quatro"), None);
        assert!(duracao_confere(268.0, 270.0));
        assert!(!duracao_confere(300.0, 270.0));
    }

    #[test]
    fn o_lote_casa_por_titulo_normalizado_e_confere_a_duracao() {
        let raiz = Temp::new("lote-casa");
        let base = raiz.0.join("library");
        biblioteca_vazia(&base);
        obra(&base, "santo", "Santo", "Banda", Some("0:20"));
        obra(&base, "bondade", "Bondade de Deus", "Banda", Some("0:20"));
        obra(&base, "grande", "Grande És Tu", "Banda", Some("0:20"));
        obra(&base, "sem-duracao", "Sem Duração", "Banda", None);
        let lote = raiz.0.join("lote");
        wav(&lote.join("Santo (Ao Vivo) [3GtFSFcQ4FU].wav"), 21);
        wav(&lote.join("Bondade de Deus - (134k).wav"), 120);
        wav(&lote.join("Sem Duração.wav"), 33);
        wav(&lote.join("Outra Musica.wav"), 20);

        let linhas = casar(&base, &lote);
        assert_eq!(linhas.len(), 4);
        let santo = situacao(&linhas, "Santo");
        assert_eq!(santo.situacao, "nome_e_duracao", "{santo:?}");
        assert_eq!(santo.obra_id.as_deref(), Some("santo"));
        let bondade = situacao(&linhas, "Bondade");
        assert_eq!(bondade.situacao, "duracao_diverge", "{bondade:?}");
        assert_eq!(bondade.obra_id.as_deref(), Some("bondade"));
        assert_eq!(situacao(&linhas, "Sem Dura").situacao, "so_nome");
        let outra = situacao(&linhas, "Outra");
        assert_eq!(outra.situacao, "sem_obra");
        assert!(outra.obra_id.is_none());
        // Propor não grava: ninguém ganhou gravação.
        assert!(obras_sem_gravacao(&base).unwrap().len() == 4);
    }

    #[test]
    fn titulo_repetido_se_desempata_pelo_artista_depois_pela_duracao() {
        let raiz = Temp::new("lote-desempate");
        let base = raiz.0.join("library");
        biblioteca_vazia(&base);
        obra(&base, "santo-a", "Santo", "Banda A", Some("0:20"));
        obra(&base, "santo-b", "Santo", "Banda B", Some("1:00"));
        obra(&base, "gloria-1", "Glória", "Coro", Some("0:20"));
        obra(&base, "gloria-2", "Gloria", "Coro", Some("1:00"));
        let lote = raiz.0.join("lote");
        // O nome da pasta é o artista quando a tag falta (ver `metadados_do_arquivo`).
        wav(&lote.join("Banda B").join("Santo.wav"), 60);
        wav(&lote.join("Coro").join("Gloria.wav"), 60);

        let linhas = casar(&base, &lote);
        let santo = situacao(&linhas, "Santo");
        assert_eq!(
            santo.obra_id.as_deref(),
            Some("santo-b"),
            "artista desempata: {santo:?}"
        );
        let gloria = situacao(&linhas, "Gloria");
        assert_eq!(
            gloria.obra_id.as_deref(),
            Some("gloria-2"),
            "duração desempata: {gloria:?}"
        );
        assert_eq!(gloria.situacao, "nome_e_duracao");
    }

    #[test]
    fn sem_desempate_e_ambiguo_e_o_segundo_arquivo_da_mesma_obra_e_repetido() {
        let raiz = Temp::new("lote-ambiguo");
        let base = raiz.0.join("library");
        biblioteca_vazia(&base);
        obra(&base, "um", "Mesmo Nome", "Banda", Some("0:20"));
        obra(&base, "dois", "Mesmo Nome", "Banda", Some("0:20"));
        obra(&base, "unica", "Única", "Banda", Some("0:20"));
        let lote = raiz.0.join("lote");
        wav(&lote.join("Mesmo Nome.wav"), 20);
        wav(&lote.join("a Única.wav"), 20); // título diferente: sem_obra
        wav(&lote.join("Única (Live).wav"), 20);
        wav(&lote.join("Única - Part. Ana.wav"), 20);

        let linhas = casar(&base, &lote);
        assert_eq!(situacao(&linhas, "Mesmo").situacao, "ambiguo");
        assert_eq!(situacao(&linhas, "a Única").situacao, "sem_obra");
        let primeira = situacao(&linhas, "Única (Live)");
        let segunda = situacao(&linhas, "Única - Part");
        let mut estados = [primeira.situacao.as_str(), segunda.situacao.as_str()];
        estados.sort_unstable();
        assert_eq!(estados, ["nome_e_duracao", "repetido_no_lote"]);
    }

    #[test]
    fn opus_e_wavpack_no_lote_sao_recusados_com_motivo_e_nao_sumem() {
        let raiz = Temp::new("lote-recusa");
        let base = raiz.0.join("library");
        biblioteca_vazia(&base);
        obra(&base, "santo", "Santo", "Banda", None);
        let lote = raiz.0.join("lote");
        fs::create_dir_all(&lote).unwrap();
        fs::write(
            lote.join("Santo.opus"),
            b"OggS\0\x02aaaaaaaaaaaaaaaaaaaaOpusHead\x01",
        )
        .unwrap();
        fs::write(lote.join("Outra.wv"), b"wvpk\0\0\0\0").unwrap();
        // Um .ogg que é Opus por dentro: o nome não engana.
        fs::write(
            lote.join("Falso.ogg"),
            b"OggS\0\x02bbbbbbbbbbbbbbbbbbbbOpusHead\x01",
        )
        .unwrap();

        let linhas = casar(&base, &lote);
        assert_eq!(linhas.len(), 3);
        for l in &linhas {
            assert_eq!(l.situacao, "recusado", "{l:?}");
            assert!(l.motivo.contains("FLAC, M4A, MP3 ou WAV"), "{l:?}");
            assert!(l.obra_id.is_none());
        }

        // O import de pasta também recusa, contando a falha e dizendo o porquê.
        let r = importar_pasta_de_audios(
            base.to_string_lossy().into_owned(),
            lote.to_string_lossy().into_owned(),
            ModoDeImportacao::Manter,
        )
        .unwrap();
        assert_eq!((r.importadas, r.falhas), (0, 3));
        assert!(r.erros.iter().all(|e| e.formato_recusado), "{:?}", r.erros);
    }

    #[test]
    fn anexar_o_lote_rotula_recusa_o_repetido_e_nao_sobrescreve_gravacao() {
        let raiz = Temp::new("lote-anexa");
        let base = raiz.0.join("library");
        biblioteca_vazia(&base);
        obra(&base, "santo", "Santo", "Banda", Some("0:20"));
        obra(&base, "bondade", "Bondade", "Banda", Some("0:20"));
        let lote = raiz.0.join("lote");
        wav(&lote.join("Santo.wav"), 20);
        wav(&lote.join("Bondade.wav"), 20);
        fs::write(
            lote.join("Falso.opus"),
            b"OggS\0\x02cccccccccccccccccccOpusHead\x01",
        )
        .unwrap();
        let caminho = |n: &str| lote.join(n).to_string_lossy().into_owned();
        let b = base.to_string_lossy().into_owned();

        let r = anexar_lote_casado(
            b.clone(),
            vec![
                ParDeAnexo {
                    obra_id: "santo".into(),
                    arquivo: caminho("Santo.wav"),
                },
                ParDeAnexo {
                    obra_id: "santo".into(),
                    arquivo: caminho("Bondade.wav"),
                },
                ParDeAnexo {
                    obra_id: "bondade".into(),
                    arquivo: caminho("Falso.opus"),
                },
                ParDeAnexo {
                    obra_id: "inexistente".into(),
                    arquivo: caminho("Bondade.wav"),
                },
                ParDeAnexo {
                    obra_id: "bondade".into(),
                    arquivo: caminho("nao-existe.wav"),
                },
            ],
        )
        .unwrap();
        assert_eq!((r.anexadas, r.falhas), (1, 4), "{:?}", r.erros);
        assert!(r.erros.iter().any(|e| e.formato_recusado));

        let gravacao = crate::bridge::gravacao_da_versao(b.clone(), "santo".into())
            .unwrap()
            .expect("santo ganhou a gravação");
        assert_eq!(
            gravacao.rotulo.as_deref(),
            Some(ROTULO_EXTRAIDA_PELO_USUARIO)
        );
        assert!(
            crate::bridge::gravacao_da_versao(b.clone(), "bondade".into())
                .unwrap()
                .is_none()
        );

        // Anexar de novo à obra que já tem gravação não sobrescreve.
        let de_novo = anexar_lote_casado(
            b,
            vec![ParDeAnexo {
                obra_id: "santo".into(),
                arquivo: caminho("Bondade.wav"),
            }],
        )
        .unwrap();
        assert_eq!((de_novo.anexadas, de_novo.falhas), (0, 1));
    }
}
