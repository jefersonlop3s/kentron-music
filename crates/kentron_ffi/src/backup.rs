//! Catálogo de seleção do **backup** (ADR-0034, decisão 2).
//!
//! O backup é **por seleção**: a tela precisa mostrar obras, eventos e, por obra,
//! o que pesa — stems e áudio. Este módulo lê o **layout real** do diretório da
//! biblioteca e devolve o catálogo com o **tamanho de cada item**, para o usuário
//! decidir com o número na frente (ADR-0034: "total estimado antes de gerar").
//!
//! O que entra (ADR-0034, decisões 3 e 4):
//! - **texto** — `library.json`, `<id>/meta.json`, `<id>/song.cho`,
//!   `<id>/score.musicxml`, `<id>/tabs/*.atex` e `setlists/*.json` (agenda);
//! - **stems** — `stems/<hash>/`, opcionais e grandes;
//! - **áudio da gravação** — o que o `meta.json` referencia, opcional.
//!
//! **Não** entram modelo ONNX nem caches — não são dado do usuário.

use std::path::{Path, PathBuf};

use serde::Serialize;

/// Uma linha do catálogo: o que dá para marcar, quanto pesa e de que tipo é.
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct ItemDeBackup {
    /// `texto` · `agenda` · `stem` · `audio` — a categoria que a tela agrupa.
    pub categoria: String,
    /// Nome exibido (título da obra, nome do evento, hash do stem).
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
        .into_owned()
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
            itens.push(ItemDeBackup {
                categoria: "texto".to_owned(),
                nome: nome_dir.clone(),
                caminho_relativo: relativo(base_dir, &caminho),
                origem: None,
                bytes: tamanho(&caminho),
            });
            // A gravação (áudio) é **referenciada** pelo meta.json e vive fora da
            // biblioteca (ADR-0025). No backup ela passa a ter lugar próprio:
            // `audio/<obra>/<arquivo>`, e a origem fica registrada para copiar.
            if let Ok(bundle) = notation_bundle::bundle_store::load_bundle(&caminho) {
                if let Some(gravacao) = bundle.versao().gravacao() {
                    let origem = Path::new(gravacao.caminho());
                    if origem.is_file() {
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
                        itens.push(ItemDeBackup {
                            categoria: "audio".to_owned(),
                            nome: nome_dir.clone(),
                            caminho_relativo: rel,
                            origem: fonte,
                            bytes: std::fs::metadata(origem).map(|m| m.len()).unwrap_or(0),
                        });
                    }
                }
            }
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
            if caminho.extension().and_then(|e| e.to_str()) != Some("json") {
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
            itens.push(ItemDeBackup {
                categoria: "stem".to_owned(),
                nome: entrada.file_name().to_string_lossy().into_owned(),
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
        let itens = selecionar(&s.0).expect("catálogo");
        let achar = |cat: &str, nome: &str| {
            itens
                .iter()
                .find(|i| i.categoria == cat && i.nome == nome)
                .unwrap_or_else(|| panic!("faltou {cat}/{nome}: {itens:?}"))
        };
        assert_eq!(achar("texto", "obra-a").bytes, 55, "meta+cho+musicxml");
        assert_eq!(achar("agenda", "culto.json").bytes, 15);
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

    let mut entradas: Vec<(String, PathBuf)> = Vec::new();
    for item in &escolhidos {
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
            entradas.push((item.caminho_relativo.clone(), origem));
            continue;
        }
        for arquivo in arquivos_de(base_dir, item) {
            let nome = arquivo
                .strip_prefix(base_dir)
                .map_err(|_| format!("fora da biblioteca: {}", arquivo.display()))?
                .to_string_lossy()
                .replace('\\', "/");
            entradas.push((nome, arquivo));
        }
    }
    let mut manifesto = Manifesto {
        esquema: ESQUEMA,
        criado_em: "1970-01-01T00:00:00Z".to_owned(),
        programa: format!("kentron_ffi {}", env!("CARGO_PKG_VERSION")),
        itens: Vec::new(),
    };
    for (nome, arquivo) in &entradas {
        let bytes = std::fs::metadata(arquivo).map(|m| m.len()).unwrap_or(0);
        manifesto.itens.push(EntradaDoManifesto {
            caminho: nome.clone(),
            bytes,
            sha256: sha256_de(arquivo)?,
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

    for (nome, arquivo) in &entradas {
        let metodo = metodo_de(nome);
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

/// O que a restauração faria — a tela mostra isto **antes** de aplicar.
///
/// `corrompidos` são entradas cujo conteúdo não confere com o hash do manifesto:
/// um backup danificado. A aplicação **falha** se houver qualquer uma (nada de
/// restaurar meia biblioteca em silêncio).
#[derive(Debug, Clone, PartialEq, Eq, Serialize)]
pub struct PreviaDaRestauracao {
    pub total: usize,
    /// Não existem na biblioteca — entram sem perguntar.
    pub novos: Vec<String>,
    /// Já são idênticos — nem são reescritos.
    pub iguais: Vec<String>,
    /// Existem e diferem — **perguntar** antes de substituir.
    pub conflitos: Vec<Conflito>,
    /// O conteúdo no ZIP não bate com o hash do manifesto.
    pub corrompidos: Vec<String>,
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
}

/// Normaliza o caminho do manifesto e **recusa o que sairia da biblioteca**.
///
/// O ZIP é entrada não confiável: `../` ou caminho absoluto viraria escrita fora
/// do diretório do usuário. A recusa é erro, não aviso — o backup é rejeitado.
fn caminho_seguro(nome: &str) -> Result<PathBuf, String> {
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
        novos: Vec::new(),
        iguais: Vec::new(),
        conflitos: Vec::new(),
        corrompidos: Vec::new(),
    };

    for entrada in &manifesto.itens {
        caminho_seguro(&entrada.caminho)?;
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
    Ok(previa)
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
    let previa = conferir(base_dir, arquivo)?;
    if !previa.pode_aplicar() {
        return Err(format!(
            "backup corrompido em {} arquivo(s): {} — nada foi restaurado",
            previa.corrompidos.len(),
            previa.corrompidos.join(", ")
        ));
    }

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
        previa.novos.iter().any(|n| n == caminho)
            || substituir.iter().any(|s| s == caminho)
            || arquivo_do_historico(caminho).is_some_and(|obra| obras_inteiras.contains(obra))
    };
    let mut resultado = ResultadoDaRestauracao {
        escritos: Vec::new(),
        mantidos: Vec::new(),
        iguais: previa.iguais.len(),
        religados: Vec::new(),
        nao_religados: Vec::new(),
    };

    for entrada in &manifesto.itens {
        if previa.iguais.iter().any(|i| i == &entrada.caminho) {
            continue;
        }
        if !escrever(&entrada.caminho) {
            resultado.mantidos.push(entrada.caminho.clone());
            continue;
        }
        let destino = base_dir.join(caminho_seguro(&entrada.caminho)?);
        extrair_verificado(&mut zip, entrada, &destino)?;
        resultado.escritos.push(entrada.caminho.clone());
    }

    // O áudio restaurado fica em `audio/<obra>/`; se a gravação ainda aponta para
    // um caminho que não existe (aparelho novo), religa pelo hash.
    let mut obras: Vec<&str> = resultado
        .escritos
        .iter()
        .filter_map(|c| c.strip_prefix("audio/"))
        .filter_map(|resto| resto.split('/').next())
        .collect();
    obras.sort_unstable();
    obras.dedup();
    for id in obras {
        match religar_audio(base_dir, id) {
            Ok(Relink::Feito) => resultado.religados.push(id.to_owned()),
            Ok(Relink::NaoEncontrado) => resultado.nao_religados.push(id.to_owned()),
            Ok(Relink::JaApunta | Relink::SemGravacao) => {}
            Err(_) => resultado.nao_religados.push(id.to_owned()),
        }
    }
    Ok(resultado)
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

    fn biblioteca(base: &Path) {
        escrever(&base.join("obra-a").join("song.cho"), b"letra da obra a");
        escrever(&base.join("obra-a").join("meta.json"), b"{\"tom\":\"G\"}");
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
            b"letra da obra a"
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

        // O usuário editou a cifra depois do backup: existe e difere.
        escrever(&base.join("obra-a").join("song.cho"), b"letra nova e maior");
        let previa = conferir(&base, &zip).expect("conferir");
        assert_eq!(previa.conflitos.len(), 1, "{previa:?}");
        assert_eq!(previa.conflitos[0].caminho, "obra-a/song.cho");

        let r = aplicar(&base, &zip, &[]).expect("manter");
        assert_eq!(r.mantidos, vec!["obra-a/song.cho".to_owned()]);
        assert_eq!(
            std::fs::read(base.join("obra-a/song.cho")).expect("local"),
            b"letra nova e maior",
            "sem decisão, a local é preservada"
        );

        let r = aplicar(&base, &zip, &["obra-a/song.cho".to_owned()]).expect("substituir");
        assert_eq!(r.escritos, vec!["obra-a/song.cho".to_owned()]);
        assert_eq!(
            std::fs::read(base.join("obra-a/song.cho")).expect("volta"),
            b"letra da obra a",
            "decidido, a recebida substitui"
        );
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

    #[test]
    fn obra_sem_historico_segue_com_a_escolha_arquivo_a_arquivo() {
        let s = Scratch::novo("sem-historico");
        let base = s.0.join("b");
        biblioteca(&base);
        let zip = s.0.join("backup.zip");
        criar(&base, &zip, &["obra-a".to_owned()]).expect("criar");
        escrever(&base.join("obra-a").join("song.cho"), b"letra nova");
        escrever(&base.join("obra-a").join("meta.json"), b"{\"tom\":\"A\"}");

        let r = aplicar(&base, &zip, &["obra-a/song.cho".to_owned()]).expect("aplicar");

        assert_eq!(r.escritos, vec!["obra-a/song.cho".to_owned()]);
        assert_eq!(
            std::fs::read(base.join("obra-a/meta.json")).expect("meta"),
            b"{\"tom\":\"A\"}",
            "antes do histórico os arquivos da obra não dependem uns dos outros"
        );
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
}
