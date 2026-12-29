//! Song bundle persistence: manifest, ChordPro source, MusicXML score and
//! tablatures (ADR-0006).
//!
//! Layout of a bundle directory:
//!
//! ```text
//! <song-id>/
//!   meta.json        manifest: schema_version, id, updated_at, files
//!   song.cho         ChordPro source — single source of truth for content
//!   score.musicxml   optional
//!   tabs/*.atex      optional
//!   revisoes/*.cho   optional: o histórico da cifra, um arquivo por revisão (ADR-0040)
//! ```
//!
//! **The manifest is the inventory.** It declares every content file the
//! directory holds, and loading cross-checks the two directions: a declared file
//! that is absent, a declared file this build cannot read, and a `score.musicxml`
//! or `tabs/*.atex` on disk that the manifest does not declare all fail loudly —
//! never a silent skip.
//!
//! Every JSON file carries `schema_version`. A version this build does not know
//! **fails loudly** ([`StoreError::UnsupportedSchema`]) instead of being read
//! partially, and the migration chain walks one step per version when a step
//! exists.
//!
//! The model in [`crate::bundle`] stays free of serialization attributes: the
//! wire structs here are private, and every value re-enters the model through
//! its validating constructor.

use std::collections::BTreeMap;
use std::fmt;
use std::fs;
use std::io;
use std::path::{Path, PathBuf};

use serde::{Deserialize, Serialize};
use serde_json::Value;

use crate::bundle::{
    Atribuicao, BundleError, Execucao, Gravacao, Library, Participante, Setlist, SetlistId,
    SongBundle, SongId, Tablatura, Versao,
};
use crate::chordpro::{self, ChordProParser};
use crate::revisao::{Historico, Origem, Revisao, hash_do_texto, rev_valida};

/// Schema version written by this build for the library index, the agendas and any
/// manifest **without** history.
pub const SCHEMA_VERSION: u32 = 3;
/// Schema version of a manifest that carries the history of the cifra (ADR-0040): the
/// highest one this build reads. Only the manifest has it — the library index and the
/// agendas stay at [`SCHEMA_VERSION`], so an older build still reads them. A bundle
/// with no history is written as [`SCHEMA_VERSION`] too, byte for byte as before.
pub const SCHEMA_VERSION_COM_HISTORICO: u32 = 4;
/// Manifest file name inside a bundle directory.
pub const MANIFEST_FILE: &str = "meta.json";
/// ChordPro source file name inside a bundle directory.
pub const SONG_FILE: &str = "song.cho";
/// Optional MusicXML source file name inside a bundle directory (R1.1).
pub const MUSICXML_FILE: &str = "score.musicxml";
/// Directory holding the tablatures inside a bundle directory (ADR-0006).
pub const TABLATURE_DIR: &str = "tabs";
/// Extension of a tablature file inside [`TABLATURE_DIR`].
pub const TABLATURE_EXT: &str = "atex";
/// Directory holding the revisions of the cifra inside a bundle directory (ADR-0040).
pub const REVISION_DIR: &str = "revisoes";
/// Extension of a revision file inside [`REVISION_DIR`].
pub const REVISION_EXT: &str = "cho";
/// Library index file name, next to the bundle directories.
pub const LIBRARY_FILE: &str = "library.json";
/// Directory holding the agendas (one file per event), next to the library.
pub const SETLISTS_DIR: &str = "setlists";

/// Why a bundle, library or setlist could not be read or written.
#[derive(Debug)]
pub enum StoreError {
    /// The file system refused the operation.
    Io { path: PathBuf, source: io::Error },
    /// A file exists but is not valid JSON for its schema.
    Json {
        path: PathBuf,
        source: serde_json::Error,
    },
    /// A required file is absent.
    MissingFile { path: PathBuf },
    /// The ChordPro source is not parseable.
    ChordPro { path: PathBuf, message: String },
    /// The manifest does not declare the ChordPro source it must carry.
    UndeclaredSong { path: PathBuf },
    /// The manifest declares a content file this build cannot read.
    UnsupportedFile { path: PathBuf, declarado: String },
    /// The directory holds a content file the manifest does not declare.
    UndeclaredFile { path: PathBuf },
    /// `schema_version` is absent or not an unsigned integer.
    InvalidSchemaVersion { path: PathBuf },
    /// `schema_version` is not one this build can read or migrate.
    UnsupportedSchema { found: u32, supported: u32 },
    /// The history of the cifra does not agree with the files (ADR-0040).
    RevisionIntegrity {
        path: PathBuf,
        /// The revision the check failed for, empty when it is about the history as a whole.
        rev: String,
        /// What disagreed, in English, for logs.
        motivo: &'static str,
    },
    /// The model refused the value read from disk.
    Bundle(BundleError),
}

impl StoreError {
    /// Stable key the UI layer maps to a localized message.
    #[must_use]
    pub const fn message_key(&self) -> &'static str {
        match self {
            Self::Io { .. } => "store.io",
            Self::Json { .. } => "store.json",
            Self::MissingFile { .. } => "store.file.missing",
            Self::ChordPro { .. } => "store.chordpro",
            Self::UndeclaredSong { .. } => "store.manifest.undeclared_song",
            Self::UnsupportedFile { .. } => "store.manifest.unsupported_file",
            Self::UndeclaredFile { .. } => "store.manifest.undeclared_file",
            Self::InvalidSchemaVersion { .. } => "store.schema.invalid",
            Self::UnsupportedSchema { .. } => "store.schema.unsupported",
            Self::RevisionIntegrity { .. } => "store.revision.integrity",
            Self::Bundle(error) => error.message_key(),
        }
    }
}

impl From<BundleError> for StoreError {
    fn from(error: BundleError) -> Self {
        Self::Bundle(error)
    }
}

impl fmt::Display for StoreError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Io { path, source } => write!(f, "{}: {source}", path.display()),
            Self::Json { path, source } => write!(f, "{}: {source}", path.display()),
            Self::MissingFile { path } => write!(f, "missing file: {}", path.display()),
            Self::ChordPro { path, message } => {
                write!(f, "{}: {message}", path.display())
            }
            Self::UndeclaredSong { path } => {
                write!(
                    f,
                    "{}: manifest does not declare {SONG_FILE}",
                    path.display()
                )
            }
            Self::UnsupportedFile { path, declarado } => write!(
                f,
                "{}: manifest declares {declarado}, which this build does not read",
                path.display()
            ),
            Self::UndeclaredFile { path } => write!(
                f,
                "{}: content file is not declared in {MANIFEST_FILE}",
                path.display()
            ),
            Self::InvalidSchemaVersion { path } => write!(
                f,
                "{}: schema_version is absent or not an unsigned integer",
                path.display()
            ),
            Self::UnsupportedSchema { found, supported } => write!(
                f,
                "schema_version {found} is not supported (this build reads {supported})"
            ),
            Self::RevisionIntegrity { path, rev, motivo } => {
                write!(f, "{}: revision {rev:?}: {motivo}", path.display())
            }
            Self::Bundle(error) => write!(f, "{error}"),
        }
    }
}

impl std::error::Error for StoreError {}

/// The manifest of a bundle directory, as stored in [`MANIFEST_FILE`].
///
/// `id` is a plain string on the wire; the validated [`SongId`] is built from it
/// on load. `files` is the declared inventory of the directory and must list the
/// ChordPro source, so a hand-edited manifest that forgot it fails loudly.
///
/// The inventory lists, in this order, what the directory holds: [`SONG_FILE`]
/// always, [`MUSICXML_FILE`] when the song has a score, and
/// `tabs/<nome>.atex` for each tablature — the tablature order is the insertion
/// order of [`crate::bundle::SongBundle::tabs`], so saving and loading give back
/// the same list. Paths are `/`-separated and relative to the bundle directory.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct BundleManifest {
    /// Schema version of this file.
    pub schema_version: u32,
    /// Song identifier, validated into [`SongId`] on load.
    pub id: String,
    /// Free-form timestamp set by the caller; the core owns no clock.
    pub updated_at: Option<String>,
    /// Files the directory declares, relative to it.
    pub files: Vec<String>,
    // ── A versão (ADR-0025) ────────────────────────────────────────────────
    // `#[serde(default)]`: um manifesto v2 carrega **sem** estes campos, viram
    // `None` — campo ausente nunca é inventado.
    /// O agrupador da composição (ex.: `espelhos-magicos`).
    #[serde(default)]
    pub obra: Option<String>,
    /// O intérprete da versão (pode diferir do autor da obra).
    #[serde(default)]
    pub interprete: Option<String>,
    /// O ano da versão.
    #[serde(default)]
    pub ano: Option<u16>,
    /// O tom da versão.
    #[serde(default)]
    pub tom: Option<String>,
    /// O arranjo (ex.: `acústico`).
    #[serde(default)]
    pub arranjo: Option<String>,
    /// Os instrumentos (ex.: `voz, violão, cajón`).
    #[serde(default)]
    pub instrumentos: Option<String>,
    /// A gravação (áudio referenciado).
    #[serde(default)]
    pub gravacao: Option<GravacaoFile>,
    // ── O histórico da cifra (ADR-0040) ────────────────────────────────────
    // Ausentes num manifesto v3, que carrega como obra sem histórico.
    /// A revisão em uso. Presente se, e só se, há histórico.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub atual: Option<String>,
    /// As revisões, da mais antiga para a mais nova; o texto de cada uma está em
    /// `revisoes/<rev>.cho`.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub revisoes: Vec<RevisaoFile>,
}

/// Uma revisão da cifra, como fica no manifesto: tudo menos o texto, que vive em
/// `revisoes/<rev>.cho` (ADR-0040).
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct RevisaoFile {
    /// sha256 do texto, em hex minúsculo.
    pub rev: String,
    /// A revisão de que esta partiu.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub pai: Option<String>,
    /// O código estável da origem ([`Origem::codigo`]).
    pub origem: String,
    /// Quem fez.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub autor: Option<String>,
    /// Quando (texto livre).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub em: Option<String>,
    /// O rótulo do músico.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub rotulo: Option<String>,
    /// Fixada pelo músico.
    #[serde(default, skip_serializing_if = "is_false")]
    pub fixa: bool,
    /// Recebida da banda e ainda não decidida.
    #[serde(default, skip_serializing_if = "is_false")]
    pub pendente: bool,
}

fn is_false(valor: &bool) -> bool {
    !*valor
}

/// A gravação de uma versão, como fica no manifesto (`meta.json`) — ADR-0025.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct GravacaoFile {
    /// sha256 do conteúdo do áudio.
    pub hash: String,
    /// Caminho do arquivo referenciado (não copiado).
    pub caminho: String,
    /// Rótulo da gravação (ex.: `ao vivo`), quando declarado.
    #[serde(default)]
    pub rotulo: Option<String>,
}

/// Library index: the identifiers the library holds, in identifier order.
#[derive(Debug, Serialize, Deserialize)]
struct LibraryFile {
    schema_version: u32,
    songs: Vec<String>,
}

/// Agenda file: identity, event (date, kind) and the ordered executions.
///
/// `entries` era lista de ids na v1; a v2 carrega a **execução** (obra + versão +
/// tom), porque a mesma obra volta em outro evento e nem sempre na mesma versão
/// (ADR-0006, emenda).
#[derive(Debug, Serialize, Deserialize)]
struct SetlistFile {
    schema_version: u32,
    id: String,
    name: String,
    #[serde(default)]
    data: Option<String>,
    #[serde(default)]
    tipo: Option<String>,
    /// Aditivos da ADR-0066: agenda antiga (sem o campo) lê como dia inteiro.
    #[serde(default)]
    hora_inicio: Option<String>,
    #[serde(default)]
    hora_fim: Option<String>,
    /// Aditivos das ADR-0067/0068: agenda antiga lê sem links/âncora/substitutos.
    #[serde(default)]
    links_reuniao: Option<String>,
    #[serde(default)]
    ancora: Option<String>,
    #[serde(default)]
    substitutos: Option<String>,
    entries: Vec<ExecucaoFile>,
    /// Aditivo desde 2026-12-11: agenda antiga (sem o campo) lê como sem escala.
    #[serde(default)]
    participantes: Vec<ParticipanteFile>,
}

/// Um participante no arquivo da agenda.
#[derive(Debug, Serialize, Deserialize)]
struct ParticipanteFile {
    nome: String,
    #[serde(default)]
    papeis: Vec<String>,
}

/// Uma execução no arquivo da agenda.
#[derive(Debug, Serialize, Deserialize)]
struct ExecucaoFile {
    song: String,
    /// Título guardado quando a obra saiu da biblioteca (referência histórica).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    titulo: Option<String>,
    #[serde(default)]
    versao: Option<String>,
    #[serde(default)]
    tom: Option<String>,
    /// Aditivos da F1.1 (E-006): agenda antiga (sem os campos) lê como não declarado.
    #[serde(default)]
    capo: Option<u8>,
    #[serde(default)]
    bpm: Option<u16>,
    #[serde(default)]
    compasso: Option<String>,
    #[serde(default)]
    medley: bool,
    #[serde(default)]
    nota_transicao: Option<String>,
    /// Aditivo desde 2026-12-12: agenda antiga (sem o campo) lê como sem recorte.
    #[serde(default)]
    atribuicoes: Vec<AtribuicaoFile>,
}

/// A escala de uma música no arquivo da agenda.
#[derive(Debug, Serialize, Deserialize)]
struct AtribuicaoFile {
    papel: String,
    #[serde(default)]
    nomes: Vec<String>,
}

/// One migration step: upgrades the manifest of version `from` to `from + 1`.
type MigrationStep = fn(Value) -> Result<Value, StoreError>;

/// Migration chain, indexed by the version each step upgrades **from**.
///
/// v1 → v2: a entrada da agenda deixa de ser um id solto e passa a ser execução,
/// com versão e tom. **Campo que não existe fica ausente**, nunca inventado: o
/// relatório diz "versão não declarada" em vez de chutar um arranjo.
///
/// v3 → v4 só vale para o **manifesto** (ADR-0040): as leituras do índice da
/// biblioteca e das agendas param em [`SCHEMA_VERSION`] e nunca chegam a este degrau.
const MIGRATIONS: &[(u32, MigrationStep)] = &[
    (1, migrar_1_para_2),
    (2, migrar_2_para_3),
    (3, migrar_3_para_4),
];

/// v1 → v2. Mexe só onde há `entries`: manifesto e índice da biblioteca passam
/// sem alteração de forma, apenas com a versão carimbada.
fn migrar_1_para_2(mut value: Value) -> Result<Value, StoreError> {
    if let Some(entries) = value.get_mut("entries").and_then(Value::as_array_mut) {
        for entry in entries.iter_mut() {
            if let Some(id) = entry.as_str() {
                *entry = serde_json::json!({ "song": id, "versao": null, "tom": null });
            }
        }
    }
    value["schema_version"] = Value::from(2);
    Ok(value)
}

/// v2 → v3. Acrescenta os campos da **versão** (ADR-0025); todos `#[serde(default)]`,
/// então um manifesto v2 carrega como uma versão **sem nada declarado** — o motor
/// não inventa tom, arranjo nem instrumentos.
fn migrar_2_para_3(mut value: Value) -> Result<Value, StoreError> {
    value["schema_version"] = Value::from(3);
    Ok(value)
}

/// v3 → v4. Não mexe em arquivo nenhum: um manifesto v3 não tem `atual` nem
/// `revisoes`, e carrega como **obra sem histórico** (o texto dela é a revisão
/// implícita); o histórico só nasce na primeira gravação (ADR-0040).
fn migrar_3_para_4(mut value: Value) -> Result<Value, StoreError> {
    value["schema_version"] = Value::from(4);
    Ok(value)
}

/// Reads `schema_version` out of an already-parsed file.
fn version_of(value: &Value, path: &Path) -> Result<u32, StoreError> {
    value
        .get("schema_version")
        .and_then(Value::as_u64)
        .and_then(|found| u32::try_from(found).ok())
        .ok_or_else(|| StoreError::InvalidSchemaVersion {
            path: path.to_path_buf(),
        })
}

/// Walks the migration chain until the file reaches `alvo`: [`SCHEMA_VERSION`] for
/// the library index and the agendas, [`SCHEMA_VERSION_COM_HISTORICO`] for a manifest.
///
/// A file from a newer build is refused, and so is a version with no step to
/// upgrade it: guessing would read a format this build does not know.
fn migrate(value: Value, path: &Path, alvo: u32) -> Result<Value, StoreError> {
    let mut current = value;
    let mut version = version_of(&current, path)?;

    while version < alvo {
        match MIGRATIONS.iter().find(|(from, _)| *from == version) {
            Some((_, step)) => {
                current = step(current)?;
                version += 1;
            }
            None => {
                return Err(StoreError::UnsupportedSchema {
                    found: version,
                    supported: alvo,
                });
            }
        }
    }

    if version > alvo {
        return Err(StoreError::UnsupportedSchema {
            found: version,
            supported: alvo,
        });
    }

    Ok(current)
}

fn write_file(path: &Path, contents: &str) -> Result<(), StoreError> {
    fs::write(path, contents).map_err(|source| StoreError::Io {
        path: path.to_path_buf(),
        source,
    })
}

/// Reads a file that must exist, reporting absence as [`StoreError::MissingFile`]
/// instead of a generic I/O error.
fn read_required(path: &Path) -> Result<String, StoreError> {
    fs::read_to_string(path).map_err(|source| {
        if source.kind() == io::ErrorKind::NotFound {
            StoreError::MissingFile {
                path: path.to_path_buf(),
            }
        } else {
            StoreError::Io {
                path: path.to_path_buf(),
                source,
            }
        }
    })
}

fn parse_json<T: serde::de::DeserializeOwned>(path: &Path) -> Result<T, StoreError> {
    parse_json_ate(path, SCHEMA_VERSION)
}

/// Lê um JSON versionado e o leva, passo a passo, até a versão `alvo`.
fn parse_json_ate<T: serde::de::DeserializeOwned>(path: &Path, alvo: u32) -> Result<T, StoreError> {
    let raw = read_required(path)?;
    let value: Value = serde_json::from_str(&raw).map_err(|source| StoreError::Json {
        path: path.to_path_buf(),
        source,
    })?;
    let value = migrate(value, path, alvo)?;
    serde_json::from_value(value).map_err(|source| StoreError::Json {
        path: path.to_path_buf(),
        source,
    })
}

fn write_json<T: Serialize>(path: &Path, value: &T) -> Result<(), StoreError> {
    let json = serde_json::to_string_pretty(value).map_err(|source| StoreError::Json {
        path: path.to_path_buf(),
        source,
    })?;
    write_file(path, &json)
}

/// Caminho declarado de uma tablatura dentro do bundle: `tabs/<nome>.atex`.
///
/// Sempre com `/`, mesmo no Windows: o manifesto é um arquivo JSON e o inventário
/// não pode depender do separador da plataforma que gravou.
#[must_use]
pub fn caminho_da_tablatura(nome: &str) -> String {
    format!("{TABLATURE_DIR}/{nome}.{TABLATURE_EXT}")
}

/// Caminho declarado do texto de uma revisão: `revisoes/<rev>.cho`.
#[must_use]
pub fn caminho_da_revisao(rev: &str) -> String {
    format!("{REVISION_DIR}/{rev}.{REVISION_EXT}")
}

#[cfg(test)]
thread_local! {
    static CORTE_DE_TESTE: std::cell::Cell<Option<&'static str>> =
        const { std::cell::Cell::new(None) };
}

/// Ponto de corte artificial só dos testes de unidade deste módulo: simula uma
/// queda entre duas escritas sem lógica de produção. Fora de `cfg(test)` é no-op.
#[cfg(test)]
fn talvez_cortar(passo: &'static str) -> Result<(), StoreError> {
    if CORTE_DE_TESTE.with(|c| c.get()) == Some(passo) {
        return Err(StoreError::Io {
            path: std::path::PathBuf::from("<corte-de-teste>"),
            source: std::io::Error::other(format!("corte de teste em {passo}")),
        });
    }
    Ok(())
}

#[cfg(not(test))]
#[inline]
fn talvez_cortar(_passo: &'static str) -> Result<(), StoreError> {
    Ok(())
}

/// Se a revisão em uso do manifesto anterior vai sair do histórico nesta gravação,
/// devolve um manifesto intermediário que ainda a declara: escrevê-lo antes do
/// `song.cho` faz um corte entre os dois deixar o texto antigo ser reconhecido
/// como outra revisão do histórico, em vez de a leitura recusar a obra.
fn manifesto_intermediario(dir: &Path, manifesto: &BundleManifest) -> Option<BundleManifest> {
    if !dir.join(MANIFEST_FILE).is_file() {
        return None;
    }
    let anterior: BundleManifest =
        parse_json_ate(&dir.join(MANIFEST_FILE), SCHEMA_VERSION_COM_HISTORICO).ok()?;
    let rev_antiga = anterior.atual?;
    if manifesto.revisoes.iter().any(|r| r.rev == rev_antiga) {
        return None;
    }
    let entrada = anterior
        .revisoes
        .into_iter()
        .find(|r| r.rev == rev_antiga)?;
    let arquivo = caminho_da_revisao(&rev_antiga);
    if manifesto.files.iter().any(|f| f == &arquivo) || !dir.join(&arquivo).is_file() {
        return None;
    }
    let mut intermediario = manifesto.clone();
    intermediario.files.push(arquivo);
    intermediario.revisoes.insert(0, entrada);
    Some(intermediario)
}

/// Writes a bundle into `dir`, creating the directory when needed.
///
/// Returns the manifest that was written. `updated_at` is stored verbatim — the
/// core owns no clock, so the caller decides the timestamp.
///
/// Writes everything the bundle carries, and declares it all in the manifest: the
/// ChordPro source (always, re-serialized from the model), `score.musicxml` when
/// [`SongBundle::musicxml`] is set, and `tabs/<nome>.atex` for each
/// [`SongBundle::tabs`] entry, in insertion order.
///
/// **Saving does not delete files it no longer writes.** A `score.musicxml` or
/// `tabs/*.atex` left behind by an earlier save of the same directory becomes an
/// orphan the manifest does not declare, and the next [`load_bundle`] refuses it
/// with [`StoreError::UndeclaredFile`]. Loud on purpose: deleting content the caller
/// did not name would be data loss, and ignoring the orphan would hide it. To drop a
/// source, remove the file (or save into a fresh directory).
///
/// **`revisoes/` is the exception** (ADR-0040): the history is bounded, so a revision
/// that left the history takes its file with it. Only files named `<sha256>.cho` are
/// removed, and only after the manifest that no longer declares them is on disk.
///
/// With history, `song.cho` is the text of the revision in use, byte for byte, and
/// the write order is revisions → manifest → `song.cho`: a save cut short leaves
/// `song.cho` at the previous revision, which [`load_bundle`] recognises and takes
/// as the one in use, instead of a manifest that points at text the reader never saw.
/// When the save prunes the revision that was in use, the order is instead revisions
/// → intermediate manifest (still declaring the pruned revision and file) →
/// `song.cho` → final manifest: a cut at any of those points leaves a readable
/// bundle, never a `song.cho` whose text no surviving revision explains.
pub fn save_bundle(
    dir: &Path,
    bundle: &SongBundle,
    updated_at: Option<&str>,
) -> Result<BundleManifest, StoreError> {
    fs::create_dir_all(dir).map_err(|source| StoreError::Io {
        path: dir.to_path_buf(),
        source,
    })?;
    let historico = bundle.historico();
    let cifra = historico.atual().map_or_else(
        || chordpro::write(bundle.song()),
        |atual| atual.texto().to_owned(),
    );
    // Obra nova: `song.cho` antes do manifesto, como sempre foi (um corte deixa o
    // diretório sem `meta.json`, que o chamador lê como "não existe"). Obra que já
    // existe: depois do manifesto, pelo motivo acima.
    let obra_nova = !dir.join(MANIFEST_FILE).exists();
    if obra_nova {
        write_file(&dir.join(SONG_FILE), &cifra)?;
    }

    let mut files = vec![SONG_FILE.to_owned()];
    if let Some(musicxml) = bundle.musicxml() {
        write_file(&dir.join(MUSICXML_FILE), musicxml)?;
        files.push(MUSICXML_FILE.to_owned());
    }

    if !bundle.tabs().is_empty() {
        let tab_dir = dir.join(TABLATURE_DIR);
        fs::create_dir_all(&tab_dir).map_err(|source| StoreError::Io {
            path: tab_dir.clone(),
            source,
        })?;
        for tablatura in bundle.tabs() {
            let declarado = caminho_da_tablatura(tablatura.nome());
            write_file(&dir.join(&declarado), tablatura.atex())?;
            files.push(declarado);
        }
    }

    if !historico.e_vazio() {
        let rev_dir = dir.join(REVISION_DIR);
        fs::create_dir_all(&rev_dir).map_err(|source| StoreError::Io {
            path: rev_dir.clone(),
            source,
        })?;
        for revisao in historico.revisoes() {
            let declarado = caminho_da_revisao(revisao.rev());
            write_file(&dir.join(&declarado), revisao.texto())?;
            files.push(declarado);
        }
    }

    let versao = bundle.versao();
    let manifest = BundleManifest {
        schema_version: if historico.e_vazio() {
            SCHEMA_VERSION
        } else {
            SCHEMA_VERSION_COM_HISTORICO
        },
        id: bundle.id().as_str().to_owned(),
        updated_at: updated_at.map(str::to_owned),
        files,
        obra: versao.obra().map(str::to_owned),
        interprete: versao.interprete().map(str::to_owned),
        ano: versao.ano(),
        tom: versao.tom().map(str::to_owned),
        arranjo: versao.arranjo().map(str::to_owned),
        instrumentos: versao.instrumentos().map(str::to_owned),
        gravacao: versao.gravacao().map(|g| GravacaoFile {
            hash: g.hash().to_owned(),
            caminho: g.caminho().to_owned(),
            rotulo: g.rotulo().map(str::to_owned),
        }),
        atual: historico.atual_rev().map(str::to_owned),
        revisoes: historico
            .revisoes()
            .iter()
            .map(|revisao| RevisaoFile {
                rev: revisao.rev().to_owned(),
                pai: revisao.pai().map(str::to_owned),
                origem: revisao.origem().codigo().to_owned(),
                autor: revisao.autor().map(str::to_owned),
                em: revisao.em().map(str::to_owned),
                rotulo: revisao.rotulo().map(str::to_owned),
                fixa: revisao.fixa(),
                pendente: revisao.e_pendente(),
            })
            .collect(),
    };
    let intermediario = if obra_nova {
        None
    } else {
        manifesto_intermediario(dir, &manifest)
    };
    if let Some(intermediario) = &intermediario {
        // A revisão em uso vai ser podada: grava um manifesto que ainda a
        // declara, atualiza o song.cho e só então grava o manifesto final.
        write_json(&dir.join(MANIFEST_FILE), intermediario)?;
        talvez_cortar("intermediario")?;
        write_file(&dir.join(SONG_FILE), &cifra)?;
        talvez_cortar("song_cho")?;
        write_json(&dir.join(MANIFEST_FILE), &manifest)?;
        talvez_cortar("manifesto_final")?;
    } else {
        write_json(&dir.join(MANIFEST_FILE), &manifest)?;
        if !obra_nova {
            write_file(&dir.join(SONG_FILE), &cifra)?;
        }
    }
    remover_revisoes_fora_do_historico(dir, historico)?;
    Ok(manifest)
}

/// Apaga de `revisoes/` o texto de toda revisão que saiu do histórico.
///
/// Só toca em arquivo com nome de revisão (`<sha256>.cho`): qualquer outro nome fica
/// onde está e é recusado pela leitura. Roda **depois** do manifesto, então um corte
/// no meio deixa no máximo sobra, nunca falta.
fn remover_revisoes_fora_do_historico(dir: &Path, historico: &Historico) -> Result<(), StoreError> {
    let rev_dir = dir.join(REVISION_DIR);
    if !rev_dir.is_dir() {
        return Ok(());
    }
    let entradas = fs::read_dir(&rev_dir).map_err(|source| StoreError::Io {
        path: rev_dir.clone(),
        source,
    })?;
    for entrada in entradas {
        let entrada = entrada.map_err(|source| StoreError::Io {
            path: rev_dir.clone(),
            source,
        })?;
        let caminho = entrada.path();
        let Some(rev) = rev_do_nome(&caminho) else {
            continue;
        };
        if historico.buscar(&rev).is_none() {
            fs::remove_file(&caminho).map_err(|source| StoreError::Io {
                path: caminho.clone(),
                source,
            })?;
        }
    }
    Ok(())
}

/// O identificador de revisão que um nome de arquivo `<sha256>.cho` carrega, se for esse o nome.
fn rev_do_nome(caminho: &Path) -> Option<String> {
    let nome = caminho.file_name()?.to_str()?;
    let sufixo = format!(".{REVISION_EXT}");
    let rev = nome.strip_suffix(&sufixo)?;
    (rev_valida(rev) && caminho.is_file()).then(|| rev.to_owned())
}

/// Like [`save_bundle`], but also writes an optional MusicXML source file.
///
/// Kept for callers that hold the score outside the bundle. `musicxml_source`
/// **overrides** whatever the bundle already carries; `None` means "keep the
/// bundle's own score", which is what [`save_bundle`] does.
pub fn save_bundle_with_musicxml(
    dir: &Path,
    bundle: &SongBundle,
    updated_at: Option<&str>,
    musicxml_source: Option<&str>,
) -> Result<BundleManifest, StoreError> {
    match musicxml_source {
        Some(source) => save_bundle(dir, &bundle.clone().com_musicxml(source), updated_at),
        None => save_bundle(dir, bundle, updated_at),
    }
}

/// Reads the optional MusicXML source from a bundle directory, if it exists.
///
/// This reads the file straight from disk and **does not consult the manifest** — it
/// is the raw helper, not the reconciling path. [`load_bundle`] is the one that
/// checks the inventory and hands the score back inside the model; a bundle that
/// passes through it always agrees with this function.
///
/// Returns `None` when no `score.musicxml` file is present.
pub fn load_musicxml_from_bundle(dir: &Path) -> Result<Option<String>, StoreError> {
    let path = dir.join(MUSICXML_FILE);
    if !path.exists() {
        return Ok(None);
    }
    read_required(&path).map(Some)
}

/// What a path declared in the manifest is, in this build.
enum Declarado {
    /// The ChordPro source, [`SONG_FILE`].
    Cancao,
    /// The MusicXML score, [`MUSICXML_FILE`].
    Partitura,
    /// A tablature; carries the name, without directory or extension.
    Tablatura(String),
    /// The text of a revision of the cifra; carries the revision id.
    Revisao(String),
}

/// Classifies a declared path; `Err` carries whatever this build does not read.
fn classificar(declarado: &str) -> Result<Declarado, String> {
    if declarado == SONG_FILE {
        return Ok(Declarado::Cancao);
    }
    if declarado == MUSICXML_FILE {
        return Ok(Declarado::Partitura);
    }
    if let [dir, arquivo] = declarado.split('/').collect::<Vec<_>>()[..] {
        if dir == TABLATURE_DIR {
            let sufixo = format!(".{TABLATURE_EXT}");
            if let Some(nome) = arquivo
                .strip_suffix(&sufixo)
                .filter(|nome| !nome.is_empty() && *nome != "." && *nome != "..")
            {
                return Ok(Declarado::Tablatura(nome.to_owned()));
            }
        }
        if dir == REVISION_DIR {
            let sufixo = format!(".{REVISION_EXT}");
            if let Some(rev) = arquivo.strip_suffix(&sufixo).filter(|rev| rev_valida(rev)) {
                return Ok(Declarado::Revisao(rev.to_owned()));
            }
        }
    }
    Err(declarado.to_owned())
}

/// Confere que todo arquivo de conteúdo do diretório está declarado no manifesto.
///
/// O manifesto é o inventário: `score.musicxml` ou `tabs/*.atex` presente em disco e
/// fora dele **reprova**, em vez de ser ignorado em silêncio. Nome de arquivo que
/// não é UTF-8 também reprova — o manifesto é JSON, e o que não cabe nele não pode
/// ser declarado.
fn conferir_inventario(dir: &Path, manifest: &BundleManifest) -> Result<(), StoreError> {
    let declarado = |caminho: &str| manifest.files.iter().any(|entry| entry == caminho);

    let partitura = dir.join(MUSICXML_FILE);
    if partitura.is_file() && !declarado(MUSICXML_FILE) {
        return Err(StoreError::UndeclaredFile { path: partitura });
    }

    conferir_inventario_das_revisoes(dir, &declarado)?;

    let tab_dir = dir.join(TABLATURE_DIR);
    if !tab_dir.is_dir() {
        return Ok(());
    }
    for entrada in fs::read_dir(&tab_dir).map_err(|source| StoreError::Io {
        path: tab_dir.clone(),
        source,
    })? {
        let entrada = entrada.map_err(|source| StoreError::Io {
            path: tab_dir.clone(),
            source,
        })?;
        let caminho = entrada.path();
        if !entrada
            .file_type()
            .map_err(|source| StoreError::Io {
                path: caminho.clone(),
                source,
            })?
            .is_file()
        {
            continue;
        }
        let nome = caminho
            .file_name()
            .and_then(|nome| nome.to_str())
            .ok_or_else(|| StoreError::UndeclaredFile {
                path: caminho.clone(),
            })?;
        if !declarado(&format!("{TABLATURE_DIR}/{nome}")) {
            return Err(StoreError::UndeclaredFile { path: caminho });
        }
    }
    Ok(())
}

/// O inventário de `revisoes/`: o que não é texto de revisão reprova.
///
/// Um `<sha256>.cho` que o manifesto não declara é **sobra de uma gravação cortada**
/// (o texto entra antes do manifesto) e não reprova: o nome é o hash, então o arquivo
/// não pode contradizer nada, e o próximo salvamento o apaga.
fn conferir_inventario_das_revisoes(
    dir: &Path,
    declarado: &dyn Fn(&str) -> bool,
) -> Result<(), StoreError> {
    let rev_dir = dir.join(REVISION_DIR);
    if !rev_dir.is_dir() {
        return Ok(());
    }
    for entrada in fs::read_dir(&rev_dir).map_err(|source| StoreError::Io {
        path: rev_dir.clone(),
        source,
    })? {
        let entrada = entrada.map_err(|source| StoreError::Io {
            path: rev_dir.clone(),
            source,
        })?;
        let caminho = entrada.path();
        if !entrada
            .file_type()
            .map_err(|source| StoreError::Io {
                path: caminho.clone(),
                source,
            })?
            .is_file()
        {
            continue;
        }
        let nome = caminho
            .file_name()
            .and_then(|nome| nome.to_str())
            .ok_or_else(|| StoreError::UndeclaredFile {
                path: caminho.clone(),
            })?;
        if !declarado(&format!("{REVISION_DIR}/{nome}")) && rev_do_nome(&caminho).is_none() {
            return Err(StoreError::UndeclaredFile { path: caminho });
        }
    }
    Ok(())
}

/// Reads a bundle from `dir`, with everything the manifest declares.
///
/// Fails loudly when the manifest is absent, carries an unknown schema, does not
/// declare the ChordPro source, declares a file this build does not read or that is
/// not on disk, when the directory holds a content file the manifest omits, or when
/// the ChordPro source does not parse.
///
/// The model comes back with its sources: [`SongBundle::musicxml`] and
/// [`SongBundle::tabs`] carry the very bytes that were on disk.
pub fn load_bundle(dir: &Path) -> Result<SongBundle, StoreError> {
    let manifest: BundleManifest =
        parse_json_ate(&dir.join(MANIFEST_FILE), SCHEMA_VERSION_COM_HISTORICO)?;
    conferir_inventario(dir, &manifest)?;

    let mut fonte: Option<String> = None;
    let mut musicxml: Option<String> = None;
    let mut tablaturas: Vec<Tablatura> = Vec::new();
    let mut textos: BTreeMap<String, String> = BTreeMap::new();
    for declarado in &manifest.files {
        let caminho = dir.join(declarado);
        match classificar(declarado).map_err(|declarado| StoreError::UnsupportedFile {
            path: caminho.clone(),
            declarado,
        })? {
            Declarado::Cancao => fonte = Some(read_required(&caminho)?),
            Declarado::Partitura => musicxml = Some(read_required(&caminho)?),
            Declarado::Tablatura(nome) => {
                let atex = read_required(&caminho)?;
                tablaturas.push(Tablatura::nova(nome, atex)?);
            }
            Declarado::Revisao(rev) => {
                textos.insert(rev, read_required(&caminho)?);
            }
        }
    }

    let fonte = fonte.ok_or_else(|| StoreError::UndeclaredSong {
        path: dir.join(MANIFEST_FILE),
    })?;
    let song_path = dir.join(SONG_FILE);
    let song = ChordProParser::parse(&fonte).map_err(|message| StoreError::ChordPro {
        path: song_path,
        message,
    })?;

    let historico = historico_do_manifesto(dir, &manifest, textos, &fonte)?;
    let versao = versao_do_manifesto(&manifest);
    let id = SongId::new(manifest.id)?;
    let mut bundle = SongBundle::new(id, song)?.com_historico(historico);
    if let Some(musicxml) = musicxml {
        bundle = bundle.com_musicxml(musicxml);
    }
    for tablatura in tablaturas {
        bundle = bundle.com_tablatura(tablatura)?;
    }
    Ok(bundle.com_versao(versao))
}

/// Reconstrói o histórico da cifra e confere que ele concorda com os arquivos (ADR-0040).
///
/// Reprova, sem adivinhar: revisão declarada sem texto em disco, texto cujo sha256 não
/// é o nome, texto declarado que nenhuma entrada do manifesto explica, origem que este
/// build não conhece, e `song.cho` que não é texto de nenhuma revisão. Um `song.cho`
/// que é o texto de **outra** revisão do histórico é o sinal de uma gravação cortada
/// entre o manifesto e o arquivo (a ordem de [`save_bundle`]): vale o que o leitor já
/// via, e a revisão em uso passa a ser essa.
fn historico_do_manifesto(
    dir: &Path,
    manifest: &BundleManifest,
    mut textos: BTreeMap<String, String>,
    fonte: &str,
) -> Result<Historico, StoreError> {
    let manifesto = dir.join(MANIFEST_FILE);
    let integridade = |rev: &str, motivo: &'static str| StoreError::RevisionIntegrity {
        path: manifesto.clone(),
        rev: rev.to_owned(),
        motivo,
    };
    if manifest.revisoes.is_empty() {
        if manifest.atual.is_some() {
            return Err(integridade(
                "",
                "atual declared but the manifest lists no revisions",
            ));
        }
        if let Some(rev) = textos.keys().next() {
            return Err(integridade(
                rev,
                "revision text declared without a manifest entry",
            ));
        }
        return Ok(Historico::vazio());
    }

    let mut revisoes = Vec::with_capacity(manifest.revisoes.len());
    for entrada in &manifest.revisoes {
        if !rev_valida(&entrada.rev) {
            return Err(BundleError::InvalidRevisionId(entrada.rev.clone()).into());
        }
        let texto = textos
            .remove(&entrada.rev)
            .ok_or_else(|| integridade(&entrada.rev, "revision is not declared in files"))?;
        if hash_do_texto(&texto) != entrada.rev {
            return Err(integridade(
                &entrada.rev,
                "text does not hash to the revision id",
            ));
        }
        let origem = Origem::de_codigo(&entrada.origem)
            .ok_or_else(|| integridade(&entrada.rev, "unknown origin"))?;
        let mut revisao = Revisao::nova(texto, entrada.pai.clone(), origem)?
            .fixada(entrada.fixa)
            .pendente(entrada.pendente);
        if let Some(autor) = &entrada.autor {
            revisao = revisao.com_autor(autor.clone());
        }
        if let Some(em) = &entrada.em {
            revisao = revisao.com_em(em.clone());
        }
        if let Some(rotulo) = &entrada.rotulo {
            revisao = revisao.com_rotulo(rotulo.clone());
        }
        revisoes.push(revisao);
    }
    if let Some(rev) = textos.keys().next() {
        return Err(integridade(
            rev,
            "revision text declared without a manifest entry",
        ));
    }

    let mut historico = Historico::de_partes(revisoes, manifest.atual.clone())?;
    let lido = hash_do_texto(fonte);
    if historico.atual_rev() != Some(lido.as_str()) {
        if historico.buscar(&lido).is_none() {
            return Err(integridade(
                &lido,
                "song.cho is not the text of any revision",
            ));
        }
        historico.adotar(&lido)?;
    }
    Ok(historico)
}

/// Reconstrói a [`Versao`] a partir dos campos do manifesto (ADR-0025).
fn versao_do_manifesto(manifest: &BundleManifest) -> Versao {
    let mut versao = Versao::nova();
    if let Some(obra) = &manifest.obra {
        versao = versao.da_obra(obra.clone());
    }
    if let Some(interprete) = &manifest.interprete {
        versao = versao.com_interprete(interprete.clone());
    }
    if let Some(ano) = manifest.ano {
        versao = versao.com_ano(ano);
    }
    if let Some(tom) = &manifest.tom {
        versao = versao.com_tom(tom.clone());
    }
    if let Some(arranjo) = &manifest.arranjo {
        versao = versao.com_arranjo(arranjo.clone());
    }
    if let Some(instrumentos) = &manifest.instrumentos {
        versao = versao.com_instrumentos(instrumentos.clone());
    }
    if let Some(g) = &manifest.gravacao {
        let mut gravacao = Gravacao::nova(g.hash.clone(), g.caminho.clone());
        if let Some(rotulo) = &g.rotulo {
            gravacao = gravacao.com_rotulo(rotulo.clone());
        }
        versao = versao.com_gravacao(gravacao);
    }
    versao
}

/// Writes the library index next to the bundle directories.
pub fn save_library(dir: &Path, library: &Library) -> Result<(), StoreError> {
    fs::create_dir_all(dir).map_err(|source| StoreError::Io {
        path: dir.to_path_buf(),
        source,
    })?;
    let file = LibraryFile {
        schema_version: SCHEMA_VERSION,
        songs: library
            .iter()
            .map(|bundle| bundle.id().as_str().to_owned())
            .collect(),
    };
    write_json(&dir.join(LIBRARY_FILE), &file)
}

/// Reads the library index and loads every bundle it names.
///
/// The bundle directory of an entry is the entry itself: `<library-dir>/<id>/`.
pub fn load_library(dir: &Path) -> Result<Library, StoreError> {
    let file: LibraryFile = parse_json(&dir.join(LIBRARY_FILE))?;
    let mut library = Library::new();
    for id in file.songs {
        let id = SongId::new(id)?;
        let bundle = load_bundle(&dir.join(id.as_str()))?;
        library.add(bundle)?;
    }
    Ok(library)
}

/// Os ids que o `library.json` lista, **sem abrir nenhuma obra** (ADR-0040, fatia 5).
///
/// `load_library` abre cada obra e aborta na primeira que o núcleo recusa: quem precisa
/// só do índice (a restauração do Backup, que o recria) não pode depender de todas
/// estarem boas.
///
/// # Errors
///
/// [`StoreError`] quando o arquivo não existe ou não é um índice legível.
pub fn read_library_ids(dir: &Path) -> Result<Vec<String>, StoreError> {
    let file: LibraryFile = parse_json(&dir.join(LIBRARY_FILE))?;
    Ok(file.songs)
}

/// Escreve o `library.json` com exatamente estes ids (sem repetir, em ordem de id),
/// **sem abrir as obras**. O chamador garante que cada uma abre: este passo só grava o
/// índice.
///
/// # Errors
///
/// [`StoreError`] quando o diretório não pode ser criado ou o arquivo não pode ser escrito.
pub fn write_library_ids<I>(dir: &Path, ids: I) -> Result<(), StoreError>
where
    I: IntoIterator<Item = SongId>,
{
    fs::create_dir_all(dir).map_err(|source| StoreError::Io {
        path: dir.to_path_buf(),
        source,
    })?;
    let songs: std::collections::BTreeSet<String> =
        ids.into_iter().map(|id| id.as_str().to_owned()).collect();
    let file = LibraryFile {
        schema_version: SCHEMA_VERSION,
        songs: songs.into_iter().collect(),
    };
    write_json(&dir.join(LIBRARY_FILE), &file)
}

/// Writes an agenda (event setlist) file.
pub fn save_setlist(path: &Path, setlist: &Setlist) -> Result<(), StoreError> {
    let file = SetlistFile {
        schema_version: SCHEMA_VERSION,
        id: setlist.id().as_str().to_owned(),
        name: setlist.name().to_owned(),
        data: setlist.data().map(str::to_owned),
        tipo: setlist.tipo().map(str::to_owned),
        hora_inicio: setlist.hora_inicio().map(str::to_owned),
        hora_fim: setlist.hora_fim().map(str::to_owned),
        links_reuniao: setlist.links_reuniao().map(str::to_owned),
        ancora: setlist.ancora().map(str::to_owned),
        substitutos: setlist.substitutos().map(str::to_owned),
        entries: setlist
            .entries()
            .iter()
            .map(|entrada| ExecucaoFile {
                song: entrada.song().as_str().to_owned(),
                titulo: entrada.titulo_guardado().map(str::to_owned),
                versao: entrada.versao().map(str::to_owned),
                tom: entrada.tom().map(str::to_owned),
                capo: entrada.capo(),
                bpm: entrada.bpm(),
                compasso: entrada.compasso().map(str::to_owned),
                medley: entrada.medley(),
                nota_transicao: entrada.nota_transicao().map(str::to_owned),
                atribuicoes: entrada
                    .atribuicoes()
                    .iter()
                    .map(|atribuicao| AtribuicaoFile {
                        papel: atribuicao.papel().to_owned(),
                        nomes: atribuicao.nomes().to_vec(),
                    })
                    .collect(),
            })
            .collect(),
        participantes: setlist
            .participantes()
            .iter()
            .map(|pessoa| ParticipanteFile {
                nome: pessoa.nome().to_owned(),
                papeis: pessoa.papeis().to_vec(),
            })
            .collect(),
    };
    write_json(path, &file)
}

/// Reads an agenda, rebuilding it through the validated constructors.
///
/// Every entry goes back through `Setlist::push_execucao`: an entry without a
/// library bundle is accepted only when it carries the saved title from a past
/// event (`titulo`); otherwise it fails loudly instead of loading an agenda with
/// dangling entries.
pub fn load_setlist(path: &Path, library: &Library) -> Result<Setlist, StoreError> {
    let file: SetlistFile = parse_json(path)?;
    let mut setlist = Setlist::new(SetlistId::new(file.id)?, file.name)?;
    if let Some(data) = file.data {
        setlist = setlist.com_data(data);
    }
    if let Some(tipo) = file.tipo {
        setlist = setlist.com_tipo(tipo);
    }
    setlist = setlist.com_horario(file.hora_inicio.as_deref(), file.hora_fim.as_deref())?;
    setlist = setlist.com_extras(
        file.links_reuniao.as_deref(),
        file.ancora.as_deref(),
        file.substitutos.as_deref(),
    )?;
    for entrada in file.entries {
        let mut execucao = Execucao::new(SongId::new(entrada.song)?);
        if let Some(titulo) = entrada.titulo {
            execucao = execucao.com_titulo_guardado(titulo);
        }
        if let Some(versao) = entrada.versao {
            execucao = execucao.com_versao(versao);
        }
        if let Some(tom) = entrada.tom {
            execucao = execucao.com_tom(tom);
        }
        if let Some(capo) = entrada.capo {
            execucao = execucao.com_capo(capo);
        }
        if let Some(bpm) = entrada.bpm {
            execucao = execucao.com_bpm(bpm);
        }
        if let Some(compasso) = entrada.compasso {
            execucao = execucao.com_compasso(compasso);
        }
        if entrada.medley {
            execucao = execucao.com_medley();
        }
        if let Some(nota) = entrada.nota_transicao {
            execucao = execucao.com_nota_transicao(nota);
        }
        for atribuicao in entrada.atribuicoes {
            let mut nova = Atribuicao::nova(atribuicao.papel)?;
            for nome in atribuicao.nomes {
                nova = nova.com_nome(nome);
            }
            execucao = execucao.com_atribuicao(nova);
        }
        setlist.push_execucao(library, execucao)?;
    }
    let participantes: Vec<Participante> = file
        .participantes
        .into_iter()
        .map(|pessoa| {
            let mut participante = Participante::novo(pessoa.nome)?;
            for papel in pessoa.papeis {
                participante = participante.com_papel(papel);
            }
            Ok(participante)
        })
        .collect::<Result<Vec<_>, BundleError>>()?;
    Ok(setlist.com_participantes(participantes))
}

/// Reads every agenda of a bundle directory (`<dir>/setlists/*.json`).
///
/// Order is by file name, so the usage report is comparable between runs.
/// Absent directory means no agenda yet — not an error, and not a silent empty
/// answer either: the caller sees zero events.
///
/// # Errors
///
/// Fails loudly on any agenda that cannot be read or that points at a missing
/// song without the saved title/tom snapshot from a past event.
pub fn load_setlists(dir: &Path, library: &Library) -> Result<Vec<Setlist>, StoreError> {
    let agenda_dir = dir.join(SETLISTS_DIR);
    if !agenda_dir.exists() {
        return Ok(Vec::new());
    }
    let mut caminhos: Vec<PathBuf> = Vec::new();
    for entrada in fs::read_dir(&agenda_dir).map_err(|source| StoreError::Io {
        path: agenda_dir.clone(),
        source,
    })? {
        // Uma entrada ilegivel e' erro, nao um arquivo que some da lista: filtrada em
        // silencio, ela viraria agenda ausente no relatorio de uso.
        let entrada = entrada.map_err(|source| StoreError::Io {
            path: agenda_dir.clone(),
            source,
        })?;
        if entrada
            .path()
            .extension()
            .is_some_and(|extensao| extensao == "json")
        {
            caminhos.push(entrada.path());
        }
    }
    caminhos.sort();
    caminhos
        .iter()
        .map(|caminho| load_setlist(caminho, library))
        .collect()
}

/// Copies a bundle directory, file by file.
///
/// ADR-0006 keeps the single-file container for v1.1; v1 exports by copying the
/// directory, which is also the backup story for the pilot.
pub fn export_bundle(from: &Path, to: &Path) -> Result<(), StoreError> {
    copy_dir(from, to)
}

fn copy_dir(from: &Path, to: &Path) -> Result<(), StoreError> {
    fs::create_dir_all(to).map_err(|source| StoreError::Io {
        path: to.to_path_buf(),
        source,
    })?;
    let entries = fs::read_dir(from).map_err(|source| StoreError::Io {
        path: from.to_path_buf(),
        source,
    })?;
    for entry in entries {
        let entry = entry.map_err(|source| StoreError::Io {
            path: from.to_path_buf(),
            source,
        })?;
        let source_path = entry.path();
        let target_path = to.join(entry.file_name());
        let kind = entry.file_type().map_err(|source| StoreError::Io {
            path: source_path.clone(),
            source,
        })?;
        if kind.is_dir() {
            copy_dir(&source_path, &target_path)?;
        } else {
            fs::copy(&source_path, &target_path).map_err(|source| StoreError::Io {
                path: target_path,
                source,
            })?;
        }
    }
    Ok(())
}

#[cfg(test)]
mod testes_do_corte_de_escrita {
    use super::*;
    use crate::bundle::{SongBundle, SongId};
    use crate::chordpro::{self, ChordProParser};
    use crate::revisao::{Destino, LIMITE_DE_REVISOES, NovaRevisao, Origem};

    fn texto(corpo: &str) -> String {
        format!("{{title: Santo}}\n{{key: C}}\n\n[Verse]\n[C]{corpo}\n")
    }

    fn obra(corpo: &str) -> SongBundle {
        let song = ChordProParser::parse(&texto(corpo)).expect("parseia");
        SongBundle::new(SongId::new("santo").expect("id"), song).expect("tem título")
    }

    fn gravar(bundle: &mut SongBundle, corpo: &str) {
        bundle
            .gravar_revisao(
                &texto(corpo),
                NovaRevisao::nova(Origem::Digitada, Destino::Atual),
            )
            .expect("grava");
    }

    fn salvar(dir: &Path, bundle: &SongBundle) {
        save_bundle(dir, bundle, Some("2026-12-15T10:00:00Z")).expect("salva");
    }

    fn com_corte<R>(
        passo: &'static str,
        f: impl FnOnce() -> Result<R, StoreError>,
    ) -> Result<R, StoreError> {
        CORTE_DE_TESTE.with(|c| c.set(Some(passo)));
        let r = std::panic::catch_unwind(std::panic::AssertUnwindSafe(f));
        CORTE_DE_TESTE.with(|c| c.set(None));
        match r {
            Ok(resultado) => resultado,
            Err(_) => panic!("corte inesperado"),
        }
    }

    struct Cenario {
        base: PathBuf,
        dir: PathBuf,
        bundle: SongBundle,
        texto_antigo: String,
    }

    impl Drop for Cenario {
        fn drop(&mut self) {
            let _ = fs::remove_dir_all(&self.base);
        }
    }

    fn cenario(prefixo: &str) -> Cenario {
        let base = std::env::temp_dir().join(format!(
            "{prefixo}-{}-{}",
            std::process::id(),
            std::time::SystemTime::now()
                .duration_since(std::time::UNIX_EPOCH)
                .expect("relógio")
                .as_nanos()
        ));
        let _ = fs::remove_dir_all(&base);
        let dir = base.join("santo");
        let mut bundle = obra("zero");
        let mut i = 0;
        while bundle.historico().revisoes().len() < LIMITE_DE_REVISOES {
            i += 1;
            gravar(&mut bundle, &format!("texto {i}"));
        }
        // A mais antiga vira a atual e vai para o disco.
        let antiga = bundle.historico().revisoes()[0].rev().to_owned();
        let texto_antigo = bundle
            .historico()
            .buscar(&antiga)
            .expect("antiga")
            .texto()
            .to_owned();
        bundle.adotar_revisao(&antiga).expect("adota antiga");
        salvar(&dir, &bundle);
        // A nova revisão tira a antiga do histórico (agora ela não é mais a atual).
        gravar(&mut bundle, "nova depois da poda");
        let nova = bundle.historico().atual_rev().expect("atual").to_owned();
        assert!(bundle.historico().buscar(&antiga).is_none());
        assert_ne!(antiga, nova);
        Cenario {
            base,
            dir,
            bundle,
            texto_antigo,
        }
    }

    #[test]
    fn corte_depois_do_manifesto_intermediario_recupera_a_revisao_anterior() {
        let c = cenario("kentron-corte-intermediario");
        let erro = com_corte("intermediario", || save_bundle(&c.dir, &c.bundle, None))
            .expect_err("o corte artificial tem de interromper a gravação");
        assert!(erro.to_string().contains("corte de teste"), "{erro}");
        let lida = load_bundle(&c.dir).expect("a obra continua legível depois do corte");
        assert_eq!(chordpro::write(lida.song()), c.texto_antigo);
    }

    #[test]
    fn corte_depois_do_song_cho_deixa_o_manifesto_intermediario_legivel() {
        let c = cenario("kentron-corte-song");
        let erro = com_corte("song_cho", || save_bundle(&c.dir, &c.bundle, None))
            .expect_err("o corte artificial tem de interromper a gravação");
        assert!(erro.to_string().contains("corte de teste"), "{erro}");
        let lida = load_bundle(&c.dir).expect("o manifesto intermediário ainda abre");
        assert_eq!(
            lida.historico().atual_rev(),
            c.bundle.historico().atual_rev(),
            "o song.cho já é o da revisão nova"
        );
    }

    #[test]
    fn sem_corte_a_gravacao_que_poda_a_atual_grava_o_manifesto_final_e_limpa_a_antiga() {
        let c = cenario("kentron-corte-final");
        salvar(&c.dir, &c.bundle);
        let lida = load_bundle(&c.dir).expect("abre depois da gravação normal");
        assert_eq!(
            lida.historico().atual_rev(),
            c.bundle.historico().atual_rev()
        );
        assert_eq!(lida.historico().revisoes().len(), LIMITE_DE_REVISOES);
    }
}
